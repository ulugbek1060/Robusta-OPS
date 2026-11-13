import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The launch animation, drawn entirely in code (no image assets). One
/// timeline, in overlapping acts:
///
/// 1. a soft glow breathes in and faint beans drift up the background;
/// 2. a green disc swells out of the centre, sending three ripples outward,
///    while a dashed ring turns slowly inside it;
/// 3. a cup and saucer are sketched in white, line by line;
/// 4. a stream of coffee pours in from above, splashing droplets, and the
///    cup fills with a rolling surface that calms down;
/// 5. crema bubbles pop up on the surface;
/// 6. two olive sprigs grow around the foot of the disc, leaf by leaf;
/// 7. coffee beans drop in from above and bounce into a ring;
/// 8. tapered ribbons of steam curl up and drift;
/// 9. a glint of light sweeps across the disc and sparkles twinkle;
/// 10. "Robusta" rises letter by letter, a shimmer runs across it, and
///     "CUP OF COFFEE" spreads out underneath.
///
/// It plays once (about 3.6 s) and then calls [onFinished]. Nothing loops,
/// so the app — and its tests — always settle.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  final VoidCallback? onFinished;

  static const duration = Duration(milliseconds: 3600);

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
    body: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _Backdrop(t)),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 300,
                    height: 300,
                    child: CustomPaint(painter: _CupScene(t)),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  _Wordmark(t),
                ],
              ),
            ),
          ],
        );
      },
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

/// Rises 0→1 over [inFrom]..[inTo] and falls back over [outFrom]..[outTo].
double _bell(
  double t,
  double inFrom,
  double inTo,
  double outFrom,
  double outTo,
) => _phase(t, inFrom, inTo) * (1 - _phase(t, outFrom, outTo, Curves.easeIn));

const _coffeeLight = Color(0xFFC08A5B);
const _coffeeDark = Color(0xFF5E3C22);
const _crema = Color(0xFFEAD5B5);
const _leaf = Color(0xFF7FA052);

/// A coffee bean: a brown oval with its S-shaped crease, [s] across.
void _paintBean(Canvas canvas, double s, {double alpha = 1}) {
  final body = Rect.fromCenter(center: Offset.zero, width: s * 1.5, height: s);
  canvas.drawOval(
    body,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.5),
        colors: [
          const Color(0xFFB5895E).withValues(alpha: alpha),
          const Color(0xFF6E4A2C).withValues(alpha: alpha),
        ],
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
      ..color = const Color(0xFF4A2F1A).withValues(alpha: alpha),
  );
}

/// Draws the first [p] (0..1) of [path]'s length, as if by hand.
void _trace(Canvas canvas, Path path, double p, Paint paint) {
  if (p <= 0) return;
  for (final m in path.computeMetrics()) {
    canvas.drawPath(m.extractPath(0, m.length * p), paint);
  }
}

/// The whole screen behind the scene: a breathing glow and faint beans
/// drifting upward.
class _Backdrop extends CustomPainter {
  _Backdrop(this.t);

  final double t;

  // Where each drifting bean starts (as a share of the screen) and its size.
  static const _beans = [
    (0.12, 0.82, 26.0, 0.0),
    (0.84, 0.74, 22.0, 0.08),
    (0.22, 0.30, 18.0, 0.16),
    (0.76, 0.22, 24.0, 0.04),
    (0.50, 0.92, 20.0, 0.12),
    (0.92, 0.46, 16.0, 0.2),
    (0.06, 0.52, 20.0, 0.1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.45);

    // A sage glow that swells in and gently breathes.
    final glow = _phase(t, 0, 0.3) * (0.9 + 0.1 * math.sin(t * math.pi * 4));
    if (glow > 0) {
      final radius = size.shortestSide * 0.75;
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.sage.withValues(alpha: 0.9 * glow),
              AppColors.sage.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }

    // Faint beans floating upward, fading in and out.
    for (final (x, y, s, delay) in _beans) {
      final a = _bell(t, delay, delay + 0.25, 0.75, 1.0) * 0.16;
      if (a <= 0) continue;
      final rise = (t - delay).clamp(0.0, 1.0) * 60;
      canvas.save();
      canvas.translate(size.width * x, size.height * y - rise);
      canvas.rotate((x + y) * 4 + t * 1.2 * (x > 0.5 ? 1 : -1));
      _paintBean(canvas, s, alpha: a);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.t != t;
}

/// The illustration: disc, ripples, dashed ring, sprigs, cup, pour, coffee,
/// bubbles, beans, steam, glint and sparkles.
class _CupScene extends CustomPainter {
  _CupScene(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.32;
    final cup = _CupGeometry(c, r);

    _ripples(canvas, c, r);
    _sprigs(canvas, c, r);
    _disc(canvas, c, r);
    _dashedRing(canvas, c, r);
    _cup(canvas, cup);
    _pour(canvas, cup);
    _steam(canvas, cup, r);
    _glint(canvas, c, r);
    _beans(canvas, c, r);
    _sparkles(canvas, c, r);
  }

  /// Three rings that spread out from the disc and fade.
  void _ripples(Canvas canvas, Offset c, double r) {
    for (final start in [0.03, 0.1, 0.17]) {
      final p = _phase(t, start, start + 0.4, Curves.easeOut);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        c,
        r * (1 + p * 0.7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - p) + 0.5
          ..color = AppColors.green.withValues(alpha: 0.32 * (1 - p)),
      );
    }
  }

  /// The green disc, swelling in with an elastic overshoot.
  void _disc(Canvas canvas, Offset c, double r) {
    final p = _phase(t, 0, 0.22, Curves.elasticOut);
    if (p <= 0) return;
    final rr = r * p;
    canvas.drawCircle(
      c + const Offset(0, 10),
      rr,
      Paint()
        ..color = AppColors.green.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(
      c,
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6B8B44), AppColors.green, Color(0xFF3F5726)],
        ).createShader(Rect.fromCircle(center: c, radius: rr)),
    );
  }

  /// A thin dashed ring inside the disc's edge, turning slowly, like the
  /// rim of a stamp.
  void _dashedRing(Canvas canvas, Offset c, double r) {
    final p = _phase(t, 0.14, 0.4);
    if (p <= 0) return;
    const dashes = 36;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6
      ..color = Colors.white.withValues(alpha: 0.35 * p);
    final turn = t * math.pi * 0.6;
    final ring = r * 0.88;
    for (var i = 0; i < (dashes * p).round(); i++) {
      final a = turn + i * 2 * math.pi / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: ring),
        a,
        math.pi / dashes,
        false,
        paint,
      );
    }
  }

  /// Two olive sprigs curving up around the foot of the disc: the stem is
  /// drawn first, then each leaf unfurls along it.
  void _sprigs(Canvas canvas, Offset c, double r) {
    final grow = _phase(t, 0.36, 0.62, Curves.easeInOut);
    if (grow <= 0) return;
    for (final side in [-1.0, 1.0]) {
      final stem = Path()
        ..moveTo(c.dx + side * r * 0.15, c.dy + r * 1.12)
        ..quadraticBezierTo(
          c.dx + side * r * 1.2,
          c.dy + r * 1.05,
          c.dx + side * r * 1.22,
          c.dy - r * 0.05,
        );
      _trace(
        canvas,
        stem,
        grow,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.6
          ..color = AppColors.green,
      );
      final metric = stem.computeMetrics().first;
      const leaves = 5;
      for (var i = 0; i < leaves; i++) {
        final at = (i + 1) / (leaves + 1);
        final p = _phase(grow, at - 0.05, at + 0.25, Curves.easeOutBack);
        if (p <= 0) continue;
        final tan = metric.getTangentForOffset(metric.length * at)!;
        final outward = i.isEven ? 1.0 : -1.0;
        canvas.save();
        canvas.translate(tan.position.dx, tan.position.dy);
        canvas.rotate(-tan.angle + outward * 0.9 * side);
        canvas.scale(p);
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(r * 0.12, -r * 0.09, r * 0.24, 0)
          ..quadraticBezierTo(r * 0.12, r * 0.09, 0, 0);
        canvas.drawPath(
          leaf,
          Paint()..color = i.isEven ? _leaf : AppColors.green,
        );
        canvas.restore();
      }
    }
  }

  /// The cup and saucer sketched line by line, then the coffee inside.
  void _cup(Canvas canvas, _CupGeometry g) {
    final draw = _phase(t, 0.12, 0.38, Curves.easeInOut);
    if (draw <= 0) return;

    _coffee(canvas, g);

    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = g.r * 0.075
      ..color = Colors.white;

    _trace(canvas, g.body, _phase(draw, 0, 0.6), ink);
    _trace(canvas, g.handle, _phase(draw, 0.45, 0.8), ink);
    _trace(canvas, g.saucer, _phase(draw, 0.65, 1), ink);

    // A highlight down the cup's left side once it is drawn.
    final shine = _phase(t, 0.4, 0.55);
    if (shine > 0) {
      final hl = Path()
        ..moveTo(g.left + g.w * 0.12, g.top + g.h * 0.18)
        ..quadraticBezierTo(
          g.left + g.w * 0.1,
          g.top + g.h * 0.55,
          g.left + g.w * 0.26,
          g.top + g.h * 0.8,
        );
      _trace(
        canvas,
        hl,
        shine,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = g.r * 0.04
          ..color = Colors.white.withValues(alpha: 0.45),
      );
    }
  }

  /// How full the cup is (0..1).
  double get _fill => _phase(t, 0.32, 0.6, Curves.easeOutCubic);

  /// The coffee: clipped to the cup, its surface rolling (hard while the
  /// pour lands, calming after), with crema and bubbles on top.
  void _coffee(Canvas canvas, _CupGeometry g) {
    final fill = _fill;
    if (fill <= 0) return;
    canvas.save();
    canvas.clipPath(g.body);
    final level = g.bottom - (g.h * 0.84) * fill;
    final calm = _phase(t, 0.55, 0.95);
    final amp = 4.5 * (1 - calm) + 0.6;
    final roll = t * math.pi * 7;
    const steps = 28;
    double surface(double x) =>
        level +
        math.sin((x - g.left) / g.w * math.pi * 2.4 + roll) * amp +
        math.sin((x - g.left) / g.w * math.pi * 5.1 - roll * 1.3) * amp * 0.35;

    final wave = Path()..moveTo(g.left - 4, g.bottom + 4);
    for (var i = 0; i <= steps; i++) {
      final x = g.left - 4 + (g.w + 8) * i / steps;
      wave.lineTo(x, surface(x));
    }
    wave
      ..lineTo(g.right + 4, g.bottom + 4)
      ..close();
    canvas.drawPath(
      wave,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_coffeeLight, _coffeeDark],
        ).createShader(Rect.fromLTRB(g.left, level, g.right, g.bottom)),
    );

    // Crema: a pale band riding the surface.
    final crema = Path();
    for (var i = 0; i <= steps; i++) {
      final x = g.left - 4 + (g.w + 8) * i / steps;
      final y = surface(x);
      i == 0 ? crema.moveTo(x, y) : crema.lineTo(x, y);
    }
    canvas.drawPath(
      crema,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = _crema.withValues(alpha: 0.85 * fill),
    );

    // Bubbles popping up along the crema, each growing then settling.
    const bubbles = [0.18, 0.34, 0.47, 0.61, 0.73, 0.86, 0.27, 0.55, 0.79];
    for (var i = 0; i < bubbles.length; i++) {
      final start = 0.5 + i * 0.022;
      final p = _phase(t, start, start + 0.12, Curves.easeOutBack);
      if (p <= 0) continue;
      final x = g.left + g.w * bubbles[i];
      final y = surface(x) + (i.isEven ? 1.5 : 3.5);
      canvas.drawCircle(
        Offset(x, y),
        (i % 3 + 1.4) * p,
        Paint()..color = Colors.white.withValues(alpha: 0.75),
      );
    }
    canvas.restore();
  }

  /// A stream of coffee falling into the cup from above, with droplets
  /// thrown up where it lands. It narrows and lifts away when done.
  void _pour(Canvas canvas, _CupGeometry g) {
    final arrive = _phase(t, 0.28, 0.34, Curves.easeIn);
    final leave = _phase(t, 0.52, 0.58, Curves.easeIn);
    if (arrive <= 0 || leave >= 1) return;

    final x = g.cx - g.w * 0.08;
    final surfaceY = g.bottom - (g.h * 0.84) * _fill;
    final from = g.top - g.r * 1.2;
    final head = from + (surfaceY - from) * arrive; // the falling front
    final tail = from + (surfaceY - from) * leave; // the lifting end
    final width = g.r * 0.075 * (1 - leave * 0.6);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(x - width / 2, tail, x + width / 2, head),
        Radius.circular(width / 2),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_coffeeLight, _coffeeDark],
        ).createShader(Rect.fromLTRB(x - width, tail, x + width, head)),
    );

    // Droplets: each arcs up and out from the landing point, then falls.
    if (arrive < 1) return;
    for (var i = 0; i < 8; i++) {
      final born = 0.34 + i * 0.022;
      final life = ((t - born) / 0.09).clamp(0.0, 1.0);
      if (life <= 0 || life >= 1) continue;
      final dir = (i.isEven ? 1 : -1) * (0.6 + (i % 3) * 0.35);
      final dx = dir * g.r * 0.32 * life;
      final dy = -g.r * 0.28 * math.sin(life * math.pi);
      canvas.drawCircle(
        Offset(x + dx, surfaceY + dy),
        2.6 * (1 - life * 0.5),
        Paint()..color = _coffeeLight.withValues(alpha: 1 - life),
      );
    }
  }

  /// Tapered ribbons of steam: thick and clear at the cup, thin and faint
  /// at the top, swaying as they rise.
  void _steam(Canvas canvas, _CupGeometry g, double r) {
    final rim = g.top - r * 0.1;
    for (var i = 0; i < 3; i++) {
      final start = 0.6 + i * 0.06;
      final grow = _phase(t, start, start + 0.28, Curves.easeOut);
      if (grow <= 0) continue;
      final fade = 1 - _phase(t, 0.9, 1.0);
      final x = g.cx + (i - 1) * r * 0.28;
      final len = r * (0.6 + (i == 1 ? 0.18 : 0));
      final sway = r * 0.08 * (i.isEven ? 1 : -1);
      final drift = math.sin(t * math.pi * 4 + i * 1.7) * r * 0.035;
      final path = Path()
        ..moveTo(x, rim)
        ..cubicTo(
          x + sway + drift,
          rim - len * 0.33,
          x - sway + drift,
          rim - len * 0.66,
          x + drift * 1.6,
          rim - len,
        );
      final m = path.computeMetrics().first;
      const segs = 14;
      final shown = (segs * grow).ceil();
      for (var s = 0; s < shown; s++) {
        final a = m.length * s / segs;
        final b = m.length * math.min((s + 1) / segs, grow);
        if (b <= a) continue;
        final k = s / segs; // 0 at the cup, 1 at the tip
        canvas.drawPath(
          m.extractPath(a, b),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = r * 0.07 * (1 - k * 0.7)
            ..color = Colors.white.withValues(
              alpha: 0.9 * (1 - k * 0.75) * fade,
            ),
        );
      }
    }
  }

  /// A diagonal band of light sweeping once across the disc.
  void _glint(Canvas canvas, Offset c, double r) {
    final p = _phase(t, 0.68, 0.84, Curves.easeInOut);
    if (p <= 0 || p >= 1) return;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    final x = c.dx - r * 1.6 + r * 3.2 * p;
    final band = Path()
      ..moveTo(x - r * 0.15, c.dy - r * 1.2)
      ..lineTo(x + r * 0.15, c.dy - r * 1.2)
      ..lineTo(x - r * 0.35, c.dy + r * 1.2)
      ..lineTo(x - r * 0.65, c.dy + r * 1.2)
      ..close();
    canvas.drawPath(
      band,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.restore();
  }

  /// Beans dropping in from above, bouncing into a ring around the disc.
  void _beans(Canvas canvas, Offset c, double r) {
    const count = 8;
    for (var i = 0; i < count; i++) {
      final start = 0.5 + i * 0.03;
      final p = _phase(t, start, start + 0.2, Curves.bounceOut);
      final appear = _phase(t, start, start + 0.04);
      if (appear <= 0) continue;
      final angle = -math.pi / 2 + (i + 0.5) * 2 * math.pi / count;
      final home = c + Offset(math.cos(angle), math.sin(angle)) * r * 1.32;
      final pos = Offset(home.dx, home.dy - (1 - p) * r * 2.2);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + (1 - p) * math.pi * 2.5);
      canvas.scale(0.6 + 0.4 * appear);
      // A soft shadow that firms up as the bean lands.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(0, r * 0.1),
          width: r * 0.2,
          height: r * 0.07,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.12 * p)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      _paintBean(canvas, r * 0.15);
      canvas.restore();
    }
  }

  /// Four-pointed sparkles that twinkle around the scene near the end.
  void _sparkles(Canvas canvas, Offset c, double r) {
    const spots = [
      (-1.05, -0.95, 0.74),
      (1.1, -0.7, 0.79),
      (-1.25, 0.35, 0.84),
      (0.95, 1.0, 0.88),
      (0.2, -1.3, 0.81),
    ];
    for (final (dx, dy, start) in spots) {
      final p = _bell(t, start, start + 0.07, start + 0.08, start + 0.16);
      if (p <= 0) continue;
      final at = c + Offset(dx * r, dy * r);
      final s = r * 0.12 * p;
      final star = Path()
        ..moveTo(at.dx, at.dy - s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - s)
        ..close();
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p * math.pi / 4);
      canvas.translate(-at.dx, -at.dy);
      canvas.drawPath(
        star,
        Paint()..color = AppColors.green.withValues(alpha: p),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CupScene old) => old.t != t;
}

/// Where the cup's parts sit, worked out once per frame.
class _CupGeometry {
  _CupGeometry(Offset c, this.r) : cx = c.dx, w = r * 0.95, h = r * 0.72 {
    top = c.dy - h * 0.34;
    left = cx - w / 2;
    right = cx + w / 2;
    bottom = top + h;
    body = Path()
      ..moveTo(left, top)
      ..lineTo(right, top)
      ..cubicTo(right, top + h * 0.75, right - w * 0.18, bottom, cx, bottom)
      ..cubicTo(left + w * 0.18, bottom, left, top + h * 0.75, left, top);
    handle = Path()
      ..moveTo(right - w * 0.04, top + h * 0.18)
      ..cubicTo(
        right + w * 0.32,
        top + h * 0.1,
        right + w * 0.32,
        top + h * 0.62,
        right - w * 0.1,
        top + h * 0.62,
      );
    saucer = Path()
      ..moveTo(cx - w * 0.82, bottom + h * 0.1)
      ..quadraticBezierTo(
        cx,
        bottom + h * 0.32,
        cx + w * 0.82,
        bottom + h * 0.1,
      );
  }

  final double r;
  final double cx;
  final double w;
  final double h;
  late final double top;
  late final double left;
  late final double right;
  late final double bottom;
  late final Path body;
  late final Path handle;
  late final Path saucer;
}

/// "Robusta", rising letter by letter, a shimmer sweeping across it, then
/// the tagline spreading out underneath.
class _Wordmark extends StatelessWidget {
  const _Wordmark(this.t);

  final double t;

  static const _word = 'Robusta';

  @override
  Widget build(BuildContext context) {
    final tagline = _phase(t, 0.84, 0.98);
    final shimmer = _phase(t, 0.82, 1.0, Curves.easeInOut);
    final word = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _word.length; i++)
          Builder(
            builder: (_) {
              final start = 0.64 + i * 0.03;
              final p = _phase(t, start, start + 0.16, Curves.easeOutBack);
              return Opacity(
                opacity: p.clamp(0.0, 1.0),
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..translateByDouble(0, 26 * (1 - p), 0, 1)
                    ..rotateZ((1 - p) * (i.isEven ? -0.25 : 0.25)),
                  child: Text(
                    _word[i],
                    style: display(AppFont.splash, color: AppColors.forest),
                  ),
                ),
              );
            },
          ),
      ],
    );

    return Column(
      children: [
        ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.transparent,
              Colors.white.withValues(
                alpha: shimmer > 0 && shimmer < 1 ? 0.6 : 0,
              ),
              Colors.transparent,
            ],
            stops: [
              (shimmer * 1.4 - 0.4).clamp(0.0, 1.0),
              (shimmer * 1.4 - 0.2).clamp(0.0, 1.0),
              (shimmer * 1.4).clamp(0.0, 1.0),
            ],
          ).createShader(rect),
          child: word,
        ),
        const SizedBox(height: AppSpace.xs),
        Opacity(
          opacity: tagline,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - tagline)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Rule(tagline),
                const SizedBox(width: AppSpace.md),
                Text(
                  'CUP OF COFFEE',
                  style: overline(
                    color: AppColors.green,
                  ).copyWith(letterSpacing: 1.5 + 2.5 * tagline),
                ),
                const SizedBox(width: AppSpace.md),
                _Rule(tagline),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A short line either side of the tagline, drawing out from the middle.
class _Rule extends StatelessWidget {
  const _Rule(this.p);

  final double p;

  @override
  Widget build(BuildContext context) => Container(
    width: 22 * p,
    height: 1.5,
    color: AppColors.green.withValues(alpha: 0.6),
  );
}
