import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../state/shop_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/motion.dart';
import 'shop_screen.dart';
import 'shop_widgets.dart';

/// On home, under the best sellers: coffee to take home from the shelf
/// (docs/products.md), with a way into the whole shop. Hidden while the shop
/// has nothing.
class ShopRow extends ConsumerWidget {
  const ShopRow({super.key});

  static const _cardWidth = 150.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(shopProductsProvider).value;
    if (products == null || products.isEmpty) return const SizedBox.shrink();
    final s = context.s;
    void openShop() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ShopScreen()));

    return FadeSlideIn(
      delay: Motion.stagger(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.x4l,
              AppSpace.lg,
              AppSpace.sm,
            ),
            child: Row(
              children: [
                Icon(AppIcons.shop, size: AppIcon.md, color: AppColors.green),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Text(s.shopTitle, style: display(AppFont.h3))),
                TextButton(
                  onPressed: openShop,
                  style: TextButton.styleFrom(foregroundColor: AppColors.green),
                  child: Text(
                    s.seeAll,
                    style: sans(
                      fontSize: AppFont.bodyLg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: _cardWidth + ProductCard.infoHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              itemCount: products.length.clamp(0, 8),
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xl),
              itemBuilder: (_, i) => FadeSlideIn(
                delay: Motion.stagger(i),
                offset: const Offset(30, 0),
                child: ProductCard(product: products[i], width: _cardWidth),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
