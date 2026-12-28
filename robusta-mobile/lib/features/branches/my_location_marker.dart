import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The "you are here" blue. Not a brand colour on purpose: it is what maps use,
/// and it can't be mistaken for a branch pin.
const Color myLocationColor = Color(0xFF2F7CF6);

/// The customer's own spot on the branches map: a blue dot in a white ring, as
/// PNG bytes with [devicePixelRatio] pixels per logical pixel. The spot is the
/// bitmap's centre.
Future<Uint8List> paintMyLocationMarker(double devicePixelRatio) async {
  const size = 32.0;
  const center = Offset(size / 2, size / 2);
  const ring = 11.0, dot = 7.5;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(devicePixelRatio);
  canvas.drawCircle(
    center.translate(0, 1),
    ring,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );
  canvas.drawCircle(center, ring, Paint()..color = Colors.white);
  canvas.drawCircle(center, dot, Paint()..color = myLocationColor);
  final px = (size * devicePixelRatio).ceil();
  final image = await recorder.endRecording().toImage(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
