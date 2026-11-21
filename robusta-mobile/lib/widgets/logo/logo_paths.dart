import 'dart:ui';

import 'logo_geometry.dart';

/// The logo's parts from [LogoGeometry], parsed once into [Path]s, in the
/// logo's 1000 × 1000 box.
abstract final class LogoPaths {
  /// The square that frames the cup-and-bean mark on its own: centred
  /// between the handle's tip and the rim's far side, just past the stroke.
  static const markBox = Rect.fromLTRB(282.7, 171.3, 706.7, 595.3);

  /// Scales and moves [canvas] so [markBox] fills a [side]-wide square at
  /// the origin.
  static void fitMark(Canvas canvas, double side) {
    canvas.scale(side / markBox.width);
    canvas.translate(-markBox.left, -markBox.top);
  }

  /// Stroked with [LogoGeometry.strokeWidth] and round caps.
  static final ring = _parse(LogoGeometry.ring);
  static final handle = _parse(LogoGeometry.handle);

  static final beanTop = _parse(LogoGeometry.beanTop);
  static final beanBottom = _parse(LogoGeometry.beanBottom);

  /// The thin arcs beside the bean, including their round tips.
  static final rimLeft = _withTips(LogoGeometry.rimLeft, 0);
  static final rimRight = _withTips(LogoGeometry.rimRight, 2);

  /// One path per letter, left to right.
  static final wordmark = [for (final d in LogoGeometry.wordmark) _parse(d)];
  static final tagline = [for (final d in LogoGeometry.tagline) _parse(d)];

  /// The bounds of a line of letters.
  static Rect lineBounds(List<Path> letters) => letters
      .skip(1)
      .fold(
        letters.first.getBounds(),
        (r, p) => r.expandToInclude(p.getBounds()),
      );

  static Path _withTips(String d, int firstTip) {
    var path = _parse(d);
    for (final tip in LogoGeometry.rimTips.sublist(firstTip, firstTip + 2)) {
      // A union, not addOval: an overlap of opposite windings would cut a hole.
      final dot = Path()
        ..addOval(
          Rect.fromCircle(center: tip, radius: LogoGeometry.rimTipRadius),
        );
      path = Path.combine(PathOperation.union, path, dot);
    }
    return path;
  }
}

final _command = RegExp(r'[A-Za-z]');
final _token = RegExp(r'[A-Za-z]|-?\d*\.?\d+');

/// Parses the absolute SVG path commands the logo uses: M L H V Q A Z.
Path _parse(String d) {
  final tokens = [for (final m in _token.allMatches(d)) m[0]!];
  final path = Path();
  var i = 0;
  var cmd = '';
  var x = 0.0, y = 0.0;
  double next() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (_command.hasMatch(tokens[i])) cmd = tokens[i++];
    switch (cmd) {
      case 'M':
        path.moveTo(x = next(), y = next());
        cmd = 'L'; // Further pairs after M are line-tos.
      case 'L':
        path.lineTo(x = next(), y = next());
      case 'H':
        path.lineTo(x = next(), y);
      case 'V':
        path.lineTo(x, y = next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), x = next(), y = next());
      case 'A':
        final rx = next(), ry = next(), rotation = next();
        final largeArc = next() != 0, clockwise = next() != 0;
        path.arcToPoint(
          Offset(x = next(), y = next()),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: largeArc,
          clockwise: clockwise,
        );
      case 'Z':
        path.close();
      default:
        throw FormatException('Unsupported path command "$cmd"', d);
    }
  }
  return path;
}
