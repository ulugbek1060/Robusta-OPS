import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/language_state.dart';
import '../../state/orders_state.dart';
import '../../state/push_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../auth/profile_setup_screen.dart';
import '../auth/sign_up_nudge.dart';
import '../branches/branch_sheet.dart';
import '../home/home_screen.dart' show initials;
import '../orders/orders_screen.dart';
import '../shell/main_shell.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(sessionProvider.select((s) => s.profile));
    final guest = ref.watch(sessionProvider.select((s) => s.isGuest));
    final orders = ref.watch(ordersProvider).value;
    final favorites = ref.watch(favoritesProvider).length;
    final branch = ref.watch(currentBranchProvider);
    final since = profile?.createdAt?.year;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, kNavClearance),
        children: [
          FadeSlideIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF62823D), AppColors.green],
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: AppColors.sage,
                        child: guest
                            ? const Icon(
                                Icons.person_outline_rounded,
                                color: AppColors.forest,
                                size: 30,
                              )
                            : Text(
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
                              guest ? context.s.guest : profile?.fullName ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: display(24, color: AppColors.cream),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              guest
                                  ? context.s.orderingWithoutAccount
                                  : [
                                      if (profile != null) '+${profile.phone}',
                                      if (since != null) context.s.since(since),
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
                        label: context.s.statOrders,
                      ),
                      const SizedBox(width: 10),
                      _Stat(
                        value: orders == null
                            ? '–'
                            : '${orders.docs.where((o) => !o.status.isFinal).length}',
                        label: context.s.statInProgress,
                      ),
                      const SizedBox(width: 10),
                      _Stat(value: '$favorites', label: context.s.statSaved),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (guest) ...[
            const SizedBox(height: 18),
            FadeSlideIn(
              delay: Motion.stagger(1),
              child: SignUpNudge(
                title: context.s.earnPointsTitle,
                body: context.s.earnPointsBody,
                action: context.s.signUpOrSignIn,
              ),
            ),
          ],
          const SizedBox(height: 18),
          FadeSlideIn(
            delay: Motion.stagger(2),
            child: Container(
              clipBehavior: Clip.antiAlias,
              // An overlay border, so it does not push the rows down.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: AppColors.line),
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.05),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    if (!guest)
                      _Row(
                        icon: Icons.person_outline_rounded,
                        label: context.s.yourDetails,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                const ProfileSetupScreen(editing: true),
                          ),
                        ),
                      ),
                    _Row(
                      icon: Icons.storefront_outlined,
                      label: context.s.pickupStore,
                      value: branch?.name,
                      onTap: () => showBranchSheet(context),
                    ),
                    _NotificationsRow(),
                    _Row(
                      icon: Icons.translate_rounded,
                      label: context.s.language,
                      value: context.lang.nativeName,
                      onTap: () => _pickLanguage(context, ref),
                    ),
                    _Row(
                      icon: Icons.receipt_long_outlined,
                      label: context.s.orderHistory,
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
            ),
          ),
          if (!guest) ...[
            const SizedBox(height: 18),
            FadeSlideIn(
              delay: Motion.stagger(3),
              child: PillButton(
                label: context.s.signOut,
                style: PillStyle.outline,
                onPressed: () => _signOut(context, ref),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => _deleteAccount(context, ref),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                child: Text(context.s.deleteAccount),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Takes effect on the next request (`Accept-Language`) and re-sends this
  /// device's push token with the new `lang`; nothing on screen needs reloading.
  Future<void> _pickLanguage(BuildContext context, WidgetRef ref) async {
    final current = ref.read(languageProvider);
    final picked = await showModalBottomSheet<AppLang>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.s.language, style: display(28)),
              const SizedBox(height: 8),
              for (final lang in AppLang.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    lang.nativeName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: lang == current
                      ? const Icon(Icons.check_rounded, color: AppColors.green)
                      : null,
                  onTap: () => Navigator.pop(ctx, lang),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked != current) {
      ref.read(languageProvider.notifier).set(picked);
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await _confirm(
      context,
      title: context.s.signOutTitle,
      body: context.s.signOutBody,
      action: context.s.signOut,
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
      title: context.s.deleteTitle,
      body: context.s.deleteBody,
      action: context.s.delete,
      destructive: true,
    );
    if (ok != true) return;
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
    } catch (e) {
      if (context.mounted) showMessage(context, errorText(e, context.s));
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
        child: Text(context.s.cancel),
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

/// Turns "order ready" pushes to this device on and off (`PUT`/`DELETE /push/token`).
/// Shows off whenever a push could not arrive, including when the OS permission is
/// missing — turning it on then asks for that permission.
class _NotificationsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(pushProvider);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 6, 12, 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.sage,
            child: Icon(
              Icons.notifications_none_rounded,
              size: 20,
              color: AppColors.green,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              context.s.orderReadyAlerts,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          Switch(
            value: push.on,
            activeThumbColor: Colors.white,
            activeTrackColor: AppColors.green,
            onChanged: (want) => _set(context, ref, want),
          ),
        ],
      ),
    );
  }

  Future<void> _set(BuildContext context, WidgetRef ref, bool want) async {
    await ref.read(pushProvider.notifier).setEnabled(want);
    if (!context.mounted) return;
    // The only answer the app cannot act on: the OS is refusing, and only the
    // system settings can change that.
    if (want && !ref.read(pushProvider).granted) {
      showMessage(context, context.s.allowNotifications);
    }
  }
}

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
          AnimatedSwitcher(
            duration: Motion.medium,
            child: Text(
              value,
              key: ValueKey(value),
              style: display(22, color: AppColors.cream),
            ),
          ),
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
            child: Icon(icon, size: 20, color: AppColors.green),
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
