import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/cart.dart';
import '../data/models/line_choice.dart';
import '../data/models/menu.dart';
import '../data/models/order.dart';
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
  /// default when the chosen one was switched off); the kept choices follow.
  Cart _syncSizes(Cart cart) {
    ref.read(lineChoicesProvider.notifier).syncSizes({
      for (final l in cart.lines)
        if (l.sizeId != null) l.menuItemId: l.sizeId!,
    });
    return cart;
  }

  /// Changes are queued so quick taps apply one after another to the latest confirmed cart.
  Future<T> _run<T>(Future<T> Function() job) {
    final next = _tail.then((_) => job());
    _tail = next.then((_) {}, onError: (_) {});
    return next;
  }

  Map<String, int> _lines() => {
    for (final l in state.value?.lines ?? const <CartLine>[])
      l.menuItemId: l.qty,
  };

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

  Future<void> _put(Map<String, int> lines) async {
    final choices = ref.read(lineChoicesProvider.notifier);
    choices.retain(lines.keys);
    Future<Cart> send() => ref
        .read(cartRepositoryProvider)
        .replace(lines: lines, choices: ref.read(lineChoicesProvider));
    Cart cart;
    try {
      cart = await send();
    } on ApiException catch (e) {
      // A kept size was switched off since: take the server's sizes and retry once.
      if (e.code != ApiCode.invalidSize) rethrow;
      _syncSizes(await ref.read(cartRepositoryProvider).get());
      ref.invalidate(menuProvider);
      choices.dropUnsoldSizes(await ref.read(menuProvider.future));
      cart = await send();
    }
    state = AsyncData(await _maybeAutoPickBranch(_syncSizes(cart)));
  }

  /// Adds [qty] of [item]. A [choice] (size, options, note) replaces the one
  /// kept for that drink: the current server holds one line per drink.
  Future<void> add(MenuItem item, {int qty = 1, LineChoice? choice}) =>
      _run(() async {
        if (choice != null) {
          ref.read(lineChoicesProvider.notifier).put(item.id, choice);
        }
        final lines = _lines();
        lines[item.id] = ((lines[item.id] ?? 0) + qty).clamp(1, 99);
        await _put(lines);
      });

  Future<void> setQty(String menuItemId, int qty) => _run(() async {
    final lines = _lines();
    if (qty <= 0) {
      lines.remove(menuItemId);
    } else {
      lines[menuItemId] = qty.clamp(1, 99);
    }
    await _put(lines);
  });

  /// Chooses or changes the branch preparing this order, without touching its items.
  /// Throws [ApiException] with `CART_EMPTY` (add an item first) or `BRANCH_NOT_FOUND`.
  Future<void> setBranch(String branchId) => _run(() async {
    state = AsyncData(
      await ref.read(cartRepositoryProvider).setBranch(branchId),
    );
  });

  Future<void> clear() => _run(() async {
    state = AsyncData(await ref.read(cartRepositoryProvider).clear());
    ref.read(lineChoicesProvider.notifier).clear();
  });

  /// Places the order. A guest passes [name] (required) and optionally [phone]; a customer passes neither.
  /// On `CART_CHANGED` the returned cart replaces ours so the shopper can review it and
  /// confirm again; the exception is rethrown for the message.
  Future<Order> placeOrder({String? note, String? name, String? phone}) =>
      _run(() async {
        try {
          final order = await ref
              .read(ordersRepositoryProvider)
              .place(note: note, name: name, phone: phone);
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

final cartProvider = AsyncNotifierProvider<CartController, Cart>(
  CartController.new,
);
