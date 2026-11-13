import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/api/api_exception.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';

/// Choose or change which branch prepares the current order (`PUT /cart/branch`). The cart must
/// already have items.
Future<void> showBranchSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _BranchSheet(),
    );

class _BranchSheet extends ConsumerWidget {
  const _BranchSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branches = ref.watch(branchesProvider);
    final current = ref.watch(currentBranchProvider);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.x5l,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.s.pickupStore, style: display(AppFont.h1)),
            const SizedBox(height: AppSpace.x2l),
            Flexible(
              child: branches.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(AppSpace.x7l),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => ErrorRetry(
                  error: e,
                  onRetry: () => ref.invalidate(branchesProvider),
                ),
                data: (list) => ListView.separated(
                  shrinkWrap: true,
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.md),
                  itemBuilder: (_, i) => _BranchTile(
                    branch: list[i],
                    selected: list[i].id == current?.id,
                    onTap: () => _pick(context, ref, list[i]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref, Branch b) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    Navigator.of(context).pop();
    try {
      await ref.read(cartProvider.notifier).setBranch(b.id);
    } on ApiException catch (e) {
      // The list may be stale (the branch was archived): refresh it for the next attempt.
      if (e.code == ApiCode.branchNotFound) ref.invalidate(branchesProvider);
      showSnack(messenger, errorText(e, s), kind: SnackKind.error);
    } catch (e) {
      showSnack(messenger, errorText(e, s), kind: SnackKind.error);
    }
  }
}

class _BranchTile extends StatelessWidget {
  const _BranchTile({
    required this.branch,
    required this.selected,
    required this.onTap,
  });

  final Branch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      scale: 0.98,
      child: Material(
        color: selected ? AppColors.sage : Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(AppSpace.x2l),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: selected ? AppColors.green : AppColors.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        branch.name,
                        style: const TextStyle(
                          fontSize: AppFont.titleMd,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (branch.address.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpace.hair),
                          child: Text(
                            branch.address,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        '${branch.opensAt} – ${branch.closesAt}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: AppFont.body,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.lg),
                _OpenChip(open: branch.isOpen),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OpenChip extends StatelessWidget {
  const _OpenChip({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.lg,
      vertical: AppSpace.xs,
    ),
    decoration: BoxDecoration(
      color: open ? AppColors.green : AppColors.line,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      open ? context.s.open : context.s.closed,
      style: TextStyle(
        color: open ? Colors.white : AppColors.muted,
        fontWeight: FontWeight.w700,
        fontSize: AppFont.small,
      ),
    ),
  );
}
