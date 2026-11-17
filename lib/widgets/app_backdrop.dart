import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The page background behind every screen: the page colour, soft glows of
/// the brand greens and tan, and a faint line drawing of coffee beans and
/// leaves. Every page route gets it through [BackdropPageTransitionsBuilder],
/// so scaffolds are transparent and it moves with its page in transitions.
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.cream,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _BackdropPainter(
                dark: AppColors.isDark,
                glowA: AppColors.greenLight,
                glowB: AppColors.tan,
                glowC: AppColors.sage,
                line: AppColors.forest,
              ),
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// Wraps a platform's page transition so each page sits on [AppBackdrop].
class BackdropPageTransitionsBuilder extends PageTransitionsBuilder {
  const BackdropPageTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    route.opaque ? AppBackdrop(child: child) : child,
  );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter({
    required this.dark,
    required this.glowA,
    required this.glowB,
    required this.glowC,
    required this.line,
  });

  final bool dark;
  final Color glowA;
  final Color glowB;
  final Color glowC;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w == 0 || h == 0) return;
    final k = dark ? 0.75 : 1.0;

    // Soft glows: radial gradients fading to nothing, so no edges anywhere.
    void glow(Offset c, double r, Color color, double alpha) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha * k),
              color.withValues(alpha: alpha * k * 0.45),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
    }

    glow(Offset(w * 1.0, h * 0.02), w * 0.95, glowA, 0.42);
    glow(Offset(w * -0.1, h * 0.46), w * 0.8, glowB, 0.26);
    glow(Offset(w * 0.95, h * 0.88), w * 0.85, glowC, 0.5);

    // The line drawing: thin, very faint, mostly along the edges.
    final pen = Paint()
      ..color = line.withValues(alpha: dark ? 0.08 : 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final (x, y, s, a) in const [
      (0.86, 0.17, 1.0, 0.5),
      (0.74, 0.27, 0.7, -0.4),
      (0.10, 0.12, 0.8, 0.9),
      (0.08, 0.63, 1.1, -0.7),
      (0.90, 0.56, 0.75, 1.2),
      (0.22, 0.86, 0.85, 0.3),
      (0.62, 0.95, 0.7, -1.1),
    ]) {
      _bean(canvas, Offset(w * x, h * y), 16 * s, a, pen);
    }
    _sprig(canvas, Offset(w * 0.96, h * 0.36), 70, 2.5, pen);
    _sprig(canvas, Offset(w * 0.02, h * 0.30), 60, -0.5, pen);
    _sprig(canvas, Offset(w * 0.80, h * 0.76), 54, 3.6, pen);
  }

  /// A coffee bean: an oval with its S-shaped crease.
  void _bean(Canvas canvas, Offset c, double r, double angle, Paint pen) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(angle);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 1.4, height: r * 2),
      pen,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, -r * 0.92)
        ..cubicTo(r * 0.45, -r * 0.3, -r * 0.45, r * 0.3, 0, r * 0.92),
      pen,
    );
    canvas.restore();
  }

  /// A curved stem with leaves in pairs, like a coffee branch.
  void _sprig(Canvas canvas, Offset start, double len, double angle, Paint p) {
    canvas
      ..save()
      ..translate(start.dx, start.dy)
      ..rotate(angle);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * 0.5, -len * 0.12, len, 0),
      p,
    );
    for (var i = 1; i <= 3; i++) {
      final t = i / 4;
      final base = Offset(len * t, -len * 0.12 * 4 * t * (1 - t) * 0.5);
      final leaf = len * 0.32 * (1.1 - t * 0.4);
      for (final side in const [-1.0, 1.0]) {
        _leaf(canvas, base, leaf, side * 0.75 - 0.15, p);
      }
    }
    _leaf(canvas, Offset(len, 0), len * 0.26, 0, p);
    canvas.restore();
  }

  void _leaf(Canvas canvas, Offset base, double len, double angle, Paint p) {
    canvas
      ..save()
      ..translate(base.dx, base.dy)
      ..rotate(angle);
    final wv = len * 0.32;
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * 0.5, -wv, len, 0)
        ..quadraticBezierTo(len * 0.5, wv, 0, 0)
        ..moveTo(len * 0.1, 0)
        ..lineTo(len * 0.8, 0),
      p,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.dark != dark ||
      old.glowA != glowA ||
      old.glowB != glowB ||
      old.glowC != glowC ||
      old.line != line;
}
