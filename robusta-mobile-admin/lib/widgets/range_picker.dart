import 'package:flutter/material.dart';

import '../core/app_icons.dart';
import '../core/i18n/strings.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';

/// The web panel's date presets (DateRangePicker.tsx) as a row of chips, plus
/// "Pick dates" for any range. With [allowAny], a first chip clears the range
/// (null), for lists that are not reports.
class RangePicker extends StatelessWidget {
  const RangePicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowAny = false,
  });

  final DayRange? value;
  final ValueChanged<DayRange?> onChanged;
  final bool allowAny;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// The presets, in the web's order.
  static List<(String, DayRange)> presets(S s) {
    final t = _today();
    final yesterday = t.subtract(const Duration(days: 1));
    final lastMonthEnd = DateTime(t.year, t.month, 0);
    return [
      (s.rangeToday, DayRange(t, t)),
      (s.rangeYesterday, DayRange(yesterday, yesterday)),
      (s.lastDays(7), DayRange.lastDays(7)),
      (s.lastDays(30), DayRange.lastDays(30)),
      (s.rangeMonth, DayRange(DateTime(t.year, t.month), t)),
      (
        s.rangeLastMonth,
        DayRange(DateTime(lastMonthEnd.year, lastMonthEnd.month), lastMonthEnd),
      ),
      (s.rangeYear, DayRange(DateTime(t.year), t)),
    ];
  }

  Future<void> _pick(BuildContext context) async {
    final t = _today();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(t.year - 3),
      lastDate: t,
      initialDateRange: value == null
          ? null
          : DateTimeRange(start: value!.from, end: value!.to),
    );
    if (picked != null) onChanged(DayRange(picked.start, picked.end));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final all = presets(s);
    final isPreset = value == null || all.any((p) => p.$2 == value);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        children: [
          if (allowAny) _chip(s.anyDate, value == null, () => onChanged(null)),
          for (final (label, range) in all)
            _chip(label, value == range, () => onChanged(range)),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.sm),
            child: ChoiceChip(
              avatar: const Icon(AppIcons.calendar, size: 18),
              label: Text(
                isPreset
                    ? s.rangePick
                    : '${_d(value!.from)} – ${_d(value!.to)}',
              ),
              selected: !isPreset,
              onSelected: (_) => _pick(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: AppSpace.sm),
    child: ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    ),
  );

  /// `14.11`, or `14.11.25` outside this year.
  static String _d(DateTime d) {
    final dm =
        '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    return d.year == DateTime.now().year
        ? dm
        : '$dm.${(d.year % 100).toString().padLeft(2, '0')}';
  }
}
