import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../data/models/cart.dart';
import '../../data/models/order.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// How long the café has to answer; only used to draw how much of it is left.
const acceptWindow = Duration(minutes: 2);

/// "1:42". Rounded up, so a fresh order reads 2:00 and 0:00 means the time is up.
String formatCountdown(Duration left) {
  final s = left.isNegative ? 0 : (left.inMilliseconds / 1000).ceil();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// "Try again" after the café declined or never answered: the server has already
/// put the items and branch back in the cart, so reload it and open it. If it
/// comes back empty (the customer had started a new cart, which the server keeps)
/// there is nothing to review, so the menu opens instead.
Future<void> tryOrderAgain(BuildContext context, WidgetRef ref) async {
  // Read before popping: [ref] belongs to a screen that is about to go.
  final tabs = ref.read(tabIndexProvider.notifier);
  ref.invalidate(cartProvider);
  Cart? cart;
  try {
    cart = await ref.read(cartProvider.future);
  } catch (_) {
    // The cart tab shows the error and a retry.
  }
  if (!context.mounted) return;
  Navigator.of(context).popUntil((r) => r.isFirst);
  tabs.go(cart != null && cart.isEmpty ? 0 : 1);
}

void backToMenu(BuildContext context, WidgetRef ref) {
  final tabs = ref.read(tabIndexProvider.notifier);
  Navigator.of(context).popUntil((r) => r.isFirst);
  tabs.go(0);
}

/// Rebuilds once a second with the time left until [acceptBy], and stops at zero.
///
/// Counted from `acceptBy` rather than from when it was first shown, so leaving and
/// coming back keeps the right time. The phone's clock may be a little off from the
/// server's: this is a display only, and the polled status decides what happens.
class AcceptCountdown extends StatefulWidget {
  const AcceptCountdown({
    super.key,
    required this.acceptBy,
    required this.builder,
  });

  final DateTime? acceptBy;
  final Widget Function(BuildContext context, Duration left) builder;

  @override
  State<AcceptCountdown> createState() => _AcceptCountdownState();
}

class _AcceptCountdownState extends State<AcceptCountdown> {
  Timer? _timer;

  Duration get _left {
    final by = widget.acceptBy;
    if (by == null) return Duration.zero;
    final left = by.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(AcceptCountdown old) {
    super.didUpdateWidget(old);
    if (old.acceptBy != widget.acceptBy) _start();
  }

  void _start() {
    _timer?.cancel();
    if (_left == Duration.zero) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left == Duration.zero) t.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _left);
}

/// Step 1 of docs/mobile-order-acceptance.md: the café has the order but has not
/// answered yet. Leaving does not cancel anything; the order keeps waiting.
class WaitingForCafeCard extends ConsumerWidget {
  const WaitingForCafeCard({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reconnecting = ref.watch(orderReconnectingProvider(order.id));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.x4l),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(28),
      ),
      child: AcceptCountdown(
        acceptBy: order.acceptBy,
        builder: (context, left) {
          final over = left == Duration.zero;
          return Row(
            children: [
              SizedBox(
                width: 84,
                height: 84,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: (left.inMilliseconds / acceptWindow.inMilliseconds)
                          .clamp(0.0, 1.0),
                      strokeWidth: 6,
                      strokeCap: StrokeCap.round,
                      color: AppColors.onGreen,
                      backgroundColor: AppColors.onGreen.withValues(alpha: 0.2),
                    ),
                    Center(
                      child: Text(
                        formatCountdown(left),
                        style: display(AppFont.h3, color: AppColors.onGreen),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x3l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.s.waitingForAcceptance,
                      style: display(21, color: AppColors.onGreen),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      reconnecting
                          ? context.s.reconnecting
                          : over
                          ? context.s.stillWaiting
                          : context.s.canLeave,
                      style: TextStyle(
                        color: AppColors.onGreen.withValues(alpha: 0.8),
                        fontSize: AppFont.bodyMd,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Step 3: the café declined the order or never answered. The items are back in
/// the cart, one tap away.
class NotAcceptedCard extends ConsumerStatefulWidget {
  const NotAcceptedCard({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<NotAcceptedCard> createState() => _NotAcceptedCardState();
}

class _NotAcceptedCardState extends ConsumerState<NotAcceptedCard> {
  bool _busy = false;

  Future<void> _tryAgain() async {
    setState(() => _busy = true);
    await tryOrderAgain(context, ref);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final headline = widget.order.cancelReason == CancelReason.timeout
        ? context.s.cafeTimedOut
        : context.s.cafeDeclined;

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.x4l),
          decoration: BoxDecoration(
            color: AppColors.terracotta.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headline, style: display(AppFont.h3)),
              const SizedBox(height: AppSpace.xs),
              Text(
                context.s.itemsBackInCart,
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: AppFont.bodyLg,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x2l),
        PillButton(
          label: context.s.tryAgain,
          onPressed: _tryAgain,
          loading: _busy,
        ),
        const SizedBox(height: AppSpace.md),
        PillButton(
          label: context.s.backToMenu,
          style: PillStyle.outline,
          onPressed: _busy ? null : () => backToMenu(context, ref),
        ),
      ],
    );
  }
}
