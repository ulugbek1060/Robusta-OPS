import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'providers.dart';
import 'session.dart';

/// This branch's shelf (docs/products.md), reloaded after every count change.
final shelfProvider = FutureProvider<Shelf>((ref) {
  ref.watch(sessionProvider.select((s) => s.staff?.workerId));
  return ref.read(repoProvider).shelf();
});

/// The turnover report for a range and grouping (managers only).
final turnoverProvider = FutureProvider.autoDispose
    .family<TurnoverReport, (DayRange, TurnoverGroup)>(
      (ref, q) => ref.watch(repoProvider).turnover(q.$1, group: q.$2),
    );

/// The shop's statistics for a range (managers only).
final shopStatsProvider = FutureProvider.autoDispose
    .family<ShopStats, DayRange>(
      (ref, range) => ref.watch(repoProvider).shopStats(range),
    );
