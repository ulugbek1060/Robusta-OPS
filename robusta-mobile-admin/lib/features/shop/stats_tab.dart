import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/shelf_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/range_picker.dart';

/// The shop's statistics for a period (managers only), as on the web panel:
/// headline figures against the period before, revenue over time, where it
/// came from, the best sellers, and what is running out or not selling.
class StatsTab extends ConsumerStatefulWidget {
  const StatsTab({super.key});

  @override
  ConsumerState<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends ConsumerState<StatsTab> {
  DayRange _range = DayRange.lastDays(30);

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(shopStatsProvider(_range));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(shopStatsProvider(_range).future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.x7l),
        children: [
          const SizedBox(height: AppSpace.sm),
          RangePicker(
            value: _range,
            onChanged: (r) => setState(() => _range = r ?? _range),
          ),
          ...stats.when(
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
                onRetry: () => ref.invalidate(shopStatsProvider(_range)),
              ),
            ],
            data: (st) => [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.x3l,
                  AppSpace.page,
                  0,
                ),
                child: _Body(stats: st),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.stats});

  final ShopStats stats;

  /// "+12% vs previous", or that there was nothing before.
  static String _delta(S s, num now, num before) {
    if (before == 0) return now == 0 ? '' : s.noPrev;
    final pct = ((now - before) / before * 100).round();
    return '${pct >= 0 ? '+' : ''}$pct% ${s.vsPrev}';
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final k = stats.kpis;
    final p = stats.prev;
    const gap = SizedBox(height: AppSpace.x3l);

    Money4 channel(Money4 m) => Money4(
      label: s.channel(Channel.parse(m.label)),
      revenue: m.revenue,
      cost: m.cost,
      grossProfit: m.grossProfit,
      units: m.units,
    );
    Money4 category(Money4 m) => Money4(
      label: s.categoryOf(m.label),
      revenue: m.revenue,
      cost: m.cost,
      grossProfit: m.grossProfit,
      units: m.units,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(
          tiles: [
            KpiTile(
              label: s.revenue,
              value: shortMoney(k.revenue, lang),
              sub: _delta(s, k.revenue, p.revenue),
            ),
            KpiTile(
              label: s.grossProfit,
              value: shortMoney(k.grossProfit, lang),
              sub: k.markupPct == null
                  ? _delta(s, k.grossProfit, p.grossProfit)
                  : s.markupPct(k.markupPct!),
            ),
            KpiTile(
              label: s.unitsSold,
              value: '${k.units}',
              sub: _delta(s, k.units, p.units),
            ),
            KpiTile(
              label: s.avgTicket,
              value: money(k.avgTicket, lang),
              sub: _delta(s, k.avgTicket, p.avgTicket),
            ),
            KpiTile(label: s.writtenOff, value: money(k.writeOffValue, lang)),
            KpiTile(
              label: s.stockValueLabel,
              value: shortMoney(stats.stockValue, lang),
            ),
          ],
        ),
        if (k.unknownCostUnits > 0) ...[
          const SizedBox(height: AppSpace.lg),
          Text(
            s.unknownCostUnits(k.unknownCostUnits),
            style: sans(
              fontSize: AppFont.body,
              fontWeight: FontWeight.w600,
              color: context.colors.danger,
            ),
          ),
        ],
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.revenueByDay, style: display(AppFont.titleLg)),
              const SizedBox(height: AppSpace.xl),
              SizedBox(height: 140, child: _Bars(series: stats.series)),
            ],
          ),
        ),
        gap,
        _BarList(
          title: s.byCategory,
          rows: stats.byCategory.map(category).toList(),
        ),
        gap,
        _BarList(
          title: s.byChannel,
          rows: stats.byChannel.map(channel).toList(),
        ),
        gap,
        _BarList(title: s.mostSold, rows: stats.topSold, units: true),
        gap,
        _BarList(title: s.mostProfitable, rows: stats.topProfit, profit: true),
        gap,
        _Lines(
          title: s.runningOut,
          empty: s.runningOutNone,
          lines: [
            for (final l in stats.runningOut)
              (
                '${l.name} · ${l.variant}',
                l.daysOfStock == null ? '' : s.daysLeft(l.daysOfStock!),
                s.soldOnShelf(l.sold, l.qty),
              ),
          ],
          warn: true,
        ),
        gap,
        _Lines(
          title: s.slowMovers,
          empty: s.slowNone,
          lines: [
            for (final l in stats.slowMovers)
              ('${l.name} · ${l.variant}', '', s.soldOnShelf(l.sold, l.qty)),
          ],
        ),
        if (stats.writeoffs.isNotEmpty) ...[
          gap,
          _Lines(
            title: s.writeoffs,
            empty: '',
            lines: [
              for (final (name, units, value) in stats.writeoffs)
                (name, money(value, lang), s.unitsN(units)),
            ],
          ),
        ],
      ],
    );
  }
}

/// Revenue per day (or week), with the profit share shaded darker.
class _Bars extends StatelessWidget {
  const _Bars({required this.series});

  final List<(String, Money4)> series;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final peak = series.fold<num>(0, (a, b) => math.max(a, b.$2.revenue));
    final gap = series.length > 40 ? 1.0 : 3.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (_, m) in series)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gap / 2),
              child: FractionallySizedBox(
                heightFactor: peak == 0
                    ? 0.02
                    : math.max(0.02, m.revenue / peak).toDouble(),
                alignment: Alignment.bottomCenter,
                child: Container(
                  decoration: BoxDecoration(
                    color: m.revenue == 0 ? c.line : c.green,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A titled list of rows with a bar for each one's share of the first.
class _BarList extends StatelessWidget {
  const _BarList({
    required this.title,
    required this.rows,
    this.units = false,
    this.profit = false,
  });

  final String title;
  final List<Money4> rows;

  /// Rank and show by units sold.
  final bool units;

  /// Rank and show by gross profit.
  final bool profit;

  num _value(Money4 m) => units
      ? m.units
      : profit
      ? m.grossProfit
      : m.revenue;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final c = context.colors;
    final peak = rows.fold<num>(0, (a, m) => math.max(a, _value(m)));
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: display(AppFont.titleLg)),
          const SizedBox(height: AppSpace.lg),
          if (rows.isEmpty)
            Text(
              s.noSales,
              style: sans(fontSize: AppFont.body, color: c.muted),
            ),
          for (final m in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.label,
                          style: sans(
                            fontSize: AppFont.bodyMd,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        units ? s.unitsN(m.units) : money(_value(m), lang),
                        style: sans(fontSize: AppFont.bodyMd),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: peak == 0
                          ? 0
                          : (_value(m) / peak).clamp(0, 1).toDouble(),
                      minHeight: 6,
                      backgroundColor: c.line,
                      color: c.green,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A titled list of (title, figure, detail) rows.
class _Lines extends StatelessWidget {
  const _Lines({
    required this.title,
    required this.empty,
    required this.lines,
    this.warn = false,
  });

  final String title;
  final String empty;
  final List<(String, String, String)> lines;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: display(AppFont.titleLg)),
          const SizedBox(height: AppSpace.md),
          if (lines.isEmpty)
            Text(
              empty,
              style: sans(fontSize: AppFont.body, color: c.muted),
            ),
          for (final (name, figure, detail) in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: sans(
                            fontSize: AppFont.bodyMd,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          detail,
                          style: sans(fontSize: AppFont.body, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  if (figure.isNotEmpty)
                    Text(
                      figure,
                      style: sans(
                        fontSize: AppFont.bodyMd,
                        fontWeight: FontWeight.w600,
                        color: warn ? c.danger : null,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
