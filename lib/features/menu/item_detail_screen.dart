import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Detail for one drink. The design's size/milk/add-on pickers have no API behind them,
/// so this shows what the menu really carries: roast, origin, caffeine, calories, prep time
/// and ingredients.
class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({super.key, required this.item});

  final MenuItem item;

  @override
  ConsumerState<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends ConsumerState<ItemDetailScreen> {
  int _qty = 1;
  bool _busy = false;

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(cartProvider.notifier).add(widget.item, qty: _qty);
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Added ${_qty > 1 ? '$_qty × ' : ''}${widget.item.name}',
            ),
            action: SnackBarAction(
              label: 'View cart',
              onPressed: () => ref.read(tabIndexProvider.notifier).go(1),
            ),
          ),
        );
    } catch (e) {
      if (mounted) showMessage(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final saved = ref.watch(
      favoritesProvider.select((f) => f.contains(item.id)),
    );
    final facts = <(String, String)>[
      if (item.roast?.isNotEmpty ?? false) ('Roast', item.roast!),
      if (item.origin?.isNotEmpty ?? false) ('Origin', item.origin!),
      if (item.caffeineMg != null) ('Caffeine', '${item.caffeineMg} mg'),
      if (item.calories != null) ('Calories', '${item.calories} kcal'),
      if (item.prepMinutes != null) ('Prep', '${item.prepMinutes} min'),
    ];

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 320,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoffeeThumb(
                      imageUrl: item.imageUrl,
                      category: item.category,
                      radius: 0,
                    ).clipBottom(36),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 8,
                      left: 20,
                      right: 20,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          RoundIconButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          RoundIconButton(
                            icon: saved
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 130),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.category != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.sage,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.category!.label,
                          style: const TextStyle(
                            color: AppColors.forest,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(item.name, style: display(32))),
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            money(item.price),
                            style: display(24, color: AppColors.green),
                          ),
                        ),
                      ],
                    ),
                    if (item.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        item.description,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 16,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (facts.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('DETAILS', style: overline()),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (final f in facts)
                            _FactTile(label: f.$1, value: f.$2),
                        ],
                      ),
                    ],
                    if (item.ingredients.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('INGREDIENTS', style: overline()),
                      const SizedBox(height: 10),
                      for (final i in item.ingredients)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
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
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                i.amount,
                                style: const TextStyle(color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                14 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: AppColors.cream,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.forest.withValues(alpha: 0.08),
                    blurRadius: 20,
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
                  const SizedBox(width: 14),
                  Expanded(
                    child: PillButton(
                      label: 'Add to order · ${money(item.price * _qty)}',
                      onPressed: _add,
                      loading: _busy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on Widget {
  /// Rounds only the bottom corners, like the design's hero image.
  Widget clipBottom(double r) => ClipRRect(
    borderRadius: BorderRadius.vertical(bottom: Radius.circular(r)),
    child: this,
  );
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 96),
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.line),
    ),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      ],
    ),
  );
}
