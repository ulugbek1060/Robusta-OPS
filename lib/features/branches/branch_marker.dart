import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/api/api_config.dart';
import '../../data/models/menu.dart';
import '../../theme/app_theme.dart';

/// A branch's map pin: its round logo (or first letter) in a coloured ring,
/// with a small arrow under the circle whose tip sits exactly on the branch.
///
/// Drawn once per branch and look (selected or not) and cached, since the
/// logo has to be downloaded and painted into a bitmap for the map.
class BranchMarkerFactory {
  BranchMarkerFactory(this.devicePixelRatio);

  final double devicePixelRatio;
  final _cache = <String, BitmapDescriptor>{};

  /// Logical sizes of the pin.
  static const double _avatar = 52; // outer circle
  static const double _ring = 3.5; // coloured ring around the logo
  static const double _arrowW = 16;
  static const double _arrowH = 10;
  static const double _shadow = 6; // room for the shadow on each side

  /// Where the arrow's tip sits in the bitmap, as a fraction (for `anchor`).
  static const Offset anchor = Offset(
    0.5,
    (_shadow + _avatar + _arrowH) / (_shadow + _avatar + _arrowH + _shadow),
  );

  Future<BitmapDescriptor> forBranch(
    Branch branch, {
    bool selected = false,
  }) async {
    final key = '${branch.id}|${branch.logoUrl}|${branch.isOpen}|$selected';
    final hit = _cache[key];
    if (hit != null) return hit;
    final logo = await _loadLogo(branch);
    final bytes = await _paint(branch, logo, selected: selected);
    final icon = BitmapDescriptor.bytes(
      bytes,
      imagePixelRatio: devicePixelRatio / (selected ? 1.2 : 1.0),
    );
    return _cache[key] = icon;
  }

  /// The logo as a decoded image, or `null` (no logo, or it failed to load).
  Future<ui.Image?> _loadLogo(Branch branch) async {
    final url = ApiConfig.resolveImage(branch.logoUrl);
    if (url == null) return null;
    final done = Completer<ui.Image?>();
    final stream = NetworkImage(
      url,
    ).resolve(ImageConfiguration(devicePixelRatio: devicePixelRatio));
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!done.isCompleted) done.complete(info.image.clone());
        stream.removeListener(listener);
      },
      onError: (_, _) {
        if (!done.isCompleted) done.complete(null);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return done.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () {
        stream.removeListener(listener);
        return null;
      },
    );
  }

  Future<Uint8List> _paint(
    Branch branch,
    ui.Image? logo, {
    required bool selected,
  }) async {
    final dpr = devicePixelRatio;
    const w = _avatar + _shadow * 2;
    const h = _shadow + _avatar + _arrowH + _shadow;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(dpr);

    final ringColor = selected
        ? AppColors.terracotta
        : (branch.isOpen ? AppColors.green : AppColors.muted);
    const center = Offset(w / 2, _shadow + _avatar / 2);
    const r = _avatar / 2;

    // The pin's outline: the circle plus the arrow under it, as one shape so
    // the shadow and the ring colour flow round both.
    const tip = Offset(w / 2, _shadow + _avatar + _arrowH);
    // The arrow's sides meet the circle where it is _arrowW wide.
    final halfAngle = math.asin((_arrowW / 2) / r);
    final pin = Path()
      ..addOval(Rect.fromCircle(center: center, radius: r))
      ..addPath(
        Path()
          ..moveTo(
            center.dx - _arrowW / 2,
            center.dy + r * math.cos(halfAngle) - 1,
          )
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(
            center.dx + _arrowW / 2,
            center.dy + r * math.cos(halfAngle) - 1,
          )
          ..close(),
        Offset.zero,
      );

    canvas.drawShadow(pin, AppColors.forest.withValues(alpha: 0.5), 3, false);
    canvas.drawPath(pin, Paint()..color = ringColor);

    // The logo (or letter) inside the ring, with a thin white edge.
    const inner = r - _ring;
    canvas.drawCircle(center, inner, Paint()..color = Colors.white);
    const face = inner - 1.5;
    final faceRect = Rect.fromCircle(center: center, radius: face);
    canvas.save();
    canvas.clipPath(Path()..addOval(faceRect));
    if (logo != null) {
      paintImage(
        canvas: canvas,
        rect: faceRect,
        image: logo,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
      if (!branch.isOpen && !selected) {
        // A closed branch's logo is washed out.
        canvas.drawRect(
          faceRect,
          Paint()..color = Colors.white.withValues(alpha: 0.45),
        );
      }
    } else {
      canvas.drawRect(
        faceRect,
        Paint()..color = branch.isOpen ? AppColors.green : AppColors.muted,
      );
      final name = branch.name.trim();
      final letter = name.isEmpty ? '·' : name.characters.first.toUpperCase();
      final tp = TextPainter(
        text: TextSpan(
          text: letter,
          style: display(face * 0.95, color: Colors.white),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.restore();

    final image = await recorder.endRecording().toImage(
      (w * dpr).ceil(),
      (h * dpr).ceil(),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    logo?.dispose();
    return data!.buffer.asUint8List();
  }
}
