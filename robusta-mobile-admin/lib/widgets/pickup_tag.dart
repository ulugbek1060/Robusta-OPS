import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/i18n/strings.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';

/// "HH:mm" on the phone's clock.
String hhmm(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

/// When the customer collects an app ticket (docs/pickup-time.md):
/// "⚡ Now · ready by 10:44", or "⏰ Pickup 11:20 · 35 min left". It turns
/// red within 10 minutes of a scheduled time, and once that time has passed.
/// Nothing for a ticket with no pickup time (counter tickets).
class PickupTag extends StatelessWidget {
  const PickupTag({super.key, required this.order, this.now});

  final Order order;

  /// For tests; the current time otherwise.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final at = order.pickupAt;
    if (at == null) return const SizedBox.shrink();
    final s = S.of(context);
    final c = context.colors;
    final left = at.difference(now ?? DateTime.now()).inMinutes;

    final String text;
    final Color color;
    if (!order.pickupScheduled) {
      text = s.pickupNow(hhmm(at));
      color = c.amber;
    } else {
      final when = s.pickupAt(hhmm(at));
      text = left < 0
          ? '$when · ${s.pickupLate(-left)}'
          : '$when · ${s.pickupLeft(left)}';
      color = left <= 10 ? c.terracotta : c.forest;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          order.pickupScheduled ? AppIcons.clockFill : AppIcons.lightningFill,
          size: 15,
          color: color,
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(
          child: Text(
            text,
            style: sans(
              fontSize: AppFont.bodyMd,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
