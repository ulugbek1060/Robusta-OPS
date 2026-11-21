import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../state/branch_data.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/pickup_tag.dart';
import '../counter/counter_order_screen.dart';
import '../orders/order_sheet.dart';

/// The barista's board: today's figures, then the New and Ready lanes.
class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key});

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  /// 0: New, 1: Ready.
  int _lane = 0;

  /// Redraws the board so "min ago" and "min left" follow the clock.
  late final Timer _clock = Timer.periodic(
    const Duration(seconds: 30),
    (_) => mounted ? setState(() {}) : null,
  );

  @override
  void initState() {
    super.initState();
    _clock;
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final board = ref.watch(boardProvider);
    final store = ref.watch(storeProvider).value;
    final alertsOn = ref.watch(alertsOnProvider);

    final newT = board.withStatus(OrderStatus.newOrder);
    final readyT = board.withStatus(OrderStatus.ready);
    final avgWait = newT.isEmpty
        ? 0
        : (newT.fold<int>(0, (a, o) => a + minutesSince(o.placedAt)) /
                  newT.length)
              .round();
    final oldestReady = readyT.isEmpty
        ? 0
        : readyT
              .map((o) => minutesSince(o.readyAt ?? o.placedAt))
              .reduce((a, b) => a > b ? a : b);
    final today = board.orders.where((o) => isToday(o.placedAt)).length;
    final sales = board.orders
        .where(
          (o) =>
              o.status == OrderStatus.completed &&
              o.completedAt != null &&
              isToday(o.completedAt!),
        )
        .fold<num>(0, (a, o) => a + o.total);

    final lane = _lane == 0 ? newT : readyT;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpace.page,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.liveTitle),
            if (store != null)
              Text(
                '${store.name} · ${store.isOpen ? s.isOpen : s.isClosed}',
                style: sans(
                  fontSize: AppFont.body,
                  color: context.colors.muted,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: alertsOn ? s.soundOn : s.soundOff,
            onPressed: () => ref.read(alertsOnProvider.notifier).toggle(),
            icon: Icon(
              alertsOn ? AppIcons.bellRinging : AppIcons.bellSlash,
              color: alertsOn ? context.colors.green : context.colors.danger,
            ),
          ),
          const SizedBox(width: AppSpace.xs),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CounterOrderScreen()),
        ),
        icon: const Icon(AppIcons.plusBold),
        label: Text(s.counterOrder),
      ),
      body: board.loading
          ? const Center(child: CircularProgressIndicator())
          : board.error != null
          ? ErrorRetry(
              error: board.error!,
              onRetry: () => ref.read(boardProvider.notifier).refresh(),
            )
          : RefreshIndicator(
              onRefresh: () async {
                try {
                  await ref.read(boardProvider.notifier).refresh();
                } catch (e) {
                  if (context.mounted) {
                    showSnack(context, errorText(e, s), error: true);
                  }
                }
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.sm,
                  AppSpace.page,
                  96,
                ),
                children: [
                  if (store != null && !store.active)
                    const _InactiveBranchBar(),
                  if (!board.live) const _ReconnectingBar(),
                  KpiGrid(
                    tiles: [
                      KpiTile(
                        label: s.newTickets,
                        value: '${newT.length}',
                        sub: s.avgWait(avgWait),
                      ),
                      KpiTile(
                        label: s.readyOnPass,
                        value: '${readyT.length}',
                        sub: s.oldest(oldestReady),
                      ),
                      KpiTile(label: s.ordersToday, value: '$today'),
                      KpiTile(
                        label: s.salesToday,
                        value: shortMoney(sales, lang),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x3l),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 0,
                        label: Text(
                          '${s.status(OrderStatus.newOrder)} · ${newT.length}',
                        ),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: Text(
                          '${s.status(OrderStatus.ready)} · ${readyT.length}',
                        ),
                      ),
                    ],
                    selected: {_lane},
                    onSelectionChanged: (v) => setState(() => _lane = v.first),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  if (lane.isEmpty)
                    EmptyState(
                      icon: AppIcons.checkCircle,
                      text: _lane == 0 ? s.emptyNew : s.emptyReady,
                    ),
                  for (final o in lane) ...[
                    TicketCard(order: o),
                    const SizedBox(height: AppSpace.md),
                  ],
                ],
              ),
            ),
    );
  }
}

class _ReconnectingBar extends StatelessWidget {
  const _ReconnectingBar();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpace.md),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.x2l,
      vertical: AppSpace.md,
    ),
    decoration: BoxDecoration(
      color: context.colors.amberWash,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: context.colors.amber,
          ),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Text(
            S.of(context).reconnecting,
            style: sans(fontSize: AppFont.body, color: context.colors.amber),
          ),
        ),
      ],
    ),
  );
}

/// The owner made this branch inactive: hidden from the customer app, so no
/// app orders arrive (counter orders still work). Same notice as the web panel.
class _InactiveBranchBar extends StatelessWidget {
  const _InactiveBranchBar();

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpace.md),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.x2l,
      vertical: AppSpace.md,
    ),
    decoration: BoxDecoration(
      color: context.colors.amberWash,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(AppIcons.warningCircle, size: 18, color: context.colors.amber),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Text(
            S.of(context).branchInactive,
            style: sans(fontSize: AppFont.body, color: context.colors.amber),
          ),
        ),
      ],
    ),
  );
}

/// One ticket on the board: who, what, how long, and the next step.
class TicketCard extends ConsumerStatefulWidget {
  const TicketCard({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends ConsumerState<TicketCard> {
  bool _busy = false;

  Future<void> _move(OrderStatus to) async {
    final s = S.of(context);
    final o = widget.order;
    if (to == OrderStatus.cancelled &&
        !await confirm(
          context,
          title: s.cancelTicketAsk(o.id),
          yes: s.cancelTicket,
          no: s.keep,
          danger: true,
        )) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(boardProvider.notifier).setStatus(o.id, to);
      if (!mounted) return;
      showSnack(context, switch (to) {
        OrderStatus.ready => s.markedReady(o.id),
        OrderStatus.completed => s.handedOver(o.id),
        OrderStatus.cancelled => s.cancelled(o.id),
        _ => s.statusChanged(o.id, to),
      });
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final o = widget.order;
    final ready = o.status == OrderStatus.ready;
    final minutes = minutesSince(
      ready ? (o.readyAt ?? o.placedAt) : o.placedAt,
    );

    return Panel(
      onTap: () => showOrderSheet(context, o.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#${o.id}', style: display(AppFont.titleLg)),
              const SizedBox(width: AppSpace.md),
              Tag(s.channel(o.channel), tone: TagTone.outline),
              const Spacer(),
              Text(
                s.minAgo(minutes),
                style: sans(
                  fontSize: AppFont.body,
                  color: minutes >= 10
                      ? context.colors.terracotta
                      : context.colors.muted,
                  fontWeight: minutes >= 10 ? FontWeight.w600 : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            o.customerName,
            style: sans(fontSize: AppFont.title, fontWeight: FontWeight.w600),
          ),
          if (o.pickupAt != null && !ready) ...[
            const SizedBox(height: AppSpace.xxs),
            PickupTag(order: o),
          ],
          const SizedBox(height: AppSpace.hair),
          Text(
            o.itemsSummary,
            style: sans(fontSize: AppFont.bodyMd, color: context.colors.muted),
          ),
          if (o.note.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(
              '“${o.note}”',
              style: sans(
                fontSize: AppFont.bodyMd,
                color: context.colors.forest,
              ).copyWith(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: AppSpace.xl),
          Row(
            children: [
              Text(money(o.total, lang), style: display(AppFont.title)),
              const Spacer(),
              IconButton(
                tooltip: s.cancelTicket,
                onPressed: _busy ? null : () => _move(OrderStatus.cancelled),
                icon: const Icon(AppIcons.x, size: AppIcon.md),
              ),
              const SizedBox(width: AppSpace.xs),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _move(
                        ready ? OrderStatus.completed : OrderStatus.ready,
                      ),
                child: Text(ready ? s.complete : s.markReady),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
