import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'logo/logo_geometry.dart';
import 'logo/logo_paths.dart';
import 'motion.dart';

/// Pull-to-refresh with the Robusta badge, in place of [RefreshIndicator].
///
/// Pulling down at the top slides the content down and lowers the badge
/// into the gap, its cup's rim drawing itself as the pull grows; past
/// [_triggerExtent] it pops and a light haptic says "let go". While
/// [onRefresh] runs the rim chases round the cup as a spinner and the bean
/// breathes; when it is done the rim closes, the badge pops once, and the
/// content slides back up.
///
/// [child] must be (or wrap) a vertical scroll view. Its top edge is made to
/// clamp rather than bounce, so the pull feels the same on iOS and Android;
/// the bottom keeps the platform's feel.
class LogoRefresh extends StatefulWidget {
  const LogoRefresh({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<LogoRefresh> createState() => _LogoRefreshState();
}

enum _Mode { idle, pulling, refreshing, finishing }

/// How far the content moves: past [_triggerExtent] a release refreshes;
/// while refreshing it rests at [_holdExtent]; it never goes past
/// [_maxExtent], however far the finger travels.
const _triggerExtent = 92.0;
const _holdExtent = 80.0;
const _maxExtent = 140.0;
const _badgeSize = 44.0;

class _LogoRefreshState extends State<LogoRefresh>
    with TickerProviderStateMixin {
  /// The gap above the content, in pixels.
  late final AnimationController _extent = AnimationController.unbounded(
    vsync: this,
  );

  /// Loops while refreshing: drives the spinner and the bean's breathing.
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  /// Plays once after a refresh: the rim closes and the badge pops.
  late final AnimationController _done = AnimationController(
    vsync: this,
    duration: Motion.slow,
  );

  _Mode _mode = _Mode.idle;

  /// How far the finger has pulled past the top; [_extent] follows it with
  /// a rubber-band falloff.
  double _pulled = 0;
  bool _armed = false;

  @override
  void dispose() {
    _extent.dispose();
    _spin.dispose();
    _done.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (_mode != _Mode.idle && _mode != _Mode.pulling) return false;

    switch (n) {
      // The top edge clamps, so pulling past it arrives as overscroll.
      case OverscrollNotification(:final overscroll, :final dragDetails)
          when dragDetails != null && overscroll < 0:
        _pullBy(-overscroll);
      // Pushing back up while pulled takes the pull back first.
      case ScrollUpdateNotification(:final scrollDelta?, :final dragDetails)
          when _mode == _Mode.pulling && dragDetails != null && scrollDelta > 0:
        _pullBy(-scrollDelta);
      case ScrollEndNotification() when _mode == _Mode.pulling:
        _release();
    }
    return false;
  }

  void _pullBy(double delta) {
    _extent.stop();
    _pulled = math.max(0, _pulled + delta);
    _mode = _pulled > 0 ? _Mode.pulling : _Mode.idle;
    _extent.value = _maxExtent * (1 - math.exp(-_pulled / _maxExtent));

    final armed = _extent.value >= _triggerExtent;
    if (armed && !_armed) HapticFeedback.lightImpact();
    if (armed != _armed) setState(() => _armed = armed);
  }

  Future<void> _release() async {
    final refresh = _armed;
    _pulled = 0;
    _armed = false;
    if (!refresh) {
      _mode = _Mode.idle;
      await _settle(0);
      return;
    }

    setState(() => _mode = _Mode.refreshing);
    _spin.repeat();
    _settle(_holdExtent);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) await _finish();
    }
  }

  Future<void> _finish() async {
    setState(() => _mode = _Mode.finishing);
    _spin.stop();
    await _done.forward(from: 0);
    if (!mounted) return;
    await _settle(0);
    if (!mounted) return;
    _done.value = 0;
    setState(() => _mode = _Mode.idle);
  }

  Future<void> _settle(double to) => _extent
      .animateTo(to, duration: Motion.medium, curve: Motion.emphasized)
      .orCancel
      .catchError((_) {});

  @override
  Widget build(BuildContext context) {
    final behavior = ScrollConfiguration.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: NotificationListener<OverscrollIndicatorNotification>(
        // The badge is the feedback at the top; no glow or stretch there.
        onNotification: (n) {
          if (n.depth == 0 && n.leading) n.disallowIndicator();
          return false;
        },
        child: ScrollConfiguration(
          behavior: _TopClampedBehavior(behavior),
          child: AnimatedBuilder(
            animation: Listenable.merge([_extent, _spin, _done]),
            child: widget.child,
            builder: (context, child) {
              final extent = math.max(0.0, _extent.value);
              return Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Transform.translate(offset: Offset(0, extent), child: child),
                  if (extent > 0) _badge(extent),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _badge(double extent) {
    final pull = (extent / _triggerExtent).clamp(0.0, 1.0);
    final busy = _mode == _Mode.refreshing || _mode == _Mode.finishing;
    // Lowered with the gap, centred in it once there is room.
    final top = math.max(extent / 2, _badgeSize * 0.7) - _badgeSize / 2;
    return Positioned(
      top: top - _badgeSize * (1 - pull) * 0.6,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Opacity(
            opacity: busy ? 1 : Curves.easeOut.transform(pull),
            child: SizedBox.square(
              dimension: _badgeSize,
              child: CustomPaint(
                painter: _BadgePainter(
                  pull: busy ? 1 : pull,
                  armed: _armed,
                  spin: _mode == _Mode.refreshing ? _spin.value : null,
                  done: _done.value,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The badge: the brand green disc with the white cup-and-bean mark.
class _BadgePainter extends CustomPainter {
  const _BadgePainter({
    required this.pull,
    required this.armed,
    required this.spin,
    required this.done,
  });

  /// 0..1 towards the trigger point: how much of the rim is drawn.
  final double pull;
  final bool armed;

  /// 0..1 round the loop while refreshing; null otherwise.
  final double? spin;

  /// 0..1 through the finishing pop.
  final double done;

  /// The mark's share of the badge.
  static const _markScale = 0.66;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final center = size.center(Offset.zero);

    // Grows in with the pull, sits a touch larger once armed, and pops when
    // the refresh completes.
    final pop = math.sin(done * math.pi) * 0.14;
    final scale = (0.55 + 0.45 * pull) * (armed ? 1.06 : 1) * (1 + pop);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    // A small turn as it comes down, settling upright at the trigger.
    canvas.rotate(-0.6 * (1 - pull));
    canvas.translate(-center.dx, -center.dy);

    canvas.drawCircle(
      center + const Offset(0, 2),
      r,
      Paint()
        ..color = AppColors.shadow.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(center, r, Paint()..color = AppColors.green);

    final side = size.shortestSide * _markScale;
    canvas.translate(center.dx - side / 2, center.dy - side / 2);
    LogoPaths.fitMark(canvas, side);
    _paintMark(canvas);
    canvas.restore();
  }

  void _paintMark(Canvas canvas) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = LogoGeometry.strokeWidth
      ..color = Colors.white;
    final ring = LogoPaths.ring.computeMetrics().first;
    final spin = this.spin;

    if (spin == null) {
      // Pulling: the rim draws itself, then the handle; when finishing, it
      // is whole.
      final p = math.max(pull, done);
      canvas.drawPath(ring.extractPath(0, ring.length * p), stroke);
      if (p >= 1) canvas.drawPath(LogoPaths.handle, stroke);
    } else {
      // Refreshing: a faint rim with a bright stretch chasing round it,
      // growing and shrinking as it goes.
      canvas.drawPath(
        LogoPaths.ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = LogoGeometry.strokeWidth
          ..color = Colors.white.withValues(alpha: 0.3),
      );
      canvas.drawPath(LogoPaths.handle, stroke);
      final length = ring.length * (0.3 + 0.2 * math.sin(spin * 2 * math.pi));
      final start = ring.length * spin;
      final end = start + length;
      canvas.drawPath(
        ring.extractPath(start, math.min(end, ring.length)),
        stroke,
      );
      if (end > ring.length) {
        canvas.drawPath(ring.extractPath(0, end - ring.length), stroke);
      }
    }

    // The bean and its arcs fade in over the second half of the pull, and
    // breathe while refreshing.
    final opacity = ((pull - 0.4) / 0.6).clamp(0.0, 1.0);
    if (opacity <= 0) return;
    final breathe = spin == null
        ? 1.0
        : 0.92 + 0.08 * math.cos(spin * 4 * math.pi);
    const c = LogoGeometry.markCenter;
    canvas.translate(c.dx, c.dy);
    canvas.scale(breathe);
    canvas.translate(-c.dx, -c.dy);
    final fill = Paint()..color = Colors.white.withValues(alpha: opacity);
    for (final part in [
      LogoPaths.beanTop,
      LogoPaths.beanBottom,
      LogoPaths.rimLeft,
      LogoPaths.rimRight,
    ]) {
      canvas.drawPath(part, fill);
    }
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.pull != pull ||
      old.armed != armed ||
      old.spin != spin ||
      old.done != done;
}

/// The surrounding behaviour, except that vertical scroll views clamp at
/// their top edge (see [_TopClampedPhysics]); horizontal rows inside, like
/// carousels, are left as they are.
class _TopClampedBehavior extends ScrollBehavior {
  const _TopClampedBehavior(this.parent);

  final ScrollBehavior parent;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final physics = parent.getScrollPhysics(context);
    // `context` is the Scrollable's own, so its axis is at hand.
    final scrollable = context.widget;
    final vertical =
        scrollable is Scrollable &&
        axisDirectionToAxis(scrollable.axisDirection) == Axis.vertical;
    return vertical ? _TopClampedPhysics(parent: physics) : physics;
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => parent.buildOverscrollIndicator(context, child, details);

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => parent.buildScrollbar(context, child, details);

  @override
  Set<PointerDeviceKind> get dragDevices => parent.dragDevices;

  @override
  Set<LogicalKeyboardKey> get pointerAxisModifiers =>
      parent.pointerAxisModifiers;

  @override
  TargetPlatform getPlatform(BuildContext context) =>
      parent.getPlatform(context);

  @override
  GestureVelocityTrackerBuilder velocityTrackerBuilder(BuildContext context) =>
      parent.velocityTrackerBuilder(context);

  @override
  bool shouldNotify(_TopClampedBehavior old) =>
      parent.runtimeType != old.parent.runtimeType ||
      parent.shouldNotify(old.parent);
}

/// Stops at the top edge instead of bouncing past it, so a pull there
/// reaches [LogoRefresh] as overscroll; everything else is the parent's.
class _TopClampedPhysics extends ScrollPhysics {
  const _TopClampedPhysics({super.parent});

  @override
  _TopClampedPhysics applyTo(ScrollPhysics? ancestor) =>
      _TopClampedPhysics(parent: buildParent(ancestor));

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final min = position.minScrollExtent;
    // Already at the top and moving further up.
    if (value < position.pixels && position.pixels <= min) {
      return value - position.pixels;
    }
    // Crossing the top edge from below.
    if (value < min && min < position.pixels) return value - min;
    return super.applyBoundaryConditions(position, value);
  }
}
