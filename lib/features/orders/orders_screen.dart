import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../data/models/order.dart';
import '../../state/orders_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/logo_refresh.dart';
import '../../widgets/motion.dart';
import 'order_acceptance.dart';
import 'order_detail_screen.dart';
import '../../core/app_icons.dart';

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
              padding: const EdgeInsets.fromLTRB(
                AppSpace.sm,
                AppSpace.sm,
                AppSpace.page,
                0,
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      AppIcons.backArrow,
                      color: AppColors.forest,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      context.s.orderHistory,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: display(AppFont.h1),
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
                    ? Center(
                        child: Text(
                          context.s.noOrders,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: AppFont.title,
                          ),
                        ),
                      )
                    : LogoRefresh(
                        onRefresh: () async {
                          ref.invalidate(ordersProvider);
                          await ref
                              .read(ordersProvider.future)
                              .catchError((_) => page);
                        },
                        child: ListView.separated(
                          padding: const EdgeInsets.all(AppSpace.page),
                          itemCount: page.docs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpace.lg),
                          itemBuilder: (_, i) => FadeSlideIn(
                            key: ValueKey(page.docs[i].id),
                            delay: Motion.stagger(i),
                            child: _OrderCard(order: page.docs[i]),
                          ),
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

class StatusChip extends StatelessWidget {
  const StatusChip(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (order.status) {
      OrderStatus.pending => (AppColors.card, AppColors.forest),
      OrderStatus.newOrder => (
        AppColors.tan.withValues(alpha: 0.6),
        AppColors.forest,
      ),
      OrderStatus.ready => (AppColors.green, Colors.white),
      OrderStatus.completed => (AppColors.sage, AppColors.forest),
      OrderStatus.cancelled => (
        AppColors.terracotta.withValues(alpha: 0.18),
        const Color(0xFF8A4A22),
      ),
    };
    final label = orderStatusLabel(order, context.lang);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: AppFont.small,
        ),
      ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = order.lines
        .map((l) => '${l.qty}× ${l.displayName}')
        .join(', ');
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OrderDetailScreen(orderId: order.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x2l),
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
                          fontSize: AppFont.title,
                        ),
                      ),
                    ),
                    StatusChip(order),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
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
                      padding: const EdgeInsets.only(top: AppSpace.xs),
                      child: Text(
                        left == Duration.zero
                            ? context.s.stillWaitingForCafe
                            : context.s.leftToAccept(formatCountdown(left)),
                        style: const TextStyle(
                          color: AppColors.green,
                          fontSize: AppFont.body,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.s.when(order.placedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: AppFont.body,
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
                        child: Text(
                          context.s.tryAgain,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                    ],
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          money(order.total, context.lang),
                          style: display(
                            AppFont.titleLg,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
