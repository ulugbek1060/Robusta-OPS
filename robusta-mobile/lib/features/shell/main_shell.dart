import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/push_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../cart/cart_screen.dart';
import '../favorites/favorites_screen.dart';
import '../home/home_screen.dart';
import '../orders/order_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../../core/app_icons.dart';

/// Bottom padding that lets tab content scroll clear of the floating nav.
const kNavClearance = 100.0;

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the background: reload the branches, so one the owner made
    // inactive (or archived) meanwhile leaves the home row and the map
    // (docs/mobile-branch-and-menu-active.md).
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(branchesProvider),
    );
    // A tapped push may have cold-started the app, in which case the order was
    // waiting long before this shell (and the session's token) existed.
    Future.microtask(_openPushedOrder);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Opens the order a push was tapped for. The shell is the first place with both
  /// a navigator and a usable token, so the wait ends here.
  Future<void> _openPushedOrder() async {
    final orderId = ref.read(pendingOrderProvider.notifier).take();
    if (orderId == null || !mounted) return;
    // Already on that order's screen: it has been told to reload, so moving
    // anything would only take the user somewhere they already are.
    if (ref.read(visibleOrderProvider) == orderId) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(orderId: orderId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pendingOrderProvider, (_, orderId) {
      if (orderId != null) _openPushedOrder();
    });

    // Over whatever screen is on top: the messenger belongs to the whole app.
    ref.listen(orderBannerProvider, (_, push) {
      if (push == null) return;
      ref.read(orderBannerProvider.notifier).take();
      showMessage(
        context,
        push.body ?? context.s.notAcceptedBanner(push.orderId),
        actionLabel: context.s.view,
        onAction: () =>
            ref.read(pendingOrderProvider.notifier).set(push.orderId),
      );
    });

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // Tabs are switched from the nav bar only — swiping would fight
          // the horizontal carousels and lists inside each tab.
          _FadeThroughTabs(
            index: ref.watch(tabIndexProvider),
            children: const [
              HomeScreen(),
              CartScreen(),
              FavoritesScreen(),
              ProfileScreen(),
            ],
          ),
          const Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: _FloatingNav(),
          ),
        ],
      ),
    );
  }
}

/// Shows only the selected tab, as the old PageView did (a tab is rebuilt
/// fresh each time it is opened), and fades it in with a slight rise.
class _FadeThroughTabs extends StatelessWidget {
  const _FadeThroughTabs({required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FadeSlideIn(
    key: ValueKey(index),
    duration: const Duration(milliseconds: 420),
    offset: const Offset(0, 18),
    child: children[index],
  );
}

class _FloatingNav extends ConsumerWidget {
  const _FloatingNav();

  static const _tabs = [
    (AppIcons.homeActive, AppIcons.home),
    (AppIcons.cartActive, AppIcons.cart),
    (AppIcons.savedActive, AppIcons.saved),
    (AppIcons.profileActive, AppIcons.profile),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(tabIndexProvider);
    final count = ref.watch(
      cartProvider.select((c) => c.value?.itemCount ?? 0),
    );
    final labels = [
      context.s.tabHome,
      context.s.tabCart,
      context.s.tabSaved,
      context.s.tabProfile,
    ];

    return SafeArea(
      minimum: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Container(
        height: AppSize.navBar,
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.line),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.10),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth / _tabs.length;
            return Stack(
              // The pill's glow reaches past the bar; let it.
              clipBehavior: Clip.none,
              children: [
                // The green pill glides under whichever tab is selected.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutBack,
                  left: w * index,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < _tabs.length; i++)
                      _NavItem(
                        key: ValueKey('tab-$i'),
                        selected: i == index,
                        icon: i == index ? _tabs[i].$1 : _tabs[i].$2,
                        label: labels[i],
                        badge: i == 1 ? count : 0,
                        onTap: () => ref.read(tabIndexProvider.notifier).go(i),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.badge,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.muted;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: selected ? 1.12 : 1,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (c, a) =>
                            ScaleTransition(scale: a, child: c),
                        child: Icon(
                          icon,
                          key: ValueKey(icon),
                          size: AppIcon.lg,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.hair),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      style: sans(
                        fontSize: AppFont.caption,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: color,
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Positioned(
                  top: -6,
                  right: -12,
                  child: AnimatedScale(
                    scale: badge > 0 ? 1 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: Container(
                        key: ValueKey(badge),
                        constraints: const BoxConstraints(minWidth: 18),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.xs,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : AppColors.terracotta,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: selected
                                ? AppColors.green
                                : AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          '$badge',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: selected ? AppColors.green : Colors.white,
                            fontSize: AppFont.caption,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
