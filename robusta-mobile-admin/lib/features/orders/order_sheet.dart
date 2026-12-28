import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/grind_note.dart';
import '../../widgets/pickup_tag.dart';

/// A ticket's detail and its next step. Reads the live board, so the sheet
/// follows the ticket if another screen moves it; [fallback] covers a ticket
/// the board does not hold (an old one opened from a customer's history).
Future<void> showOrderSheet(
  BuildContext context,
  String id, {
  Order? fallback,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _OrderSheet(id: id, fallback: fallback),
);

class _OrderSheet extends ConsumerStatefulWidget {
  const _OrderSheet({required this.id, this.fallback});

  final String id;
  final Order? fallback;

  @override
  ConsumerState<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends ConsumerState<_OrderSheet> {
  bool _busy = false;

  Future<void> _move(Order o, OrderStatus to) async {
    final s = S.of(context);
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
      if (mounted) showSnack(context, s.statusChanged(o.id, to));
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
    final o =
        ref.watch(
          boardProvider.select(
            (b) => b.orders.where((x) => x.id == widget.id).firstOrNull,
          ),
        ) ??
        widget.fallback;
    if (o == null) return const SizedBox(height: 200);

    final next = switch (o.status) {
      OrderStatus.pending => (s.accept, OrderStatus.newOrder),
      OrderStatus.newOrder => (s.markReady, OrderStatus.ready),
      OrderStatus.ready => (s.complete, OrderStatus.completed),
      _ => null,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.x5l,
          0,
          AppSpace.x5l,
          AppSpace.x5l,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.ticket.toUpperCase(), style: overline(context)),
            Text('#${o.id}', style: display(AppFont.h1)),
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                Tag.status(o.status, s),
                Tag(s.channel(o.channel), tone: TagTone.outline),
                if (o.status == OrderStatus.cancelled && o.cancelReason != null)
                  Tag(s.cancelReason(o.cancelReason), tone: TagTone.muted),
              ],
            ),
            const SizedBox(height: AppSpace.x4l),
            Text(s.customer.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(
              o.customerName,
              style: sans(
                fontSize: AppFont.titleMd,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              o.customerPhone.isEmpty
                  ? s.noPhone
                  : formatPhone(o.customerPhone),
              style: sans(
                fontSize: AppFont.bodyMd,
                color: context.colors.muted,
              ),
            ),
            if (o.pickupAt != null) ...[
              const SizedBox(height: AppSpace.x4l),
              Text(s.pickupLabel.toUpperCase(), style: overline(context)),
              const SizedBox(height: AppSpace.xxs),
              PickupTag(order: o),
            ],
            const SizedBox(height: AppSpace.x4l),
            Text(s.items.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.sm),
            for (final l in o.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.qty > 1
                                ? '${l.displayName} × ${l.qty}'
                                : l.displayName,
                            style: sans(fontSize: AppFont.bodyLg),
                          ),
                          if (l.isProduct) GrindNote(line: l),
                        ],
                      ),
                    ),
                    Text(
                      money(l.price * l.qty, lang),
                      style: sans(
                        fontSize: AppFont.bodyMd,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: [
                Text(s.total, style: display(AppFont.title)),
                const Spacer(),
                Text(money(o.total, lang), style: display(AppFont.title)),
              ],
            ),
            if (o.note.isNotEmpty) ...[
              const SizedBox(height: AppSpace.x3l),
              Panel(
                child: Text(o.note, style: sans(fontSize: AppFont.bodyMd)),
              ),
            ],
            const SizedBox(height: AppSpace.x3l),
            Text(
              [
                s.placedAt(s.when(o.placedAt)),
                if (o.readyAt != null) s.readyAt(s.when(o.readyAt)),
                if (o.completedAt != null) s.completedAt(s.when(o.completedAt)),
              ].join('\n'),
              style: sans(
                fontSize: AppFont.body,
                color: context.colors.muted,
                height: 1.5,
              ),
            ),
            if (o.status.isOpen) ...[
              const SizedBox(height: AppSpace.x5l),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _move(o, OrderStatus.cancelled),
                      child: Text(s.cancelTicket),
                    ),
                  ),
                  if (next != null) ...[
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : () => _move(o, next.$2),
                        child: Text(next.$1),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
