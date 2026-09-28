import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/order.dart';
import '../../state/orders_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'order_acceptance.dart';
import 'order_detail_screen.dart';

/// Step 6's history screen: `GET /orders`, newest first.
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.forest,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Order history',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(26),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: orders.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => ErrorRetry(
                  error: e,
                  onRetry: () => ref.invalidate(ordersProvider),
                ),
                data: (page) => page.docs.isEmpty
                    ? const Center(
                        child: Text(
                          'No orders yet.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 16,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async {
                          ref.invalidate(ordersProvider);
                          await ref
                              .read(ordersProvider.future)
                              .catchError((_) => page);
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: page.docs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, i) =>
                              _OrderCard(order: page.docs[i]),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String formatWhen(DateTime? t) {
  if (t == null) return '';
  final l = t.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hh = l.hour.toString().padLeft(2, '0');
  final mm = l.minute.toString().padLeft(2, '0');
  return '${months[l.month - 1]} ${l.day} · $hh:$mm';
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, label) = switch (order.status) {
      OrderStatus.pending => (
        AppColors.card,
        AppColors.forest,
        'Waiting for café',
      ),
      OrderStatus.cancelled when order.notAccepted => (
        AppColors.terracotta.withValues(alpha: 0.18),
        const Color(0xFF8A4A22),
        'Not accepted',
      ),
      OrderStatus.newOrder => (
        AppColors.tan.withValues(alpha: 0.6),
        AppColors.forest,
        'Preparing',
      ),
      OrderStatus.ready => (AppColors.green, Colors.white, 'Ready'),
      OrderStatus.completed => (AppColors.sage, AppColors.forest, 'Completed'),
      OrderStatus.cancelled => (
        AppColors.terracotta.withValues(alpha: 0.18),
        const Color(0xFF8A4A22),
        'Cancelled',
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = order.lines.map((l) => '${l.qty}× ${l.name}').join(', ');
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OrderDetailScreen(orderId: order.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '#${order.id} · ${order.branchName}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  StatusChip(order),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                summary,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted, height: 1.35),
              ),
              // The list does not poll faster for this; the details screen does.
              if (order.status == OrderStatus.pending)
                AcceptCountdown(
                  acceptBy: order.acceptBy,
                  builder: (_, left) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      left == Duration.zero
                          ? 'Still waiting for the café…'
                          : '${formatCountdown(left)} left for the café to accept',
                      style: const TextStyle(
                        color: AppColors.green,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatWhen(order.placedAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (order.notAccepted) ...[
                    TextButton(
                      onPressed: () => tryOrderAgain(context, ref),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.green,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text(
                        'Try again',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    money(order.total),
                    style: display(18, color: AppColors.green),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
