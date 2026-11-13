import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../data/models/menu.dart';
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
                      subtitle:
                          '${favs.length} ${favs.length == 1 ? 'drink' : 'drinks'} saved',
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
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            mainAxisExtent: 246,
                          ),
                      itemCount: favs.length,
                      itemBuilder: (_, i) => FadeSlideIn(
                        key: ValueKey(favs[i].id),
                        delay: Motion.stagger(i),
                        child: _FavCard(item: favs[i]),
                      ),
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
                  IconlyLight.heart,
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

class _FavCard extends ConsumerWidget {
  const _FavCard({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Pressable(
    onTap: () => openItem(context, item),
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 112,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CoffeeThumb(imageUrl: item.imageUrl, category: item.category),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () =>
                          ref.read(favoritesProvider.notifier).toggle(item.id),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          IconlyBold.heart,
                          size: AppIcon.sm,
                          color: AppColors.terracotta,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: AppFont.bodyLg,
              ),
            ),
            Text(
              menuSubtitle(item, context.lang),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: AppFont.body,
              ),
            ),
            const Spacer(),
            PillButton(
              label: context.s.reorder(money(item.price, context.lang)),
              onPressed: () => quickAdd(context, ref, item),
              style: PillStyle.outline,
              height: AppSize.buttonSm,
              fontSize: AppFont.bodyMd,
            ),
          ],
        ),
      ),
    ),
  );
}
