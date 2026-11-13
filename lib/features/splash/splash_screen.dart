import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The launch animation, drawn entirely in code (no image assets):
///
/// 1. a green disc swells out of the centre, sending two ripples outward;
/// 2. a cup and saucer are sketched in white line by line;
/// 3. coffee pours in and settles with a gently rolling surface;
/// 4. coffee beans pop up around the disc, spinning into place;
/// 5. three ribbons of steam curl up out of the cup;
/// 6. "Robusta" rises in letter by letter, then "cup of coffee".
///
/// It plays once (about 2.8 s) and then calls [onFinished]. Nothing loops,
/// so the app — and its tests — always settle.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  static const duration = Duration(milliseconds: 2800);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: Center(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 280,
                height: 280,
                child: CustomPaint(painter: _CupScene(t)),
              ),
              const SizedBox(height: 18),
              _Wordmark(t),
            ],
          );
        },
      ),
    ),
  );
}

/// Progress of [t] through the window [from]..[to], eased.
double _phase(
  double t,
  double from,
  double to, [
  Curve curve = Curves.easeOutCubic,
]) => curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

/// The illustration: disc, ripples, cup, coffee, beans and steam.
class _CupScene extends CustomPainter {
  _CupScene(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;

    _ripples(canvas, c, r);
    _disc(canvas, c, r);
    _beans(canvas, c, r);
    _cup(canvas, c, r);
    _steam(canvas, c, r);
  }

  /// Two rings that spread out from the disc and fade.
  void _ripples(Canvas canvas, Offset c, double r) {
    for (final start in [0.06, 0.16]) {
      final p = _phase(t, start, start + 0.45, Curves.easeOut);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        c,
        r * (1 + p * 0.55),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - p) + 0.5
          ..color = AppColors.green.withValues(alpha: 0.35 * (1 - p)),
      );
    }
  }

  /// The green disc, swelling in with a little overshoot.
  void _disc(Canvas canvas, Offset c, double r) {
    final p = _phase(t, 0, 0.28, Curves.elasticOut);
    if (p <= 0) return;
    final rect = Rect.fromCircle(center: c, radius: r * p);
    canvas.drawCircle(
      c + const Offset(0, 8),
      r * p,
      Paint()
        ..color = AppColors.green.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.drawCircle(
      c,
      r * p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF62823D), AppColors.green],
        ).createShader(rect),
    );
  }

  /// Six beans that pop up on a ring around the disc, spinning as they land.
  void _beans(Canvas canvas, Offset c, double r) {
    const count = 6;
    for (var i = 0; i < count; i++) {
      final start = 0.42 + i * 0.045;
      final p = _phase(t, start, start + 0.22, Curves.easeOutBack);
      if (p <= 0) continue;
      final angle = -math.pi / 2 + (i + 0.5) * 2 * math.pi / count;
      final orbit = r * (1.08 + 0.2 * p);
      final pos = c + Offset(math.cos(angle), math.sin(angle)) * orbit;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + (1 - p) * math.pi * 1.5);
      canvas.scale(p.clamp(0.0, 1.2));
      _bean(canvas, r * 0.13);
      canvas.restore();
    }
  }

  /// A coffee bean: a brown oval with its S-shaped crease.
  void _bean(Canvas canvas, double s) {
    final body = Rect.fromCenter(
      center: Offset.zero,
      width: s * 1.5,
      height: s,
    );
    canvas.drawOval(
      body,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          colors: [Color(0xFFB5895E), Color(0xFF6E4A2C)],
        ).createShader(body),
    );
    final crease = Path()
      ..moveTo(-s * 0.62, 0)
      ..cubicTo(-s * 0.2, -s * 0.28, s * 0.2, s * 0.28, s * 0.62, 0);
    canvas.drawPath(
      crease,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.12
        ..color = const Color(0xFF4A2F1A),
    );
  }

  /// The cup and saucer, drawn line by line, then filled with coffee.
  void _cup(Canvas canvas, Offset c, double r) {
    final draw = _phase(t, 0.14, 0.44, Curves.easeInOut);
    if (draw <= 0) return;

    final w = r * 0.95; // cup width at the rim
    final h = r * 0.72; // cup height
    final top = c.dy - h * 0.38;
    final left = c.dx - w / 2;
    final right = c.dx + w / 2;
    final bottom = top + h;

    // The cup's body: rim, sides curving into the base.
    final body = Path()
      ..moveTo(left, top)
      ..lineTo(right, top)
      ..cubicTo(right, top + h * 0.75, right - w * 0.18, bottom, c.dx, bottom)
      ..cubicTo(left + w * 0.18, bottom, left, top + h * 0.75, left, top);

    // Coffee: clipped to the cup, rising with a rolling surface.
    final fill = _phase(t, 0.36, 0.66, Curves.easeOutCubic);
    if (fill > 0) {
      canvas.save();
      canvas.clipPath(body);
      final level = bottom - (h * 0.86) * fill;
      final wave = Path()..moveTo(left - 4, bottom + 4);
      const steps = 24;
      final roll = t * math.pi * 6;
      final amp = 3.5 * (1 - _phase(t, 0.6, 0.95)) + 0.6;
      for (var i = 0; i <= steps; i++) {
        final x = left - 4 + (w + 8) * i / steps;
        final y = level + math.sin(i / steps * math.pi * 2 + roll) * amp;
        wave.lineTo(x, y);
      }
      wave
        ..lineTo(right + 4, bottom + 4)
        ..close();
      canvas.drawPath(
        wave,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [Color(0xFFC08A5B), Color(0xFF6E4A2C)],
          ).createShader(Rect.fromLTRB(left, level, right, bottom)),
      );
      // A pale crema line along the surface.
      canvas.drawLine(
        Offset(left, level + 1),
        Offset(right, level + 1),
        Paint()
          ..strokeWidth = 2.5
          ..color = const Color(0xFFE9D3B4).withValues(alpha: 0.7 * fill),
      );
      canvas.restore();
    }

    // The handle, on the right.
    final handle = Path()
      ..moveTo(right - w * 0.04, top + h * 0.18)
      ..cubicTo(
        right + w * 0.32,
        top + h * 0.1,
        right + w * 0.32,
        top + h * 0.62,
        right - w * 0.1,
        top + h * 0.62,
      );

    // The saucer: a flat curve under the cup.
    final saucer = Path()
      ..moveTo(c.dx - w * 0.82, bottom + h * 0.1)
      ..quadraticBezierTo(
        c.dx,
        bottom + h * 0.32,
        c.dx + w * 0.82,
        bottom + h * 0.1,
      );

    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * 0.07
      ..color = Colors.white;

    // Sketched in order: body, then handle, then saucer.
    _trace(canvas, body, _phase(draw, 0, 0.6), ink);
    _trace(canvas, handle, _phase(draw, 0.45, 0.8), ink);
    _trace(canvas, saucer, _phase(draw, 0.65, 1), ink);
  }

  /// Draws the first [p] (0..1) of [path]'s length, as if by hand.
  void _trace(Canvas canvas, Path path, double p, Paint paint) {
    if (p <= 0) return;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * p), paint);
    }
  }

  /// Three wavy ribbons of steam drawn upward from the cup, then fading.
  void _steam(Canvas canvas, Offset c, double r) {
    final h = r * 0.72;
    final rim = c.dy - h * 0.38 - r * 0.08;
    for (var i = 0; i < 3; i++) {
      final start = 0.52 + i * 0.07;
      final grow = _phase(t, start, start + 0.3, Curves.easeOut);
      if (grow <= 0) continue;
      final fade = 1 - _phase(t, 0.88, 1.0);
      final x = c.dx + (i - 1) * r * 0.26;
      final len = r * (0.55 + (i == 1 ? 0.15 : 0));
      final sway = r * 0.07 * (i.isEven ? 1 : -1);
      final drift = math.sin(t * math.pi * 3 + i) * r * 0.025;
      final path = Path()
        ..moveTo(x, rim)
        ..cubicTo(
          x + sway + drift,
          rim - len * 0.33,
          x - sway + drift,
          rim - len * 0.66,
          x + drift,
          rim - len,
        );
      _trace(
        canvas,
        path,
        grow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * 0.055
          ..color = Colors.white.withValues(alpha: 0.85 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_CupScene old) => old.t != t;
}

/// "Robusta", rising in letter by letter, then the tagline.
class _Wordmark extends StatelessWidget {
  const _Wordmark(this.t);

  final double t;

  static const _word = 'Robusta';

  @override
  Widget build(BuildContext context) {
    final tagline = _phase(t, 0.82, 1.0);
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _word.length; i++)
              Builder(
                builder: (_) {
                  final start = 0.6 + i * 0.03;
                  final p = _phase(t, start, start + 0.18, Curves.easeOutBack);
                  return Opacity(
                    opacity: p.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, 22 * (1 - p)),
                      child: Text(
                        _word[i],
                        style: display(44, color: AppColors.forest),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Opacity(
          opacity: tagline,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - tagline)),
            child: Text(
              'CUP OF COFFEE',
              style: overline(
                color: AppColors.green,
              ).copyWith(letterSpacing: 2 + 2 * tagline),
            ),
          ),
        ),
      ],
    );
  }
}
