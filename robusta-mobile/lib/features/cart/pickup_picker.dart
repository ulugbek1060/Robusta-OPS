import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/motion.dart';

/// "When will you pick it up?" on the cart (docs/pickup-time.md): one row of
/// chips, "Now" first, then today's 10-minute times until closing. The server
/// checks the time again and stores it on the ticket as `pickupAt`.
class PickupSelection {
  const PickupSelection._(this.at);

  /// As soon as possible.
  static const now = PickupSelection._(null);

  /// Ready at [at].
  const PickupSelection.at(DateTime this.at);

  /// The chosen time, or null for "Now".
  final DateTime? at;

  bool get isNow => at == null;

  /// When the order should be ready, given [prepMinutes] to make it.
  DateTime readyAt(DateTime now, int prepMinutes) =>
      at ?? now.add(Duration(minutes: prepMinutes));

  /// The `pickup` field of `POST /orders`.
  Map<String, Object> toJson(DateTime now, int prepMinutes) => at == null
      ? const {'mode': 'asap'}
      : {'mode': 'scheduled', 'at': at!.toUtc().toIso8601String()};

  @override
  bool operator ==(Object other) => other is PickupSelection && other.at == at;

  @override
  int get hashCode => at.hashCode;
}

/// "10:44" on the phone's clock.
String clockText(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:'
      '${l.minute.toString().padLeft(2, '0')}';
}

/// Minutes after midnight of an "HH:mm", or null.
int? _clock(String? hhmm) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(hhmm?.trim() ?? '');
  if (m == null) return null;
  final h = int.parse(m[1]!), min = int.parse(m[2]!);
  return h < 24 && min < 60 ? h * 60 + min : null;
}

/// Today's pickup times after "Now", every 10 minutes: from at least 10
/// minutes after "Now" would be ready, to 10 minutes before the branch
/// closes. Hours that run past midnight, or unreadable ones, give the next
/// six hours (still today only).
List<DateTime> pickupSlots(
  DateTime now, {
  int prepMinutes = 5,
  String? opensAt,
  String? closesAt,
}) {
  final from = now.add(Duration(minutes: prepMinutes + 10));
  final start = DateTime(
    from.year,
    from.month,
    from.day,
    from.hour,
  ).add(Duration(minutes: (from.minute / 10).ceil() * 10));
  final open = _clock(opensAt), close = _clock(closesAt);
  final today = DateTime(now.year, now.month, now.day);
  final end = open != null && close != null && close > open
      ? today.add(Duration(minutes: close - 10))
      : now.add(const Duration(hours: 6));
  return [
    for (var t = start; !t.isAfter(end); t = t.add(const Duration(minutes: 10)))
      if (t.day == now.day) t,
  ];
}

/// The block on the cart screen: a title, a scrolling row of time chips, and
/// a line saying when the barista starts.
class PickupPicker extends StatefulWidget {
  const PickupPicker({
    super.key,
    required this.selection,
    required this.prepMinutes,
    required this.onChanged,
    this.opensAt,
    this.closesAt,
  });

  final PickupSelection selection;
  final int prepMinutes;
  final String? opensAt;
  final String? closesAt;
  final ValueChanged<PickupSelection> onChanged;

  @override
  State<PickupPicker> createState() => _PickupPickerState();
}

class _PickupPickerState extends State<PickupPicker> {
  late Timer _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    // The times follow the clock.
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      // A chosen time that's now too soon to make goes back to "Now".
      final at = widget.selection.at;
      if (at != null &&
          at.isBefore(_now.add(Duration(minutes: widget.prepMinutes)))) {
        widget.onChanged(PickupSelection.now);
      }
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final sel = widget.selection;
    final prep = widget.prepMinutes;
    final slots = pickupSlots(
      _now,
      prepMinutes: prep,
      opensAt: widget.opensAt,
      closesAt: widget.closesAt,
    );
    // Keep the chosen time on the row until the clock passes it.
    if (sel.at != null && !slots.contains(sel.at)) {
      slots
        ..add(sel.at!)
        ..sort();
    }
    final ready = clockText(sel.readyAt(_now, prep));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.pickupTitle,
          style: sans(
            fontSize: AppFont.h1,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        SizedBox(
          height: 68,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [
              _Chip(
                title: s.pickupNow,
                sub: '~${clockText(_now.add(Duration(minutes: prep)))}',
                selected: sel.isNow,
                onTap: () => widget.onChanged(PickupSelection.now),
              ),
              for (final t in slots) ...[
                const SizedBox(width: AppSpace.md),
                _Chip(
                  title: clockText(t),
                  sub: s.pickupInMin(
                    (t.difference(_now).inSeconds / 60).ceil(),
                  ),
                  selected: t == sel.at,
                  onTap: () => widget.onChanged(PickupSelection.at(t)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        Row(
          children: [
            Icon(AppIcons.quick, size: 18, color: AppColors.bean),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                sel.isNow ? s.pickupHintNow(ready) : s.pickupHintLater(ready),
                style: sans(
                  fontSize: AppFont.bodyLg,
                  fontWeight: FontWeight.w600,
                  color: AppColors.bean,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.title,
    required this.sub,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String sub;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.curve,
        constraints: const BoxConstraints(minWidth: 84),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.green : AppColors.card,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              maxLines: 1,
              style: sans(
                fontSize: AppFont.titleMd,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.onGreen : AppColors.ink,
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(
              sub,
              maxLines: 1,
              style: sans(
                fontSize: AppFont.bodyMd,
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppColors.onGreen.withValues(alpha: 0.8)
                    : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
