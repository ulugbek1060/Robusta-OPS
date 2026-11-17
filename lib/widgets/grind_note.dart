import 'package:flutter/material.dart';

import '../core/i18n/strings.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';

/// Under a shelf product's line (docs/products.md): "From the shelf", and the
/// grind in capitals when the customer asked for one — a missed grind means
/// the wrong bag handed over.
class GrindNote extends StatelessWidget {
  const GrindNote({super.key, required this.line});

  final OrderLine line;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(
        spacing: AppSpace.xs,
        runSpacing: 2,
        children: [
          _Tag(s.fromShelf, color: context.colors.muted),
          if (line.needsGrinding)
            _Tag(
              s.grindIt(s.grindName(line.grindId!).toUpperCase()),
              color: Colors.orange.shade800,
              strong: true,
            ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.color, this.strong = false});

  final String text;
  final Color color;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: 1),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: sans(
        fontSize: AppFont.small,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
        color: color,
      ),
    ),
  );
}
