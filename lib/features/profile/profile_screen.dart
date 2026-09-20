import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../auth/profile_setup_screen.dart';
import '../branches/branch_sheet.dart';
import '../home/home_screen.dart' show initials;
import '../orders/orders_screen.dart';
import '../shell/main_shell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProvider.select((s) => s.profile));
    final orders = ref.watch(ordersProvider).value;
    final favorites = ref.watch(favoritesProvider).length;
    final branch = ref.watch(currentBranchProvider).value;
    final since = profile?.createdAt?.year;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, kNavClearance),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppColors.sage,
                      child: Text(
                        initials(profile?.fullName ?? ''),
                        style: const TextStyle(
                          color: AppColors.forest,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile?.fullName ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: display(24, color: AppColors.cream),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (profile != null) '+${profile.phone}',
                              if (since != null) 'since $since',
                            ].join(' · '),
                            style: TextStyle(
                              color: AppColors.cream.withValues(alpha: 0.75),
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _Stat(
                      value: orders == null ? '–' : '${orders.totalDocs}',
                      label: 'Orders',
                    ),
                    const SizedBox(width: 10),
                    _Stat(
                      value: orders == null
                          ? '–'
                          : '${orders.docs.where((o) => !o.status.isFinal).length}',
                      label: 'In progress',
                    ),
                    const SizedBox(width: 10),
                    _Stat(value: '$favorites', label: 'Saved'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              children: [
                _Row(
                  icon: Icons.person_outline_rounded,
                  label: 'Your details',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProfileSetupScreen(editing: true),
                    ),
                  ),
                ),
                _Row(
                  icon: Icons.storefront_outlined,
                  label: 'Pickup store',
                  value: branch?.name,
                  onTap: () => showBranchSheet(context),
                ),
                _Row(
                  icon: Icons.receipt_long_outlined,
                  label: 'Order history',
                  value: orders == null ? null : '${orders.totalDocs}',
                  last: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const OrdersScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PillButton(
            label: 'Sign out',
            style: PillStyle.outline,
            onPressed: () => _signOut(context, ref),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => _deleteAccount(context, ref),
              style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              child: const Text('Delete account'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await _confirm(
      context,
      title: 'Sign out?',
      body:
          'This signs you out on all your devices. You can sign back in with a text code.',
      action: 'Sign out',
    );
    if (ok != true) return;
    try {
      await ref.read(sessionProvider.notifier).signOut();
    } catch (_) {
      // The local token is cleared either way, so the user is signed out on this device.
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await _confirm(
      context,
      title: 'Delete your account?',
      body:
          'Your profile and cart are removed and this cannot be undone. Orders you already placed stay with the store.',
      action: 'Delete',
      destructive: true,
    );
    if (ok != true) return;
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(e));
    }
  }
}

Future<bool?> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool destructive = false,
}) => showDialog<bool>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(title),
    content: Text(
      body,
      style: const TextStyle(color: AppColors.muted, height: 1.4),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(ctx, true),
        style: TextButton.styleFrom(
          foregroundColor: destructive
              ? Theme.of(ctx).colorScheme.error
              : AppColors.green,
        ),
        child: Text(
          action,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: display(22, color: AppColors.cream)),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: AppColors.cream.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.last = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(26),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.sage,
            child: Icon(icon, size: 20, color: AppColors.forest),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (value != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    ),
  );
}
