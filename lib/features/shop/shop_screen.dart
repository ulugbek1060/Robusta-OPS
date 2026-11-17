import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/product.dart';
import '../../state/branch_state.dart';
import '../../state/shop_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import 'shop_widgets.dart';

/// The whole shop (docs/products.md): every shelf product, by category. At
/// the cart's branch, what it has comes first; the rest is greyed out.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  ShopCategory? _category;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final products = ref.watch(shopProductsProvider);
    final branch = ref.watch(currentBranchProvider);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.green,
          onRefresh: () async {
            ref.invalidate(shopProductsProvider);
            await ref
                .read(shopProductsProvider.future)
                .catchError((_) => <ShopProduct>[]);
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.lg,
                    AppSpace.page,
                    AppSpace.lg,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RoundIconButton(
                        icon: AppIcons.back,
                        onTap: () => Navigator.of(context).pop(),
                        size: 42,
                      ),
                      const SizedBox(width: AppSpace.xl),
                      Expanded(
                        child: ScreenTitle(
                          s.shopTitle,
                          subtitle: s.shopSubtitle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (branch == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.page,
                      0,
                      AppSpace.page,
                      AppSpace.lg,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.info,
                          size: AppIcon.sm,
                          color: AppColors.muted,
                        ),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(
                          child: Text(
                            s.pickBranchForStock,
                            style: sans(
                              fontSize: AppFont.body,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ...products.when(
                loading: () => [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorRetry(
                      error: e,
                      onRetry: () => ref.invalidate(shopProductsProvider),
                    ),
                  ),
                ],
                data: (all) => _content(context, all),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, List<ShopProduct> all) {
    final s = context.s;
    if (all.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(s.shopEmpty, style: sans(color: AppColors.muted)),
          ),
        ),
      ];
    }
    final categories = [
      for (final c in ShopCategory.values)
        if (all.any((p) => p.category == c)) c,
    ];
    final shown = _category == null
        ? all
        : all.where((p) => p.category == _category).toList();

    return [
      if (categories.length > 1)
        SliverToBoxAdapter(
          child: SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              children: [
                ChoicePill(
                  label: s.allCategories,
                  selected: _category == null,
                  onTap: () => setState(() => _category = null),
                ),
                for (final c in categories) ...[
                  const SizedBox(width: AppSpace.sm),
                  ChoicePill(
                    label: c.labelIn(context.lang),
                    selected: _category == c,
                    onTap: () => setState(() => _category = c),
                  ),
                ],
              ],
            ),
          ),
        ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xl,
          AppSpace.page,
          AppSpace.x8l + MediaQuery.paddingOf(context).bottom,
        ),
        sliver: SliverLayoutBuilder(
          builder: (context, box) {
            const gap = AppSpace.xl;
            final columns = box.crossAxisExtent > 520 ? 3 : 2;
            final width = (box.crossAxisExtent - gap * (columns - 1)) / columns;
            return SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
                // Square photo, then the info block, inside the card's padding.
                mainAxisExtent:
                    width -
                    AppSpace.md * 2 +
                    ProductCard.infoHeight +
                    AppSpace.md,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => FadeSlideIn(
                  delay: Motion.stagger(i),
                  child: ProductCard(product: shown[i]),
                ),
                childCount: shown.length,
              ),
            );
          },
        ),
      ),
    ];
  }
}
