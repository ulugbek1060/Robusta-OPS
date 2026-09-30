import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../data/models/order.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/push_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../auth/sign_up_nudge.dart';
import 'order_acceptance.dart';
import 'orders_screen.dart' show OrdersScreen, StatusChip, formatWhen;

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
        title: const Text('Get notified about your order?'),
        content: const Text(
          'We will let you know when the café confirms it, when it is ready '
          'for pickup, and if anything changes. This screen keeps up either way.',
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.green),
            child: const Text(
              'Notify me',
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
                'ACCEPTED',
              _ when widget.justPlaced => 'ORDER PLACED',
              _ => null,
            };
            return ListView(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 32),
              children: [
                _Bar(onBack: () => Navigator.of(context).pop()),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kicker != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            kicker,
                            style: const TextStyle(
                              color: AppColors.green,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      Text('Order #${o.id}', style: display(32)),
                      const SizedBox(height: 4),
                      Text(
                        '${o.branchName} · ${formatWhen(o.placedAt)}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (o.status == OrderStatus.pending)
                        WaitingForCafeCard(order: o)
                      else if (o.notAccepted)
                        NotAcceptedCard(order: o)
                      else
                        _StatusCard(order: o),
                      const SizedBox(height: 24),
                      Text('YOUR DRINKS', style: overline()),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          children: [
                            for (final l in o.lines)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  children: [
                                    Text(
                                      '${l.qty}×',
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        l.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      money(l.lineTotal),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const Divider(height: 24, color: AppColors.line),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                                Text(money(o.total), style: display(24)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (widget.justPlaced &&
                          ref.watch(sessionProvider).isGuest) ...[
                        const SizedBox(height: 24),
                        const SignUpNudge(
                          title: 'Sign up to earn points',
                          body:
                              'Guest orders do not earn points. Sign up with your number and this order stays in your history on every device.',
                        ),
                      ],
                      if (o.note != null && o.note!.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('YOUR NOTE', style: overline()),
                        const SizedBox(height: 8),
                        Text(
                          o.note!,
                          style: const TextStyle(fontSize: 15, height: 1.4),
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
      icon: const Icon(Icons.arrow_back_rounded, color: AppColors.forest),
    ),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.order});

  final Order order;

  static const _steps = [
    (OrderStatus.newOrder, 'Confirmed'),
    (OrderStatus.ready, 'Ready'),
    (OrderStatus.completed, 'Picked up'),
  ];

  @override
  Widget build(BuildContext context) {
    final cancelled = order.status == OrderStatus.cancelled;
    final current = _steps.indexWhere((s) => s.$1 == order.status);

    final (headline, detail) = switch (order.status) {
      // Shown by [WaitingForCafeCard] instead; here only for completeness.
      OrderStatus.pending => (
        'Waiting for the café',
        '${order.branchName} has not accepted it yet.',
      ),
      OrderStatus.newOrder => (
        'Confirmed — being prepared',
        'The counter at ${order.branchName} has your order.',
      ),
      OrderStatus.ready => (
        'Ready for pickup',
        'Come to the counter at ${order.branchName}.',
      ),
      OrderStatus.completed => (
        'Picked up — enjoy your order',
        'Picked up at ${formatWhen(order.completedAt)}.',
      ),
      OrderStatus.cancelled => (
        'Order cancelled',
        'Ask the store if you have questions.',
      ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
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
                    24,
                    color: cancelled ? AppColors.forest : AppColors.cream,
                  ),
                ),
              ),
              if (cancelled) StatusChip(order),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: TextStyle(
              color: cancelled
                  ? AppColors.muted
                  : AppColors.cream.withValues(alpha: 0.8),
              fontSize: 15,
            ),
          ),
          if (!cancelled) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                for (var i = 0; i < _steps.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i == _steps.length - 1 ? 0 : 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.cream.withValues(
                                alpha: i <= current ? 1 : 0.28,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _steps[i].$2,
                            style: TextStyle(
                              color: AppColors.cream.withValues(
                                alpha: i <= current ? 1 : 0.55,
                              ),
                              fontSize: 12,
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
