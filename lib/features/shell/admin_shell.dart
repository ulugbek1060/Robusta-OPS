import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../state/branch_data.dart';
import '../customers/customers_screen.dart';
import '../live/live_screen.dart';
import '../live/pending_overlay.dart';
import '../menu/menu_screen.dart';
import '../orders/history_screen.dart';
import '../settings/more_screen.dart';

/// The branch panel: five tabs, with waiting app orders laid over all of
/// them so one is never missed whichever tab is open.
class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key});

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell>
    with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The stream may have died while the phone slept.
    if (state == AppLifecycleState.resumed) {
      ref.read(boardProvider.notifier).resumed();
      // The owner may have made the branch (in)active meanwhile.
      ref.invalidate(storeProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final newCount = ref.watch(
      boardProvider.select(
        (b) => b.orders.where((o) => o.status == OrderStatus.newOrder).length,
      ),
    );

    Widget badge(IconData icon) => newCount == 0
        ? Icon(icon)
        : Badge(label: Text('$newCount'), child: Icon(icon));

    return Stack(
      children: [
        Scaffold(
          body: IndexedStack(
            index: _tab,
            children: const [
              LiveScreen(),
              HistoryScreen(),
              MenuScreen(),
              CustomersScreen(),
              MoreScreen(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                icon: badge(AppIcons.listChecks),
                selectedIcon: badge(AppIcons.listChecksFill),
                label: s.navLive,
              ),
              NavigationDestination(
                icon: const Icon(AppIcons.clockCounterClockwise),
                selectedIcon: const Icon(AppIcons.clockCounterClockwiseFill),
                label: s.navHistory,
              ),
              NavigationDestination(
                icon: const Icon(AppIcons.forkKnife),
                selectedIcon: const Icon(AppIcons.forkKnifeFill),
                label: s.navMenu,
              ),
              NavigationDestination(
                icon: const Icon(AppIcons.users),
                selectedIcon: const Icon(AppIcons.usersFill),
                label: s.navCustomers,
              ),
              NavigationDestination(
                icon: const Icon(AppIcons.dotsThreeOutline),
                selectedIcon: const Icon(AppIcons.dotsThreeOutlineFill),
                label: s.navMore,
              ),
            ],
          ),
        ),
        const PendingOverlay(),
      ],
    );
  }
}
