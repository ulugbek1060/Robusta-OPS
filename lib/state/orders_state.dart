import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/order.dart';
import '../data/models/paged.dart';
import 'providers.dart';
import 'session.dart';

/// The customer's tickets, newest first (first page of 50).
final ordersProvider = FutureProvider.autoDispose<Paged<Order>>((ref) {
  ref.watch(sessionProvider.select((s) => s.profile?.id));
  return ref.watch(ordersRepositoryProvider).list(limit: 50);
});

const _pollEvery = Duration(seconds: 12);

/// Follows one order (`new → ready → completed`) by polling every 12 s while a screen listens.
final orderTrackingProvider = StreamProvider.autoDispose.family<Order, String>((
  ref,
  id,
) async* {
  final repo = ref.watch(ordersRepositoryProvider);
  var first = true;
  while (true) {
    try {
      final order = await repo.get(id);
      yield order;
      first = false;
      if (order.status.isFinal) return;
    } on ApiException catch (e) {
      // A hiccup while tracking should not replace a good screen with an error.
      if (first || e.isUnauthorized) rethrow;
    }
    await Future<void>.delayed(_pollEvery);
  }
});
