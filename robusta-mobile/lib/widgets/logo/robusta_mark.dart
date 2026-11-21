import 'package:flutter/material.dart';

import 'logo_geometry.dart';
import 'logo_paths.dart';

/// The Robusta cup-and-bean mark on its own (no badge, no lettering), in a
/// single [color]: the stand-in wherever a product has no photo yet.
class RobustaMark extends StatelessWidget {
  const RobustaMark({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _MarkPainter(color)),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  static final _filled = [
    LogoPaths.beanTop,
    LogoPaths.beanBottom,
    LogoPaths.rimLeft,
    LogoPaths.rimRight,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // One layer at the colour's opacity, so where parts overlap (the handle
    // on the rim, the arcs' tips) a translucent mark stays even.
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
    );
    final side = size.shortestSide;
    canvas.translate((size.width - side) / 2, (size.height - side) / 2);
    LogoPaths.fitMark(canvas, side);

    final solid = color.withValues(alpha: 1);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = LogoGeometry.strokeWidth
      ..color = solid;
    canvas.drawPath(LogoPaths.ring, stroke);
    canvas.drawPath(LogoPaths.handle, stroke);

    final fill = Paint()..color = solid;
    for (final path in _filled) {
      canvas.drawPath(path, fill);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
