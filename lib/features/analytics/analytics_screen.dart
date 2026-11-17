import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Completed tickets only: a cancelled or open ticket is not money yet.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final data = ref.watch(analyticsProvider(_days));

    return Scaffold(
      appBar: AppBar(title: Text(s.analytics)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(analyticsProvider(_days).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            AppSpace.x7l,
          ),
          children: [
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final d in const [7, 30, 90])
                  ButtonSegment(value: d, label: Text(s.lastDays(d))),
              ],
              selected: {_days},
              onSelectionChanged: (v) => setState(() => _days = v.first),
            ),
            const SizedBox(height: AppSpace.x3l),
            ...data.when(
              skipLoadingOnRefresh: true,
              loading: () => [
                const Padding(
                  padding: EdgeInsets.all(60),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                ErrorRetry(
                  error: e,
                  onRetry: () => ref.invalidate(analyticsProvider(_days)),
                ),
              ],
              data: (a) => [
                KpiGrid(
                  tiles: [
                    KpiTile(
                      label: s.revenue,
                      value: shortMoney(a.revenue, lang),
                    ),
                    KpiTile(label: s.completedTickets, value: '${a.orders}'),
                    KpiTile(label: s.avgTicket, value: money(a.avgOrder, lang)),
                    KpiTile(label: s.unitsSold, value: '${a.unitsSold}'),
                  ],
                ),
                const SizedBox(height: AppSpace.x3l),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.dailyRevenue, style: display(AppFont.titleLg)),
                      const SizedBox(height: AppSpace.xl),
                      SizedBox(
                        height: 150,
                        child: _RevenueBars(buckets: a.buckets),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      if (a.buckets.isNotEmpty)
                        Row(
                          children: [
                            Text(
                              _shortDate(a.buckets.first.$1),
                              style: sans(
                                fontSize: AppFont.small,
                                color: context.colors.muted,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _shortDate(a.buckets.last.$1),
                              style: sans(
                                fontSize: AppFont.small,
                                color: context.colors.muted,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x3l),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.topSellers, style: display(AppFont.titleLg)),
                      const SizedBox(height: AppSpace.md),
                      if (a.topItems.isEmpty)
                        EmptyState(icon: AppIcons.chartBar, text: s.noSales),
                      for (final (i, t) in a.topItems.indexed)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpace.sm,
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '${i + 1}',
                                  style: display(
                                    AppFont.bodyLg,
                                    color: context.colors.muted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.name,
                                      style: sans(
                                        fontSize: AppFont.bodyLg,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      s.sold(t.units),
                                      style: sans(
                                        fontSize: AppFont.body,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                money(t.revenue, lang),
                                style: sans(fontSize: AppFont.bodyMd),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x3l),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.byChannel, style: display(AppFont.titleLg)),
                      const SizedBox(height: AppSpace.xl),
                      for (final c in Channel.values)
                        _ChannelBar(
                          label: s.channel(c),
                          sub: s.tickets(a.perChannel[c]!.orders),
                          amount: money(a.perChannel[c]!.revenue, lang),
                          share: a.revenue == 0
                              ? 0
                              : a.perChannel[c]!.revenue / a.revenue,
                        ),
                    ],
                  ),
                ),
                if (a.shop case final shop? when shop.units > 0) ...[
                  const SizedBox(height: AppSpace.x3l),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.shopSales, style: display(AppFont.titleLg)),
                        const SizedBox(height: AppSpace.xxs),
                        Text(
                          s.shopSalesHint,
                          style: sans(
                            fontSize: AppFont.body,
                            color: context.colors.muted,
                          ),
                        ),
                        const SizedBox(height: AppSpace.lg),
                        Row(
                          children: [
                            Expanded(
                              child: KpiTile(
                                label: s.revenue,
                                value: shortMoney(shop.revenue, lang),
                              ),
                            ),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: KpiTile(
                                label: s.unitsSold,
                                value: '${shop.units}',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        for (final t in shop.topProducts)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpace.sm,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        t.name,
                                        style: sans(
                                          fontSize: AppFont.bodyLg,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        s.sold(t.units),
                                        style: sans(
                                          fontSize: AppFont.body,
                                          color: context.colors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  money(t.revenue, lang),
                                  style: sans(fontSize: AppFont.bodyMd),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// `2026-11-14` → `14.11`.
  static String _shortDate(String iso) {
    final p = iso.split('-');
    return p.length == 3 ? '${p[2]}.${p[1]}' : iso;
  }
}

class _RevenueBars extends StatelessWidget {
  const _RevenueBars({required this.buckets});

  final List<(String, num)> buckets;

  @override
  Widget build(BuildContext context) {
    final peak = buckets.fold<num>(0, (a, b) => math.max(a, b.$2));
    final gap = buckets.length > 40 ? 1.0 : 3.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final b in buckets)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gap / 2),
              child: FractionallySizedBox(
                heightFactor: peak == 0 ? 0.02 : math.max(0.02, b.$2 / peak),
                alignment: Alignment.bottomCenter,
                child: Container(
                  decoration: BoxDecoration(
                    color: b.$2 == 0
                        ? context.colors.line
                        : context.colors.green,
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

class _ChannelBar extends StatelessWidget {
  const _ChannelBar({
    required this.label,
    required this.sub,
    required this.amount,
    required this.share,
  });

  final String label;
  final String sub;
  final String amount;
  final double share;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.x2l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: sans(
                fontSize: AppFont.bodyLg,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(
              sub,
              style: sans(fontSize: AppFont.body, color: context.colors.muted),
            ),
            const Spacer(),
            Text(amount, style: sans(fontSize: AppFont.bodyMd)),
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: share.clamp(0, 1).toDouble(),
            minHeight: 8,
            backgroundColor: context.colors.line,
            color: context.colors.green,
          ),
        ),
      ],
    ),
  );
}
