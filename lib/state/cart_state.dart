import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/cart.dart';
import '../data/models/menu.dart';
import '../data/models/order.dart';
import 'app_state.dart';
import 'branch_state.dart';
import 'providers.dart';
import 'session.dart';

/// The server-side cart. Every change sends the whole cart (`PUT /cart`) and shows what
/// comes back, so prices and availability always come from the live menu.
class CartController extends AsyncNotifier<Cart> {
  Future<void> _tail = Future.value();

  @override
  Future<Cart> build() async {
    final signedIn = ref.watch(
      sessionProvider.select((s) => s.status == SessionStatus.signedIn),
    );
    ref.watch(sessionProvider.select((s) => s.profile?.id));
    if (!signedIn) return const Cart();
    return ref.read(cartRepositoryProvider).get();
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

  Future<String> _branchId() async {
    final branches = await ref.read(branchesProvider.future);
    final id = resolveBranch(
      branches,
      picked: ref.read(selectedBranchIdProvider),
      inCart: state.value?.branchId,
      preferred: ref.read(sessionProvider).profile?.preferredBranchId,
    )?.id;
    if (id == null) {
      throw ApiException(message: 'Choose a pickup branch first.');
    }
    return id;
  }

  Future<void> _put(Map<String, int> lines, String branchId) async {
    state = AsyncData(
      await ref
          .read(cartRepositoryProvider)
          .replace(branchId: branchId, lines: lines),
    );
  }

  Future<void> add(MenuItem item, {int qty = 1}) => _run(() async {
    final lines = _lines();
    lines[item.id] = ((lines[item.id] ?? 0) + qty).clamp(1, 99);
    await _put(lines, await _branchId());
  });

  Future<void> setQty(String menuItemId, int qty) => _run(() async {
    final lines = _lines();
    if (qty <= 0) {
      lines.remove(menuItemId);
    } else {
      lines[menuItemId] = qty.clamp(1, 99);
    }
    await _put(lines, await _branchId());
  });

  /// A cart is for one branch, so switching branch re-sends the same lines to the new one.
  Future<void> moveToBranch(String branchId) => _run(() async {
    if (state.value?.isEmpty ?? true) return;
    await _put(_lines(), branchId);
  });

  Future<void> clear() => _run(() async {
    state = AsyncData(await ref.read(cartRepositoryProvider).clear());
  });

  /// Places the order. On `CART_CHANGED` the returned cart replaces ours so the customer
  /// can review it and confirm again; the exception is rethrown for the message.
  Future<Order> placeOrder({String? note}) => _run(() async {
    try {
      final order = await ref.read(ordersRepositoryProvider).place(note: note);
      state = const AsyncData(Cart());
      return order;
    } on ApiException catch (e) {
      if (e.cart != null) state = AsyncData(e.cart!);
      if (e.code == ApiCode.cartChanged || e.code == ApiCode.cartEmpty) {
        // Re-read when the server did not send the cart along.
        if (e.cart == null) {
          state = AsyncData(await ref.read(cartRepositoryProvider).get());
        }
      }
      rethrow;
    }
  });
}

final cartProvider = AsyncNotifierProvider<CartController, Cart>(
  CartController.new,
);
