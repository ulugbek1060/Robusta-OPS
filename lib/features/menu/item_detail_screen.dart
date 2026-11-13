import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../core/app_icons.dart';

/// Detail for one drink. The design's size/milk/add-on pickers have no API behind them,
/// so this shows what the menu really carries: roast, origin, caffeine, calories, prep time
/// and ingredients.
class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.item,
    this.heroTag,
    this.tint,
  });

  final MenuItem item;

  /// The tag the opening card wrapped its cup in, so the cup flies here.
  final String? heroTag;

  /// The opening card's colour; the header wears it so the two read as one.
  final Color? tint;

  @override
  ConsumerState<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends ConsumerState<ItemDetailScreen> {
  int _qty = 1;
  bool _busy = false;

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final s = context.s;
    setState(() => _busy = true);
    try {
      await ref.read(cartProvider.notifier).add(widget.item, qty: _qty);
      nav.pop();
      showSnack(
        messenger,
        s.addedQty(_qty, widget.item.name),
        kind: SnackKind.success,
        actionLabel: s.viewCart,
        onAction: () => ref.read(tabIndexProvider.notifier).go(1),
      );
    } catch (e) {
      if (mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _cup(MenuItem item) {
    final cup = CoffeeThumb(imageUrl: item.imageUrl, category: item.category);
    final tag = widget.heroTag;
    return tag == null ? cup : Hero(tag: tag, child: cup);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final saved = ref.watch(
      favoritesProvider.select((f) => f.contains(item.id)),
    );
    final facts = <(String, String)>[
      if (item.roast?.isNotEmpty ?? false)
        (context.s.roast, roastLabel(item.roast!, context.lang)),
      if (item.origin?.isNotEmpty ?? false) (context.s.origin, item.origin!),
      if (item.caffeineMg != null)
        (context.s.caffeine, context.s.mg(item.caffeineMg!)),
      if (item.calories != null)
        (context.s.calories, context.s.kcal(item.calories!)),
      if (item.prepMinutes != null)
        (context.s.prep, context.s.minutes(item.prepMinutes!)),
    ];

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                height: MediaQuery.paddingOf(context).top + 440,
                decoration: BoxDecoration(
                  color:
                      widget.tint ?? AppColors.cardTints[item.id.hashCode % 4],
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(40),
                  ),
                ),
                child: Stack(
                  children: [
                    // Square like the "Top picks" card's photo, only larger, so
                    // the hero flight is a clean scale-up.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 16,
                      child: Center(
                        child: SizedBox(
                          width: 330,
                          height: 330,
                          child: _cup(item),
                        ),
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 20,
                      right: 20,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          RoundIconButton(
                            icon: IconlyLight.arrow_left_2,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          RoundIconButton(
                            icon: saved ? IconlyBold.heart : IconlyLight.heart,
                            color: AppColors.terracotta,
                            onTap: () => ref
                                .read(favoritesProvider.notifier)
                                .toggle(item.id),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.page,
                  AppSpace.page,
                  130,
                ),
                child: FadeSlideIn(
                  delay: const Duration(milliseconds: 120),
                  offset: const Offset(0, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.category != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.xl,
                            vertical: AppSpace.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.sage,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.category!.labelIn(context.lang),
                            style: const TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.w600,
                              fontSize: AppFont.body,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpace.lg),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: display(AppFont.display),
                            ),
                          ),
                          const SizedBox(width: AppSpace.lg),
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.sm),
                            child: Text(
                              money(item.price, context.lang),
                              style: display(
                                AppFont.h2,
                                color: AppColors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.md),
                        Text(
                          item.description,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: AppFont.title,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (facts.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.x5l),
                        Text(context.s.details, style: overline()),
                        const SizedBox(height: AppSpace.md),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final (n, f) in facts.indexed)
                              FadeSlideIn(
                                delay: Motion.stagger(n + 3),
                                offset: const Offset(0, 16),
                                child: _FactTile(label: f.$1, value: f.$2),
                              ),
                          ],
                        ),
                      ],
                      if (item.ingredients.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.x5l),
                        Text(context.s.ingredients, style: overline()),
                        const SizedBox(height: AppSpace.md),
                        for (final i in item.ingredients)
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpace.sm),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.x3l,
                              vertical: AppSpace.xl,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    i.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: AppFont.bodyLg,
                                    ),
                                  ),
                                ),
                                Text(
                                  i.amount,
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FadeSlideIn(
              delay: const Duration(milliseconds: 180),
              offset: const Offset(0, 80),
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.xl,
                  AppSpace.page,
                  AppSpace.xl + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.forest.withValues(alpha: 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    QtyStepper(
                      qty: _qty,
                      onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
                      onPlus: _qty < 99 ? () => setState(() => _qty++) : null,
                    ),
                    const SizedBox(width: AppSpace.xl),
                    Expanded(
                      child: PillButton(
                        label: context.s.addToOrder(
                          money(item.price * _qty, context.lang),
                        ),
                        onPressed: _add,
                        loading: _busy,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 96),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.x3l,
      vertical: AppSpace.lg,
    ),
    decoration: BoxDecoration(
      color: AppColors.sage.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: AppFont.bodyLg,
            color: AppColors.forest,
          ),
        ),
        const SizedBox(height: AppSpace.hair),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: AppFont.small,
          ),
        ),
      ],
    ),
  );
}
