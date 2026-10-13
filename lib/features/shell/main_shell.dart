import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/push_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../cart/cart_screen.dart';
import '../favorites/favorites_screen.dart';
import '../home/home_screen.dart';
import '../orders/order_detail_screen.dart';
import '../profile/profile_screen.dart';

/// Bottom padding that lets tab content scroll clear of the floating nav.
const kNavClearance = 110.0;

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final PageController _pages = PageController(
    initialPage: ref.read(tabIndexProvider),
  );

  @override
  void initState() {
    super.initState();
    // A tapped push may have cold-started the app, in which case the order was
    // waiting long before this shell (and the session's token) existed.
    Future.microtask(_openPushedOrder);
  }

  @override
  void dispose() {
    _pages.dispose();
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

    // The floating nav (or anything else, e.g. "View cart") is the source of
    // truth; this just slides the PageView to match whenever it changes.
    ref.listen<int>(tabIndexProvider, (_, next) {
      if (!_pages.hasClients) return;
      if (_pages.page?.round() == next) return;
      _pages.animateToPage(
        next,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          PageView(
            controller: _pages,
            // Tabs are switched from the nav bar only — swiping would fight
            // the horizontal carousels and lists inside each tab.
            physics: const NeverScrollableScrollPhysics(),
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

class _FloatingNav extends ConsumerWidget {
  const _FloatingNav();

  static const _tabs = [
    (Icons.home_rounded, Icons.home_outlined),
    (Icons.shopping_bag_rounded, Icons.shopping_bag_outlined),
    (Icons.favorite_rounded, Icons.favorite_border_rounded),
    (Icons.person_rounded, Icons.person_outline_rounded),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(tabIndexProvider);
    final count = ref.watch(
      cartProvider.select((c) => c.value?.itemCount ?? 0),
    );

    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 8),
      child: Container(
        height: 68,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.forest,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _tabs.length; i++)
              _NavItem(
                selected: i == index,
                icon: i == index ? _tabs[i].$1 : _tabs[i].$2,
                label: [
                  context.s.tabHome,
                  context.s.tabCart,
                  context.s.tabSaved,
                  context.s.tabProfile,
                ][i],
                badge: i == 1 ? count : 0,
                onTap: () => ref.read(tabIndexProvider.notifier).go(i),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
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
    final color = selected
        ? AppColors.forest
        : AppColors.cream.withValues(alpha: 0.85);
    return Expanded(
      flex: selected ? 22 : 12,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? AppColors.cream : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 22, color: color),
                    if (selected) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (badge > 0)
                  Positioned(
                    top: -8,
                    right: selected ? -22 : -10,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        '$badge',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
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
