import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../core/i18n/app_lang.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/push_state.dart';
import '../../state/session.dart';
import '../../state/theme_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/logo_refresh.dart';
import '../../widgets/motion.dart';
import '../../widgets/settings.dart';
import 'profile_sheets.dart';
import '../auth/profile_setup_screen.dart';
import '../auth/sign_up_nudge.dart';
import '../branches/branches_map_screen.dart';
import '../branches/branch_sheet.dart';
import '../home/home_screen.dart' show initials;
import '../orders/orders_screen.dart';
import '../shell/main_shell.dart';
import '../../core/app_icons.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Pull to refresh: the account, the order counts and the chosen branch
  /// (which comes with the cart). Whatever fails keeps showing what it had,
  /// with one message saying the refresh did not go through.
  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    ref.invalidate(ordersProvider);
    ref.invalidate(cartProvider);
    try {
      await Future.wait([
        ref.read(sessionProvider.notifier).refreshProfile(),
        ref.read(ordersProvider.future),
        ref.read(cartProvider.future),
      ]);
    } catch (e) {
      showSnack(messenger, errorText(e, s), kind: SnackKind.error);
    }
  }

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
      child: LogoRefresh(
        onRefresh: () => _refresh(context, ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.x2l,
            AppSpace.page,
            kNavClearance,
          ),
          children: [
            FadeSlideIn(
              child: Container(
                padding: const EdgeInsets.all(AppSpace.page),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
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
                              ? Icon(
                                  AppIcons.profile,
                                  color: AppColors.forest,
                                  size: AppIcon.xl,
                                )
                              : Text(
                                  initials(profile?.fullName ?? ''),
                                  style: TextStyle(
                                    color: AppColors.forest,
                                    fontWeight: FontWeight.w800,
                                    fontSize: AppFont.h3,
                                  ),
                                ),
                        ),
                        const SizedBox(width: AppSpace.x2l),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                guest
                                    ? context.s.guest
                                    : profile?.fullName ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: display(
                                  AppFont.h2,
                                  color: AppColors.onGreen,
                                ),
                              ),
                              const SizedBox(height: AppSpace.xxs),
                              Text(
                                guest
                                    ? context.s.orderingWithoutAccount
                                    : [
                                        if (profile != null)
                                          formatPhone(profile.phone),
                                        if (since != null)
                                          context.s.since(since),
                                      ].join(' · '),
                                style: TextStyle(
                                  color: AppColors.onGreen.withValues(
                                    alpha: 0.75,
                                  ),
                                  fontSize: AppFont.bodyMd,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x3l),
                    Row(
                      children: [
                        _Stat(
                          value: orders == null ? '–' : '${orders.totalDocs}',
                          label: context.s.statOrders,
                        ),
                        const SizedBox(width: AppSpace.md),
                        _Stat(
                          value: orders == null
                              ? '–'
                              : '${orders.docs.where((o) => !o.status.isFinal).length}',
                          label: context.s.statInProgress,
                        ),
                        const SizedBox(width: AppSpace.md),
                        _Stat(value: '$favorites', label: context.s.statSaved),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (guest) ...[
              const SizedBox(height: AppSpace.x3l),
              FadeSlideIn(
                delay: Motion.stagger(1),
                child: SignUpNudge(
                  title: context.s.earnPointsTitle,
                  body: context.s.earnPointsBody,
                  action: context.s.signUpOrSignIn,
                ),
              ),
            ],
            const SizedBox(height: AppSpace.x3l),
            FadeSlideIn(
              delay: Motion.stagger(2),
              child: SettingsGroup(
                children: [
                  if (!guest)
                    SettingsRow(
                      icon: AppIcons.profile,
                      title: context.s.yourDetails,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              const ProfileSetupScreen(editing: true),
                        ),
                      ),
                    ),
                  SettingsRow(
                    icon: AppIcons.orders,
                    title: context.s.orderHistory,
                    subtitle: orders == null
                        ? null
                        : context.s.orderCount(orders.totalDocs),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const OrdersScreen(),
                      ),
                    ),
                  ),
                  SettingsRow(
                    icon: AppIcons.branch,
                    title: context.s.pickupStore,
                    subtitle: branch?.name ?? context.s.chooseBranch,
                    onTap: () => showBranchSheet(context),
                  ),
                  SettingsRow(
                    icon: AppIcons.map,
                    title: context.s.branchesOnMap,
                    subtitle: context.s.branchesOnMapSubtitle,
                    onTap: () => openBranchesMap(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            FadeSlideIn(
              delay: Motion.stagger(3),
              child: SettingsGroup(
                children: [
                  SettingsRow(
                    icon: AppIcons.payment,
                    title: context.s.payment,
                    subtitle: context.s.payAtBranch,
                    onTap: () => showPaymentSheet(context),
                  ),
                  const _NotificationsRow(),
                  SettingsRow(
                    icon: AppIcons.language,
                    title: context.s.language,
                    subtitle: context.lang.nativeName,
                    onTap: () => showLanguageSheet(context, ref),
                  ),
                  SettingsRow(
                    icon: AppIcons.theme,
                    title: context.s.appearance,
                    subtitle: themeModeLabel(
                      context,
                      ref.watch(themeModeProvider),
                    ),
                    onTap: () => showThemeSheet(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            FadeSlideIn(
              delay: Motion.stagger(4),
              child: SettingsGroup(
                children: [
                  SettingsRow(
                    icon: AppIcons.help,
                    title: context.s.help,
                    subtitle: context.s.helpSubtitle,
                    onTap: () => showSupportSheet(context),
                  ),
                ],
              ),
            ),
            if (!guest) ...[
              const SizedBox(height: AppSpace.x3l),
              FadeSlideIn(
                delay: Motion.stagger(5),
                child: _SignOutRow(onTap: () => _signOut(context, ref)),
              ),
              const SizedBox(height: AppSpace.xs),
              Center(
                child: TextButton(
                  onPressed: () => _deleteAccount(context, ref),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                  child: Text(
                    context.s.deleteAccount,
                    style: sans(
                      fontSize: AppFont.body,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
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
      if (context.mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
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
    content: Text(body, style: TextStyle(color: AppColors.muted, height: 1.4)),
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
  const _NotificationsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final push = ref.watch(pushProvider);
    return SettingsRow(
      icon: AppIcons.notifications,
      title: context.s.notifications,
      subtitle: context.s.whenCoffeeReady,
      trailing: Switch(
        value: push.on,
        activeThumbColor: Colors.white,
        activeTrackColor: AppColors.green,
        onChanged: (want) => _set(context, ref, want),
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.xl,
        vertical: AppSpace.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.onGreen.withValues(alpha: 0.14),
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
              style: display(AppFont.h3, color: AppColors.onGreen),
            ),
          ),
          const SizedBox(height: AppSpace.hair),
          Text(
            label,
            style: TextStyle(
              color: AppColors.onGreen.withValues(alpha: 0.75),
              fontSize: AppFont.small,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The last row on the profile: "Sign out" in red, in the same rounded card
/// style as the settings above it.
class _SignOutRow extends StatelessWidget {
  const _SignOutRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.98,
    child: Material(
      color: AppColors.terracotta.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        splashColor: AppColors.terracotta.withValues(alpha: 0.12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSize.row),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x2l,
              AppSpace.lg,
              AppSpace.x2l,
              AppSpace.lg,
            ),
            child: Row(
              children: [
                Container(
                  width: AppSize.rowIcon,
                  height: AppSize.rowIcon,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    AppIcons.signOut,
                    size: AppIcon.md,
                    color: AppColors.terracotta,
                  ),
                ),
                const SizedBox(width: AppSpace.x2l),
                Expanded(
                  child: Text(
                    context.s.signOut,
                    style: sans(
                      fontSize: AppFont.titleMd,
                      fontWeight: FontWeight.w700,
                      color: AppColors.terracotta,
                    ),
                  ),
                ),
                Icon(
                  AppIcons.forward,
                  size: AppIcon.md,
                  color: AppColors.terracotta.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
