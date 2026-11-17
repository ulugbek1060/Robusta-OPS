import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/product.dart';
import '../data/repositories/shop_repository.dart';
import 'branch_state.dart';
import 'providers.dart';

final shopRepositoryProvider = Provider(
  (ref) => ShopRepository(ref.watch(apiClientProvider)),
);

/// The shop at the cart's branch (what it has, at its prices), or the chain's
/// catalogue before a branch is chosen.
final shopProductsProvider = FutureProvider<List<ShopProduct>>((ref) {
  final branchId = ref.watch(currentBranchProvider.select((b) => b?.id));
  return ref.watch(shopRepositoryProvider).products(branchId: branchId);
});

/// One product, fresh, at the cart's branch.
final shopProductProvider = FutureProvider.family<ShopProduct, String>((
  ref,
  id,
) {
  final branchId = ref.watch(currentBranchProvider.select((b) => b?.id));
  return ref.watch(shopRepositoryProvider).product(id, branchId: branchId);
});

/// Where a product is in stock, for "Which branch has it?".
final productBranchesProvider =
    FutureProvider.family<List<ProductAtBranch>, String>(
      (ref, id) => ref.watch(shopRepositoryProvider).branchesWith(id),
    );
