import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/api/api_exception.dart';
import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/grind_note.dart';
import '../../widgets/pickup_tag.dart';

/// Under this many seconds left, a card turns red.
const _urgentSec = 30;

/// How often the alarm repeats while orders wait.
const _alarmEvery = Duration(seconds: 4);

String _clock(int sec) =>
    '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

/// Mobile-app orders waiting for this branch to accept them, over whatever
/// tab is open: the web panel's PendingOrdersAlert. Closest to timing out
/// first. It rings and buzzes until the last one is accepted, declined or
/// times out (the server cancels it after 2 minutes).
class PendingOverlay extends ConsumerStatefulWidget {
  const PendingOverlay({super.key});

  @override
  ConsumerState<PendingOverlay> createState() => _PendingOverlayState();
}

class _PendingOverlayState extends ConsumerState<PendingOverlay> {
  Timer? _tick;
  Timer? _alarm;
  DateTime _now = DateTime.now();
  final _busy = <String>{};
  final _errors = <String, String>{};
  bool _acceptingAll = false;

  /// Ids on screen at the last tick, to report the ones that ran out.
  Set<String> _shown = {};

  @override
  void dispose() {
    _tick?.cancel();
    _alarm?.cancel();
    super.dispose();
  }

  /// The clock ticks while any ticket is pending (so an overdue one drops off
  /// even before the server's sweep cancels it); the alarm only while a card
  /// is on screen.
  void _sync({required bool ticking, required bool ringing}) {
    if (ticking && _tick == null) {
      _now = DateTime.now();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    } else if (!ticking && _tick != null) {
      _tick?.cancel();
      _tick = null;
    }
    if (ringing && _alarm == null) {
      _ring();
      _alarm = Timer.periodic(_alarmEvery, (_) => _ring());
    } else if (!ringing && _alarm != null) {
      _alarm?.cancel();
      _alarm = null;
    }
  }

  void _ring() {
    if (!ref.read(alertsOnProvider)) return;
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.heavyImpact();
  }

  /// 'ok', 'expired' (reported by the expiry message) or 'failed'.
  Future<String> _run(String id, OrderStatus to) async {
    setState(() {
      _busy.add(id);
      _errors.remove(id);
    });
    try {
      await ref.read(boardProvider.notifier).setStatus(id, to);
      return 'ok';
    } on ApiException catch (e) {
      if (e.code == ApiCode.orderExpired) return 'expired';
      if (mounted) {
        setState(
          () => _errors[id] = e.code == ApiCode.outOfStock
              ? '${e.message} ${S.of(context).outOfStockHint}'
              : e.message,
        );
      }
      return 'failed';
    } catch (_) {
      if (mounted) setState(() => _errors[id] = S.of(context).somethingWrong);
      return 'failed';
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _accept(String id) async {
    if (await _run(id, OrderStatus.newOrder) == 'ok' && mounted) {
      showSnack(context, S.of(context).accepted(id));
    }
  }

  Future<void> _decline(String id) async {
    final s = S.of(context);
    if (!await confirm(
      context,
      title: s.declineConfirm,
      yes: s.decline,
      danger: true,
    )) {
      return;
    }
    if (await _run(id, OrderStatus.cancelled) == 'ok' && mounted) {
      showSnack(context, s.declined(id));
    }
  }

  Future<void> _acceptAll(List<Order> orders) async {
    final s = S.of(context);
    if (!await confirm(
      context,
      title: s.acceptAsk(orders.length),
      yes: s.acceptAll,
    )) {
      return;
    }
    setState(() => _acceptingAll = true);
    var ok = 0, expired = 0, failed = 0;
    // One by one, so a failure stays on its own card and the rest go through.
    for (final o in orders) {
      if (_busy.contains(o.id)) continue;
      switch (await _run(o.id, OrderStatus.newOrder)) {
        case 'ok':
          ok++;
        case 'expired':
          expired++;
        default:
          failed++;
      }
    }
    if (!mounted) return;
    setState(() => _acceptingAll = false);
    showSnack(context, s.tally(ok, expired, failed));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final orders = ref.watch(boardProvider.select((b) => b.orders));
    final pending =
        orders
            .where(
              (o) => o.status == OrderStatus.pending && o.secondsLeft(_now) > 0,
            )
            .toList()
          ..sort(
            (a, b) =>
                (a.acceptBy ?? a.placedAt).compareTo(b.acceptBy ?? b.placedAt),
          );
    final anyPending = orders.any((o) => o.status == OrderStatus.pending);

    // Timers and the "expired" message are side effects: after the frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sync(ticking: anyPending, ringing: pending.isNotEmpty);
      final visible = pending.map((o) => o.id).toSet();
      for (final id in _shown.difference(visible)) {
        final o = orders.where((x) => x.id == id).firstOrNull;
        if (o != null &&
            ((o.status == OrderStatus.pending && o.secondsLeft(_now) == 0) ||
                o.cancelReason == 'timeout')) {
          showSnack(context, s.expired(id), error: true);
        }
      }
      _shown = visible;
    });

    if (pending.isEmpty) return const SizedBox.shrink();

    return Positioned.fill(
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: Material(
              color: context.colors.page,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  Container(
                    color: context.colors.amberWash,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.x3l,
                      AppSpace.x3l,
                      AppSpace.x3l,
                      AppSpace.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              AppIcons.bellRingingFill,
                              color: context.colors.amber,
                            ),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: Text(
                                s.waiting(pending.length),
                                style: display(AppFont.h3),
                              ),
                            ),
                            if (pending.length > 1)
                              FilledButton(
                                onPressed: _acceptingAll
                                    ? null
                                    : () => _acceptAll(pending),
                                child: Text(s.acceptAll),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          s.pendingHint,
                          style: sans(
                            fontSize: AppFont.body,
                            color: context.colors.forest,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(AppSpace.xl),
                      itemCount: pending.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpace.md),
                      itemBuilder: (_, i) {
                        final o = pending[i];
                        return _PendingCard(
                          order: o,
                          left: o.secondsLeft(_now),
                          busy: _busy.contains(o.id),
                          error: _errors[o.id],
                          onAccept: () => _accept(o.id),
                          onDecline: () => _decline(o.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.order,
    required this.left,
    required this.busy,
    required this.error,
    required this.onAccept,
    required this.onDecline,
  });

  final Order order;
  final int left;
  final bool busy;
  final String? error;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final urgent = left <= _urgentSec;
    final o = order;

    return Container(
      padding: const EdgeInsets.all(AppSpace.x3l),
      decoration: BoxDecoration(
        color: urgent ? context.colors.dangerWash : context.colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: urgent ? context.colors.danger : context.colors.line,
          width: urgent ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#${o.id}', style: display(AppFont.titleLg)),
              const Spacer(),
              Tag(
                s.left(_clock(left)),
                tone: urgent ? TagTone.urgent : TagTone.amber,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            o.customerName,
            style: sans(fontSize: AppFont.title, fontWeight: FontWeight.w600),
          ),
          if (o.customerPhone.isNotEmpty)
            Text(
              formatPhone(o.customerPhone),
              style: sans(fontSize: AppFont.body, color: context.colors.muted),
            ),
          // Before accepting: is it wanted now, or for later?
          if (o.pickupAt != null) ...[
            const SizedBox(height: AppSpace.xs),
            PickupTag(order: o),
          ],
          const SizedBox(height: AppSpace.sm),
          for (final l in o.lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${l.qty} × ${l.displayName}',
                    style: sans(fontSize: AppFont.bodyMd),
                  ),
                  if (l.isProduct) GrindNote(line: l),
                ],
              ),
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
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Text(
                s.total,
                style: sans(
                  fontSize: AppFont.body,
                  color: context.colors.muted,
                ),
              ),
              const Spacer(),
              Text(money(o.total, lang), style: display(AppFont.title)),
            ],
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              error!,
              style: sans(fontSize: AppFont.body, color: context.colors.danger),
            ),
          ],
          const SizedBox(height: AppSpace.xl),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : onDecline,
                  child: Text(s.decline),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: AppSize.button,
                  child: FilledButton(
                    onPressed: busy ? null : onAccept,
                    child: busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.colors.onGreen,
                            ),
                          )
                        : Text(s.accept),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
