import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/order.dart';
import '../../state/orders_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'orders_screen.dart' show StatusChip, formatWhen;

/// One ticket, followed live: the status refreshes every ~12 s until it is completed or cancelled.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.justPlaced = false,
  });

  final String orderId;
  final bool justPlaced;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderTrackingProvider(orderId));

    // Keep the list and the home banner in step with what this screen learns.
    ref.listen(orderTrackingProvider(orderId), (prev, next) {
      final was = prev?.value?.status;
      if (next.value != null && was != null && was != next.value!.status) {
        ref.invalidate(ordersProvider);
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
          data: (o) => ListView(
            padding: const EdgeInsets.fromLTRB(8, 8, 20, 32),
            children: [
              _Bar(onBack: () => Navigator.of(context).pop()),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (justPlaced)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'ORDER PLACED',
                          style: TextStyle(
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
          ),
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
    (OrderStatus.newOrder, 'Received'),
    (OrderStatus.ready, 'Ready'),
    (OrderStatus.completed, 'Picked up'),
  ];

  @override
  Widget build(BuildContext context) {
    final cancelled = order.status == OrderStatus.cancelled;
    final current = _steps.indexWhere((s) => s.$1 == order.status);

    final (headline, detail) = switch (order.status) {
      OrderStatus.newOrder => (
        'We are making your drinks',
        'The counter at ${order.branchName} has your order.',
      ),
      OrderStatus.ready => (
        'Ready for pickup',
        'Come to the counter at ${order.branchName}.',
      ),
      OrderStatus.completed => (
        'Enjoy!',
        'Picked up at ${formatWhen(order.completedAt)}.',
      ),
      OrderStatus.cancelled => (
        'This order was cancelled',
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
              if (cancelled) StatusChip(order.status),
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
