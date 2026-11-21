import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/cart.dart';
import '../data/models/line_choice.dart';
import '../data/models/menu.dart';
import '../data/models/order.dart';
import '../data/models/product.dart';
import 'app_state.dart';
import 'providers.dart';
import 'session.dart';
import 'choices_state.dart';

/// The server-side cart. Every change to its items sends the whole item list (`PUT /cart`) and
/// shows what comes back, so prices and availability always come from the live menu. The branch
/// is separate — chosen on the cart screen with [setBranch] (`PUT /cart/branch`) — and items can
/// be added before one is chosen.
class CartController extends AsyncNotifier<Cart> {
  Future<void> _tail = Future.value();

  @override
  Future<Cart> build() async {
    final canShop = ref.watch(sessionProvider.select((s) => s.canShop));
    ref.watch(sessionProvider.select((s) => s.identity));
    if (!canShop) return const Cart();
    return _maybeAutoPickBranch(
      _syncSizes(await ref.read(cartRepositoryProvider).get()),
    );
  }

  /// The server prices each line in a size it still sells (falling back to the
  /// default when the chosen one was switched off); the kept choices follow
  /// their line.
  Cart _syncSizes(Cart cart) {
    ref.read(lineChoicesProvider.notifier).reconcile(cart.lines);
    return cart;
  }

  /// Changes are queued so quick taps apply one after another to the latest confirmed cart.
  Future<T> _run<T>(Future<T> Function() job) {
    final next = _tail.then((_) => job());
    _tail = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// The cart's lines by line key — one per drink and size.
  Map<String, CartDraft> _lines() => {
    for (final l in state.value?.lines ?? const <CartLine>[])
      l.key: l.toDraft(),
  };

  /// Moves lines whose size [menu] no longer sells to the default size,
  /// merging into a line already there; the kept choice moves along.
  Map<String, CartDraft> _onSaleSizes(
    Map<String, CartDraft> lines,
    List<MenuItem> menu,
  ) {
    final byId = {for (final m in menu) m.id: m};
    final choices = ref.read(lineChoicesProvider.notifier);
    final next = <String, CartDraft>{};
    for (final d in lines.values) {
      if (d.isProduct) {
        next[d.key] = d;
        continue;
      }
      final item = byId[d.menuItemId];
      var line = d;
      if (item != null &&
          d.sizeId != null &&
          !item.sizes.any((x) => x.id == d.sizeId)) {
        line = CartDraft(
          menuItemId: d.menuItemId,
          sizeId: item.defaultSize?.id,
          qty: d.qty,
        );
        choices.move(d.key, line.key, line.sizeId);
      }
      final prev = next[line.key];
      next[line.key] = prev == null
          ? line
          : line.withQty((prev.qty + line.qty).clamp(1, 99));
    }
    return next;
  }

  /// With only one branch there is nothing to ask, so it is chosen as soon as the cart has
  /// items and no branch yet — `PUT /cart/branch` needs a non-empty cart, so this only ever
  /// fires then. Best-effort: on failure the cart is returned as it was, so the picker still
  /// shows and the user can choose by hand.
  Future<Cart> _maybeAutoPickBranch(Cart cart) async {
    if (cart.branch != null || cart.lines.isEmpty) return cart;
    try {
      final branches = await ref.read(branchesProvider.future);
      if (branches.length != 1) return cart;
      return await ref
          .read(cartRepositoryProvider)
          .setBranch(branches.single.id);
    } catch (_) {
      return cart;
    }
  }

  Future<void> _put(Map<String, CartDraft> lines) async {
    final choices = ref.read(lineChoicesProvider.notifier);
    choices.retain(lines.keys);
    Future<Cart> send() => ref
        .read(cartRepositoryProvider)
        .replace(
          lines: lines.values.toList(),
          choices: ref.read(lineChoicesProvider),
        );
    Cart cart;
    try {
      cart = await send();
    } on ApiException catch (e) {
      // A size was switched off since the menu was read: take the fresh menu,
      // move those lines to the default size, and try once more.
      if (e.code != ApiCode.invalidSize) rethrow;
      ref.invalidate(menuProvider);
      lines = _onSaleSizes(lines, await ref.read(menuProvider.future));
      cart = await send();
    }
    state = AsyncData(await _maybeAutoPickBranch(_syncSizes(cart)));
  }

  /// Adds [qty] of [item] in the size [choice] names (or the default size).
  /// Each size is its own line, so a drink can be ordered as, say, 2 × S and
  /// 3 × L. The [choice]'s options and note replace those kept for that line.
  Future<void> add(MenuItem item, {int qty = 1, LineChoice? choice}) =>
      _run(() async {
        final sizeId = item.sizes.isEmpty
            ? null
            : (choice?.sizeOf(item) ?? item.defaultSize)?.id;
        final key = cartLineKey(item.id, sizeId);
        if (choice != null) {
          ref
              .read(lineChoicesProvider.notifier)
              .put(
                key,
                LineChoice(
                  sizeId: sizeId,
                  options: choice.options,
                  note: choice.note,
                ),
              );
        }
        final lines = _lines();
        lines[key] = CartDraft(
          menuItemId: item.id,
          sizeId: sizeId,
          qty: ((lines[key]?.qty ?? 0) + qty).clamp(1, 99),
        );
        await _put(lines);
      });

  /// Adds [qty] of a shelf product (docs/products.md) in pack [variant],
  /// ground as [grind] when the product offers a choice. Each pack and grind
  /// is its own line. The branch's shelf may have fewer: the server then
  /// returns the line cut down, and says so in the cart.
  Future<void> addProduct(
    ShopProduct product,
    ShopVariant variant, {
    GrindOption? grind,
    int qty = 1,
  }) => _run(() async {
    final draft = CartDraft.product(
      productId: product.id,
      variantId: variant.id,
      grind: grind?.id,
      qty: qty,
    );
    final lines = _lines();
    final prev = lines[draft.key]?.qty ?? 0;
    lines[draft.key] = draft.withQty((prev + qty).clamp(1, maxProductQty));
    await _put(lines);
  });

  /// Sets the quantity of the line [key] (see [CartLine.key]); 0 removes it.
  Future<void> setQty(String key, int qty) => _run(() async {
    final lines = _lines();
    final line = lines[key];
    if (line == null) return;
    if (qty <= 0) {
      lines.remove(key);
    } else {
      lines[key] = line.withQty(
        qty.clamp(1, line.isProduct ? maxProductQty : 99),
      );
    }
    await _put(lines);
  });

  /// Chooses or changes the branch preparing this order, without touching its items.
  /// Each branch has its own menu and prices, so the cart is priced again
  /// there; the returned [BranchSwitch] says what that changed.
  /// Throws [ApiException] with `CART_EMPTY` (add an item first) or `BRANCH_NOT_FOUND`.
  Future<BranchSwitch> setBranch(String branchId) => _run(() async {
    final before = {
      for (final l in state.value?.lines ?? const <CartLine>[]) l.key: l.price,
    };
    final cart = _syncSizes(
      await ref.read(cartRepositoryProvider).setBranch(branchId),
    );
    state = AsyncData(cart);
    return BranchSwitch(
      repriced: cart.lines
          .where((l) => before[l.key] != null && before[l.key] != l.price)
          .length,
      notSold: cart.removed
          .where(
            (r) =>
                r.reason == RemovedReason.notAtBranch ||
                r.reason == RemovedReason.outOfStock,
          )
          .length,
    );
  });

  /// Takes the lines that can no longer be ordered (sold out, or not sold at
  /// this branch) out of the cart, so the rest can be ordered.
  Future<void> dropRemoved() => _run(() async {
    if (state.value?.removed.isEmpty ?? true) return;
    await _put(_lines());
  });

  Future<void> clear() => _run(() async {
    state = AsyncData(await ref.read(cartRepositoryProvider).clear());
    ref.read(lineChoicesProvider.notifier).clear();
  });

  /// Places the order. A guest passes [name] (required) and optionally [phone]; a customer passes neither.
  /// On `CART_CHANGED` the returned cart replaces ours so the shopper can review it and
  /// confirm again; the exception is rethrown for the message.
  Future<Order> placeOrder({
    String? note,
    String? name,
    String? phone,
    Map<String, Object>? pickup,
  }) => _run(() async {
    try {
      final order = await ref
          .read(ordersRepositoryProvider)
          .place(note: note, name: name, phone: phone, pickup: pickup);
      state = const AsyncData(Cart());
      ref.read(lineChoicesProvider.notifier).clear();
      return order;
    } on ApiException catch (e) {
      if (e.cart != null) state = AsyncData(_syncSizes(e.cart!));
      if (e.code == ApiCode.cartChanged || e.code == ApiCode.cartEmpty) {
        // Re-read when the server did not send the cart along.
        if (e.cart == null) {
          state = AsyncData(
            _syncSizes(await ref.read(cartRepositoryProvider).get()),
          );
        }
      }
      rethrow;
    }
  });
}

/// What changing the cart's branch did: lines now priced differently, and
/// lines the new branch does not sell (kept aside, see [Cart.removed]).
class BranchSwitch {
  const BranchSwitch({required this.repriced, required this.notSold});

  final int repriced;
  final int notSold;

  bool get changedAnything => repriced > 0 || notSold > 0;
}

final cartProvider = AsyncNotifierProvider<CartController, Cart>(
  CartController.new,
);
