import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/logo/logo_geometry.dart';
import '../../widgets/logo/logo_paths.dart';

/// When each beat of the splash plays, as a share of `SplashScreen.duration`.
/// The beats overlap, so the logo builds up as one movement.
abstract final class _Beats {
  /// The disc lands with a soft overshoot.
  static const disc = Interval(0, 0.22, curve: Curves.easeOutBack);
  static const discFade = Interval(0, 0.06);

  /// Two ripples run outward from the disc's edge: (start, opacity).
  static const ripples = [(0.12, 0.30), (0.20, 0.18)];
  static const rippleLength = 0.38;

  /// The cup's rim is drawn in one stroke; the handle reaches out of it.
  static const ring = Interval(0.14, 0.44, curve: Curves.easeInOutCubic);
  static const handle = Interval(0.36, 0.48, curve: Curves.easeOutCubic);

  /// The bean halves glide in and lock together, then pulse once.
  static const bean = Interval(0.30, 0.56, curve: Curves.easeOutCubic);
  static const beanFade = Interval(0.30, 0.40, curve: Curves.easeOutCubic);
  static const beanPulse = Interval(0.55, 0.68, curve: Curves.easeInOut);

  /// The thin arcs beside the bean sweep in around the rim.
  static const rims = Interval(0.50, 0.68, curve: Curves.easeInOutCubic);

  /// A glint of light crosses the badge.
  static const sheen = Interval(0.62, 0.86, curve: Curves.easeInOutSine);

  /// "ROBUSTA" rises letter by letter: the first letter's window, then each
  /// next letter starts [wordmarkStagger] later.
  static const wordmarkStart = 0.56;
  static const wordmarkLength = 0.18;
  static const wordmarkStagger = 0.028;

  /// "CUP OF COFFEE" fades in, its letters closing up.
  static const taglineStart = 0.72;
  static const taglineLength = 0.18;
  static const taglineStagger = 0.01;

  /// The [i]-th letter's window of a line starting at [start].
  static Interval letter(
    int i,
    double start,
    double length,
    double stagger,
    Curve curve,
  ) => Interval(
    start + i * stagger,
    math.min(1, start + length + i * stagger),
    curve: curve,
  );
}

/// The logo at moment [t] (0..1) of the launch animation, built from the
/// logo's real parts ([LogoPaths]):
///
/// 1. the green disc lands with a soft overshoot, its shadow settling under
///    it, and two ripples run outward;
/// 2. the cup's rim is drawn in one stroke and the handle reaches out of it;
/// 3. the bean's two halves glide in from opposite corners and lock
///    together with a small pulse;
/// 4. the thin arcs beside the bean sweep in around the rim;
/// 5. a glint of light crosses the badge;
/// 6. "ROBUSTA" rises letter by letter out of a mask, and "CUP OF COFFEE"
///    closes up underneath.
///
/// At `t == 1` it is the finished logo.
class SplashLogoPainter extends CustomPainter {
  const SplashLogoPainter(this.t);

  final double t;

  static const _ink = Colors.white;

  /// Cached: the letter lines never change.
  static final _wordmarkBounds = LogoPaths.lineBounds(LogoPaths.wordmark);
  static final _taglineBounds = LogoPaths.lineBounds(LogoPaths.tagline);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / LogoGeometry.size);
    _paintRipples(canvas);
    _paintDisc(canvas);
    _paintCup(canvas);
    _paintBean(canvas);
    _paintRims(canvas);
    _paintSheen(canvas);
    _paintWordmark(canvas);
    _paintTagline(canvas);
    canvas.restore();
  }

  void _paintRipples(Canvas canvas) {
    for (final (start, opacity) in _Beats.ripples) {
      final p = Interval(
        start,
        start + _Beats.rippleLength,
        curve: Curves.easeOutQuart,
      ).transform(t);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        LogoGeometry.discCenter,
        LogoGeometry.discRadius * (1 + 0.32 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 + 14 * (1 - p)
          ..color = AppColors.green.withValues(alpha: opacity * (1 - p)),
      );
    }
  }

  void _paintDisc(Canvas canvas) {
    final scale = _Beats.disc.transform(t);
    if (scale <= 0) return;
    final opacity = _Beats.discFade.transform(t);
    const center = LogoGeometry.discCenter;
    final radius = LogoGeometry.discRadius * scale;

    // A soft shadow that tightens as the disc settles.
    canvas.drawCircle(
      center + Offset(0, 26 * scale),
      radius * 0.94,
      Paint()
        ..color = AppColors.shadow.withValues(alpha: 0.22 * opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 34 + 20 * (1 - scale)),
    );

    // Lit from the top left while it lands; flat brand green once settled.
    final light = Color.lerp(
      AppColors.green,
      AppColors.greenLight,
      1 - scale.clamp(0.0, 1.0),
    )!;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 1.1,
          colors: [
            light.withValues(alpha: opacity),
            AppColors.green.withValues(alpha: opacity),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  void _paintCup(Canvas canvas) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = LogoGeometry.strokeWidth
      ..color = _ink;

    // The rim, from below the handle all the way round.
    _drawPart(canvas, LogoPaths.ring, 0, _Beats.ring.transform(t), stroke);
    // The handle, growing outward from the rim.
    _drawPart(
      canvas,
      LogoPaths.handle,
      1 - _Beats.handle.transform(t),
      1,
      stroke,
    );
  }

  void _paintBean(Canvas canvas) {
    final p = _Beats.bean.transform(t);
    if (p <= 0) return;
    final pulse = math.sin(_Beats.beanPulse.transform(t) * math.pi);
    final fill = Paint()
      ..color = _ink.withValues(alpha: _Beats.beanFade.transform(t));

    canvas.save();
    _aroundCup(canvas, scale: 0.75 + 0.25 * p + 0.05 * pulse);
    // The halves come from opposite corners, turning as they come.
    for (final (half, side) in [
      (LogoPaths.beanTop, 1.0),
      (LogoPaths.beanBottom, -1.0),
    ]) {
      final away = side * (1 - p);
      canvas.save();
      canvas.translate(70 * away, -110 * away);
      _aroundCup(canvas, rotation: 0.35 * away);
      canvas.drawPath(half, fill);
      canvas.restore();
    }
    canvas.restore();
  }

  /// The left arc sweeps downward and the right one upward, like the cup
  /// being turned.
  void _paintRims(Canvas canvas) {
    final p = _Beats.rims.transform(t);
    if (p <= 0) return;
    const tips = LogoGeometry.rimTips;
    final fill = Paint()..color = _ink;
    for (final (rim, from, to) in [
      (LogoPaths.rimLeft, tips[0], tips[1]),
      (LogoPaths.rimRight, tips[2], tips[3]),
    ]) {
      canvas.save();
      canvas.clipPath(_wedge(from, to, p));
      canvas.drawPath(rim, fill);
      canvas.restore();
    }
  }

  void _paintSheen(Canvas canvas) {
    final p = _Beats.sheen.transform(t);
    if (p <= 0 || p >= 1) return;
    const center = LogoGeometry.discCenter;
    const radius = LogoGeometry.discRadius;
    final x = center.dx + radius * (2.8 * p - 1.4);
    final band = Rect.fromCenter(
      center: Offset(x, center.dy),
      width: 260,
      height: radius * 3,
    );

    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.translate(x, center.dy);
    canvas.rotate(0.45);
    canvas.translate(-x, -center.dy);
    canvas.drawRect(
      band,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = LinearGradient(
          colors: [
            _ink.withValues(alpha: 0),
            _ink.withValues(alpha: 0.16),
            _ink.withValues(alpha: 0),
          ],
        ).createShader(band),
    );
    canvas.restore();
  }

  /// Each letter rises from below the line, hidden until it crosses it.
  void _paintWordmark(Canvas canvas) {
    if (t < _Beats.wordmarkStart) return;
    final line = _wordmarkBounds;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, line.top - 40, LogoGeometry.size, line.bottom + 1),
    );
    for (final (i, letter) in LogoPaths.wordmark.indexed) {
      final p = _Beats.letter(
        i,
        _Beats.wordmarkStart,
        _Beats.wordmarkLength,
        _Beats.wordmarkStagger,
        Curves.easeOutQuart,
      ).transform(t);
      if (p <= 0) continue;
      canvas.save();
      canvas.translate(0, (line.height + 6) * (1 - p));
      canvas.drawPath(letter, Paint()..color = _ink.withValues(alpha: p));
      canvas.restore();
    }
    canvas.restore();
  }

  /// Letters fade in from slightly wider apart, closing up to their places.
  void _paintTagline(Canvas canvas) {
    if (t < _Beats.taglineStart) return;
    final middle = _taglineBounds.center.dx;
    for (final (i, letter) in LogoPaths.tagline.indexed) {
      final p = _Beats.letter(
        i,
        _Beats.taglineStart,
        _Beats.taglineLength,
        _Beats.taglineStagger,
        Curves.easeOutCubic,
      ).transform(t);
      if (p <= 0) continue;
      final spread = (letter.getBounds().center.dx - middle) * 0.3 * (1 - p);
      canvas.save();
      canvas.translate(spread, 0);
      canvas.drawPath(letter, Paint()..color = _ink.withValues(alpha: p));
      canvas.restore();
    }
  }

  /// Rotates and scales the canvas about the centre of the cup.
  static void _aroundCup(
    Canvas canvas, {
    double rotation = 0,
    double scale = 1,
  }) {
    const c = LogoGeometry.markCenter;
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rotation);
    canvas.scale(scale);
    canvas.translate(-c.dx, -c.dy);
  }

  /// A pie slice about the cup's centre, opening from [from] towards [to]
  /// by [p] (0..1), padded so the arcs' round tips are covered.
  static Path _wedge(Offset from, Offset to, double p) {
    const c = LogoGeometry.markCenter;
    const pad = 0.2;
    double angle(Offset o) => math.atan2(o.dy - c.dy, o.dx - c.dx);

    final start = angle(from);
    // The short way round, whichever direction that is.
    final sweep = (angle(to) - start + math.pi) % (2 * math.pi) - math.pi;
    final dir = sweep.sign;
    return Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(
        Rect.fromCircle(center: c, radius: 400),
        start - pad * dir,
        (sweep + 2 * pad * dir) * p,
        false,
      )
      ..close();
  }

  /// Draws the stretch of [path] between [from] and [to] (shares of its
  /// length, 0..1).
  static void _drawPart(
    Canvas canvas,
    Path path,
    double from,
    double to,
    Paint paint,
  ) {
    if (to <= from) return;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(m.length * from, m.length * to), paint);
    }
  }

  @override
  bool shouldRepaint(SplashLogoPainter old) => old.t != t;
}

/// A faint sage glow that blooms behind the logo as it lands.
class SplashGlowPainter extends CustomPainter {
  const SplashGlowPainter(this.t);

  final double t;

  static const _bloom = Interval(0.05, 0.45, curve: Curves.easeOutCubic);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _bloom.transform(t);
    if (p <= 0) return;
    final center = size.center(Offset.zero);
    final radius = AppSize.splashLogo * (0.9 + 0.25 * p);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.sage.withValues(alpha: p),
            AppColors.sage.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(SplashGlowPainter old) => old.t != t;
}
