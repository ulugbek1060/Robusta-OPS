import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/product.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import 'product_screen.dart';

/// A shelf product as a card (docs/products.md): photo, name, pack sizes and
/// the lowest price. Greyed out when the cart's branch has none.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.width});

  final ShopProduct product;
  final double? width;

  static const infoHeight = 92.0;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final packs = product.variants.map((v) => v.label).join(' · ');
    return Pressable(
      scale: 0.97,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ProductScreen(productId: product.id, initial: product),
        ),
      ),
      child: Opacity(
        opacity: product.soldOut ? 0.55 : 1,
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoffeeThumb(
                      imageUrl: product.imageUrl,
                      radius: 18,
                      fit: BoxFit.cover,
                    ),
                    if (product.soldOut)
                      Positioned(
                        left: AppSpace.sm,
                        bottom: AppSpace.sm,
                        child: _Badge(
                          s.soldOutHere,
                          color: AppColors.terracotta,
                        ),
                      )
                    else if (product.variants.any((v) => v.lowStock))
                      Positioned(
                        left: AppSpace.sm,
                        bottom: AppSpace.sm,
                        child: _Badge(s.lowStock, color: AppColors.bean),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
              SizedBox(
                height: infoHeight - AppSpace.md * 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.title,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ).copyWith(height: 1.15),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      packs,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.body,
                        color: AppColors.muted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      product.variants.length > 1
                          ? s.fromPrice(money(product.priceFrom, context.lang))
                          : money(product.priceFrom, context.lang),
                      style: sans(
                        fontSize: AppFont.bodyLg,
                        fontWeight: FontWeight.w800,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.xxs,
    ),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: sans(
        fontSize: AppFont.small,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
  );
}

/// A selectable pill: a pack size, a grind, a category.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.disabled = false,
    this.trailing,
  });

  final String label;
  final bool selected;
  final bool disabled;
  final String? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.93,
    onTap: disabled ? null : onTap,
    child: AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.curve,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x2l,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: selected ? AppColors.green : AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? AppColors.green : AppColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            const Icon(AppIcons.check, size: AppIcon.xs, color: Colors.white),
            const SizedBox(width: AppSpace.xxs),
          ],
          Text(
            label,
            style:
                sans(
                  fontSize: AppFont.bodyMd,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? Colors.white
                      : disabled
                      ? AppColors.muted
                      : AppColors.ink,
                ).copyWith(
                  decoration: disabled ? TextDecoration.lineThrough : null,
                ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.xs),
            Text(
              trailing!,
              style: sans(
                fontSize: AppFont.body,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.greenSoft : AppColors.muted,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The category's words, in the app's language.
String shopCategoryLabel(ShopCategory? c, AppLang lang) =>
    c?.labelIn(lang) ?? '';
