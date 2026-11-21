import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/shelf_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/range_picker.dart';

/// Stock in and out for a period (managers only): each product's opening and
/// closing count, what came in and went out between, and what the sales
/// earned. The web panel's turnover table, one card per row.
class TurnoverTab extends ConsumerStatefulWidget {
  const TurnoverTab({super.key});

  @override
  ConsumerState<TurnoverTab> createState() => _TurnoverTabState();
}

class _TurnoverTabState extends ConsumerState<TurnoverTab> {
  DayRange _range = DayRange.lastDays(30);
  TurnoverGroup _group = TurnoverGroup.variant;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final key = (_range, _group);
    final report = ref.watch(turnoverProvider(key));

    return RefreshIndicator(
      onRefresh: () => ref.refresh(turnoverProvider(key).future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.x7l),
        children: [
          const SizedBox(height: AppSpace.sm),
          RangePicker(
            value: _range,
            onChanged: (r) => setState(() => _range = r ?? _range),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              0,
            ),
            child: SegmentedButton<TurnoverGroup>(
              showSelectedIcon: false,
              segments: [
                for (final g in TurnoverGroup.values)
                  ButtonSegment(value: g, label: Text(s.group(g))),
              ],
              selected: {_group},
              onSelectionChanged: (v) => setState(() => _group = v.first),
            ),
          ),
          ...report.when(
            skipLoadingOnRefresh: true,
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(60),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [
              ErrorRetry(
                error: e,
                onRetry: () => ref.invalidate(turnoverProvider(key)),
              ),
            ],
            data: (r) => _report(context, r, s, lang),
          ),
        ],
      ),
    );
  }

  List<Widget> _report(
    BuildContext context,
    TurnoverReport r,
    S s,
    AppLang lang,
  ) {
    final t = r.totals;
    final pad = const EdgeInsets.symmetric(horizontal: AppSpace.page);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.x3l,
          AppSpace.page,
          0,
        ),
        child: KpiGrid(
          tiles: [
            KpiTile(label: s.revenue, value: shortMoney(t.revenue, lang)),
            KpiTile(
              label: s.grossProfit,
              value: shortMoney(t.grossProfit, lang),
              sub: t.markupPct == null ? null : s.markupPct(t.markupPct!),
            ),
            KpiTile(label: s.soldUnits, value: '${t.sold}'),
            KpiTile(
              label: s.closing,
              value: '${t.closing}',
              sub: t.stockValue == null ? null : money(t.stockValue!, lang),
            ),
          ],
        ),
      ),
      if (r.warnings > 0)
        _Note(text: s.turnoverWarnings(r.warnings), warn: true),
      if (t.unknownCostUnits > 0)
        _Note(text: s.unknownCostUnits(t.unknownCostUnits), warn: true),
      _Note(text: s.turnoverHint),
      if (r.rows.isEmpty)
        EmptyState(icon: AppIcons.chartBar, text: s.turnoverEmpty),
      for (final row in r.rows)
        Padding(
          padding: pad.copyWith(top: AppSpace.lg),
          child: _RowCard(row: row, group: _group),
        ),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.warn = false});

  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.lg,
      AppSpace.page,
      0,
    ),
    child: Text(
      text,
      style: sans(
        fontSize: AppFont.body,
        fontWeight: warn ? FontWeight.w600 : FontWeight.w400,
        color: warn ? context.colors.danger : context.colors.muted,
      ),
    ),
  );
}

/// One report row: the counts on one line, the money below.
class _RowCard extends StatelessWidget {
  const _RowCard({required this.row, required this.group});

  final TurnoverFigures row;
  final TurnoverGroup group;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final c = context.colors;
    final title = switch (group) {
      TurnoverGroup.category => s.categoryOf(row.category),
      _ => row.name.isEmpty ? '—' : row.name,
    };
    final counts = [
      (s.opening, '${row.opening}'),
      (s.received, '+${row.received}'),
      (s.soldUnits, '−${row.sold}'),
      if (row.returned != 0) (s.returned, '+${row.returned}'),
      if (row.writtenOff != 0) (s.writtenOff, '−${row.writtenOff}'),
      if (row.adjusted != 0)
        (s.countAdjusted, '${row.adjusted > 0 ? '+' : ''}${row.adjusted}'),
      (s.closing, '${row.closing}'),
    ];
    final money4 = [
      (s.revenue, money(row.revenue, lang)),
      (s.costOfSales, money(row.cost, lang)),
      (s.grossProfit, money(row.grossProfit, lang)),
      if (row.markupPct != null) (s.markup, '${row.markupPct!.round()}%'),
      if (row.sellThroughPct != null)
        (s.sellThrough, '${row.sellThroughPct!.round()}%'),
      if (row.daysOfStock != null)
        (s.daysOfStock, '${row.daysOfStock!.round()}'),
      if (row.stockValue != null)
        (s.stockValueLabel, money(row.stockValue!, lang)),
    ];

    Widget grid(List<(String, String)> cells) => Wrap(
      spacing: AppSpace.x2l,
      runSpacing: AppSpace.sm,
      children: [
        for (final (label, value) in cells)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: sans(fontSize: AppFont.small, color: c.muted),
              ),
              Text(
                value,
                style: sans(
                  fontSize: AppFont.bodyMd,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
      ],
    );

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: display(AppFont.title)),
          if (group == TurnoverGroup.variant && row.variant.isNotEmpty)
            Text(
              row.variant,
              style: sans(fontSize: AppFont.body, color: c.muted),
            ),
          const SizedBox(height: AppSpace.md),
          grid(counts),
          Divider(height: AppSpace.x3l, color: c.line),
          grid(money4),
        ],
      ),
    );
  }
}
