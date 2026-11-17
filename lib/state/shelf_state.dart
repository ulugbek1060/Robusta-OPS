import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'providers.dart';
import 'session.dart';

/// This branch's shelf (docs/products.md), reloaded after every count change.
final shelfProvider = FutureProvider<List<ShelfProduct>>((ref) {
  ref.watch(sessionProvider.select((s) => s.staff?.workerId));
  return ref.read(repoProvider).shelf();
});
