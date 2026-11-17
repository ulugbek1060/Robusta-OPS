import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/api/api_exception.dart';
import '../../data/models/order.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/push_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../auth/sign_up_nudge.dart';
import '../cart/pickup_picker.dart' show clockText;
import 'order_acceptance.dart';
import '../../core/app_icons.dart';
import 'orders_screen.dart' show OrdersScreen, StatusChip;

/// One ticket, followed live: the status refreshes every ~12 s until it is completed or
/// cancelled, and every 5 s while the café has yet to accept it. Waiting, accepted and
/// not accepted are all this one screen, so it moves along by itself from whatever
/// the server says (docs/mobile-order-acceptance.md).
///
/// Polling stays the source of truth even with pushes on — a push can be late or
/// lost, so it only nudges this screen to reload (see docs/mobile-order-status-push.md).
class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.justPlaced = false,
  });

  final String orderId;
  final bool justPlaced;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  /// Read in [dispose], where reaching for a provider is too late.
  late final VisibleOrder _visible = ref.read(visibleOrderProvider.notifier);
  bool _leaving = false;

  /// This screen saw the order waiting for the café, so its acceptance is news.
  bool _sawPending = false;

  String get orderId => widget.orderId;

  @override
  void initState() {
    super.initState();
    // While this screen is up, a push about this order refreshes it quietly
    // instead of notifying over the top of it. Both ends are deferred: a provider
    // may not be written to during a widget life-cycle. `hide` takes the id, so a
    // late one cannot clear another order's screen.
    Future.microtask(() {
      if (mounted) _visible.show(orderId);
    });
    if (widget.justPlaced) Future.microtask(_askAboutNotifications);
  }

  @override
  void dispose() {
    Future.microtask(() => _visible.hide(orderId));
    super.dispose();
  }

  /// The first order is the moment a notification explains itself, and the OS only
  /// shows its dialog once per install — so ask here, and only after a yes.
  Future<void> _askAboutNotifications() async {
    final push = ref.read(pushProvider.notifier);
    if (!push.canAskForPermission || !mounted) return;
    final wants = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.s.notifyTitle),
        content: Text(
          context.s.notifyBody,
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.s.notNow),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.green),
            child: Text(
              context.s.notifyMe,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (wants == true) {
      await push.askForPermission();
    } else {
      // Don't ask again; the Profile switch is the way back.
      push.declinePermission();
    }
  }

  /// A `404` means the ticket is not this token's — a push tapped after signing out,
  /// for instance. There is nothing to follow, so fall back to the orders list.
  void _showOrdersInstead() {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const OrdersScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderTrackingProvider(orderId));

    // Keep the list and the home banner in step with what this screen learns.
    ref.listen(orderTrackingProvider(orderId), (prev, next) {
      final was = prev?.value?.status;
      if (next.value != null && was != null && was != next.value!.status) {
        ref.invalidate(ordersProvider);
      }
      // The server put the items back in the cart; keep the nav badge honest.
      if (next.value?.notAccepted == true && prev?.value?.notAccepted != true) {
        ref.invalidate(cartProvider);
      }
      final error = next.error;
      if (error is ApiException && error.statusCode == 404) {
        _showOrdersInstead();
      }
    });

    return Scaffold(
      body: SafeArea(
        child: order.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Column(
            children: [
              _Bar(onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: ErrorRetry(
                  error: e,
                  onRetry: () => ref.invalidate(orderTrackingProvider(orderId)),
                ),
              ),
            ],
          ),
          data: (o) {
            if (o.status == OrderStatus.pending) _sawPending = true;
            final kicker = switch (o) {
              _ when o.notAccepted => null,
              _ when _sawPending && o.status == OrderStatus.newOrder =>
                context.s.kickerAccepted,
              _ when widget.justPlaced => context.s.kickerPlaced,
              _ => null,
            };
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.sm,
                AppSpace.sm,
                AppSpace.page,
                AppSpace.x7l,
              ),
              children: [
                _Bar(onBack: () => Navigator.of(context).pop()),
                Padding(
                  padding: const EdgeInsets.only(left: AppSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kicker != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.xs),
                          child: Text(
                            kicker,
                            style: TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              fontSize: AppFont.small,
                            ),
                          ),
                        ),
                      Text(
                        context.s.orderNumber(o.id),
                        style: display(AppFont.display),
                      ),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        '${o.branchName} · ${context.s.when(o.placedAt)}',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: AppFont.bodyLg,
                        ),
                      ),
                      // When it will be ready, as chosen at checkout.
                      if (o.pickupAt != null &&
                          o.status != OrderStatus.completed &&
                          o.status != OrderStatus.cancelled) ...[
                        const SizedBox(height: AppSpace.lg),
                        _PickupPill(order: o),
                      ],
                      const SizedBox(height: AppSpace.x5l),
                      if (o.status == OrderStatus.pending)
                        WaitingForCafeCard(order: o)
                      else if (o.notAccepted)
                        NotAcceptedCard(order: o)
                      else
                        _StatusCard(order: o),
                      const SizedBox(height: AppSpace.x5l),
                      Text(context.s.yourDrinks, style: overline()),
                      const SizedBox(height: AppSpace.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpace.x3l),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          children: [
                            for (final l in o.lines)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpace.lg,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      '${l.qty}×',
                                      style: TextStyle(
                                        color: AppColors.muted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpace.lg),
                                    Expanded(
                                      child: Text(
                                        // A shelf product's grind, in the app's words.
                                        l.grindId != null &&
                                                l.grindId != 'whole'
                                            ? '${l.displayName} · ${context.s.grindName(l.grindId!)}'
                                            : l.displayName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: AppFont.bodyLg,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      money(l.lineTotal, context.lang),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Divider(height: 24, color: AppColors.line),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  context.s.total,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: AppFont.titleMd,
                                  ),
                                ),
                                const SizedBox(width: AppSpace.lg),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      money(o.total, context.lang),
                                      style: display(AppFont.h2),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (widget.justPlaced &&
                          ref.watch(sessionProvider).isGuest) ...[
                        const SizedBox(height: AppSpace.x5l),
                        SignUpNudge(
                          title: context.s.signUpForPoints,
                          body: context.s.guestNoPoints,
                        ),
                      ],
                      if (o.note != null && o.note!.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.page),
                        Text(context.s.yourNote, style: overline()),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          o.note!,
                          style: const TextStyle(
                            fontSize: AppFont.bodyLg,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: IconButton(
      onPressed: onBack,
      icon: Icon(AppIcons.backArrow, color: AppColors.forest),
    ),
  );
}

/// "Pick up at 11:20" / "Ready at about 10:44" (docs/pickup-time.md).
class _PickupPill extends StatelessWidget {
  const _PickupPill({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final t = clockText(order.pickupAt!);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x2l,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            order.pickupScheduled ? AppIcons.pickupTime : AppIcons.quick,
            size: 16,
            color: AppColors.bean,
          ),
          const SizedBox(width: AppSpace.sm),
          Text(
            order.pickupScheduled
                ? context.s.pickupScheduledAt(t)
                : context.s.pickupReadyAt(t),
            style: sans(
              fontSize: AppFont.bodyLg,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.order});

  final Order order;

  static const _steps = [
    OrderStatus.newOrder,
    OrderStatus.ready,
    OrderStatus.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final cancelled = order.status == OrderStatus.cancelled;
    final current = _steps.indexOf(order.status);
    final s = context.s;
    final stepLabels = [s.stepConfirmed, s.stepReady, s.stepPickedUp];

    // [WaitingForCafeCard] covers `pending`; it is here only for completeness.
    final (headline, detail) = s.statusCard(
      order.status.wire,
      order.branchName,
      s.when(order.completedAt),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.x4l),
      decoration: BoxDecoration(
        color: cancelled
            ? AppColors.terracotta.withValues(alpha: 0.14)
            : AppColors.green,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  headline,
                  style: display(
                    AppFont.h2,
                    color: cancelled ? AppColors.forest : AppColors.onGreen,
                  ),
                ),
              ),
              if (cancelled) StatusChip(order),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            detail,
            style: TextStyle(
              color: cancelled
                  ? AppColors.muted
                  : AppColors.onGreen.withValues(alpha: 0.8),
              fontSize: AppFont.bodyLg,
            ),
          ),
          if (!cancelled) ...[
            const SizedBox(height: AppSpace.x4l),
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i == _steps.length - 1 ? 0 : AppSpace.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedContainer(
                            duration: Motion.slow,
                            curve: Motion.curve,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.onGreen.withValues(
                                alpha: i <= current ? 1 : 0.28,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(
                            stepLabels[i],
                            style: TextStyle(
                              color: AppColors.onGreen.withValues(
                                alpha: i <= current ? 1 : 0.55,
                              ),
                              fontSize: AppFont.small,
                              fontWeight: i == current
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
