import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../home/home_screen.dart';
import '../shell/main_shell.dart';
import '../../core/app_icons.dart';

/// Drinks the customer saved. Stored on this device: the API has no favourites endpoint.
class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(favoritesProvider);
    final menu = ref.watch(menuProvider);

    return SafeArea(
      bottom: false,
      child: StateSwitcher(
        child: menu.when(
          loading: () => const Center(
            key: ValueKey('loading'),
            child: CircularProgressIndicator(),
          ),
          error: (e, _) => ErrorRetry(
            key: const ValueKey('error'),
            error: e,
            onRetry: () => ref.invalidate(menuProvider),
          ),
          data: (items) {
            // Anything taken off the menu since it was saved is simply not shown.
            final favs = [
              for (final i in items)
                if (saved.contains(i.id)) i,
            ];
            return CustomScrollView(
              key: const ValueKey('data'),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.page,
                      AppSpace.x2l,
                      AppSpace.page,
                      AppSpace.x3l,
                    ),
                    child: ScreenTitle(
                      context.s.favorites,
                      subtitle: context.s.savedCount(favs.length),
                    ),
                  ),
                ),
                if (favs.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Empty(),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.page,
                      0,
                      AppSpace.page,
                      kNavClearance,
                    ),
                    // The same cards and staggered grid as the home menu.
                    sliver: SliverToBoxAdapter(
                      child: DrinkGrid(items: favs, heroPrefix: 'saved'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.x8l,
        0,
        AppSpace.x8l,
        kNavClearance,
      ),
      child: FadeSlideIn(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Motion.slow,
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(
                  color: AppColors.sage,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  AppIcons.saved,
                  size: AppIcon.xxl,
                  color: AppColors.green,
                ),
              ),
            ),
            const SizedBox(height: AppSpace.page),
            Text(
              context.s.favoritesEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: AppFont.bodyLg,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
