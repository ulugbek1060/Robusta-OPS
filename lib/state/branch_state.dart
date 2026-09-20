import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/menu.dart';
import 'app_state.dart';
import 'cart_state.dart';
import 'session.dart';

/// The branch the customer picked, remembered across launches.
class SelectedBranchId extends Notifier<String?> {
  static const _key = 'branch_id';

  @override
  String? build() => ref.read(prefsProvider).getString(_key);

  void select(String id) {
    state = id;
    ref.read(prefsProvider).setString(_key, id);
  }
}

final selectedBranchIdProvider = NotifierProvider<SelectedBranchId, String?>(
  SelectedBranchId.new,
);

/// Which branch orders go to. In order: the customer's saved pick, the branch the server
/// cart is already for, the profile's preferred branch, the first open one, the first one.
Branch? resolveBranch(
  List<Branch> branches, {
  String? picked,
  String? inCart,
  String? preferred,
}) {
  if (branches.isEmpty) return null;
  Branch? byId(String? id) => branches.where((b) => b.id == id).firstOrNull;
  return byId(picked) ??
      byId(inCart) ??
      byId(preferred) ??
      branches.where((b) => b.isOpen).firstOrNull ??
      branches.first;
}

/// For the UI. The cart controller calls [resolveBranch] itself: it cannot read this provider
/// because this one watches the cart.
final currentBranchProvider = Provider<AsyncValue<Branch?>>((ref) {
  final branches = ref.watch(branchesProvider);
  final picked = ref.watch(selectedBranchIdProvider);
  final inCart = ref.watch(cartProvider).value?.branchId;
  final preferred = ref.watch(
    sessionProvider.select((s) => s.profile?.preferredBranchId),
  );
  return branches.whenData(
    (list) => resolveBranch(
      list,
      picked: picked,
      inCart: inCart,
      preferred: preferred,
    ),
  );
});
