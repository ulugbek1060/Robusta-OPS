import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/order.dart';
import '../data/models/paged.dart';
import 'providers.dart';
import 'session.dart';

/// The shopper's tickets, newest first (first page of 50).
final ordersProvider = FutureProvider.autoDispose<Paged<Order>>((ref) {
  ref.watch(sessionProvider.select((s) => s.identity));
  return ref.watch(ordersRepositoryProvider).list(limit: 50);
});

const _pollEvery = Duration(seconds: 12);

/// While the café has yet to answer, the waiting screen has to notice within a few
/// seconds; a push can be late or lost (docs/mobile-order-acceptance.md).
const _pollPendingEvery = Duration(seconds: 5);

/// Follows one order (`pending → new → ready → completed`) by polling while a screen
/// listens: every 5 s while it waits for the café, every 12 s after that.
final orderTrackingProvider = StreamProvider.autoDispose.family<Order, String>((
  ref,
  id,
) async* {
  final repo = ref.watch(ordersRepositoryProvider);
  // Watched, not read: keeps the flag alive for as long as the tracking is.
  final reconnecting = ref.watch(orderReconnectingProvider(id).notifier);
  var first = true;
  var every = _pollEvery;
  while (true) {
    try {
      final order = await repo.get(id);
      if (!ref.mounted) return;
      reconnecting.set(false);
      yield order;
      first = false;
      if (order.status.isFinal) return;
      every = order.status == OrderStatus.pending
          ? _pollPendingEvery
          : _pollEvery;
    } on ApiException catch (e) {
      // A hiccup while tracking should not replace a good screen with an error.
      if (first || e.isUnauthorized) rethrow;
      if (ref.mounted) reconnecting.set(true);
    }
    await Future<void>.delayed(every);
    if (!ref.mounted) return;
  }
});

/// Whether the last poll of an order failed after an earlier one worked: the
/// waiting screen says "Reconnecting…" and keeps trying.
class OrderReconnecting extends Notifier<bool> {
  OrderReconnecting(this.orderId);

  final String orderId;

  @override
  bool build() => false;

  void set(bool value) {
    if (ref.mounted && state != value) state = value;
  }
}

final orderReconnectingProvider = NotifierProvider.autoDispose
    .family<OrderReconnecting, bool, String>(OrderReconnecting.new);
