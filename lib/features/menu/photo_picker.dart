import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../widgets/common.dart';

/// Asks camera or gallery, then returns the photo as a JPEG small enough for
/// the server's 2 MB limit (robusta-web/server/src/lib/upload.ts): at most
/// 1600 px on its long side, quality 85. Null when the person backs out.
Future<File?> pickMenuPhoto(BuildContext context) async {
  final s = S.of(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(AppIcons.camera),
            title: Text(s.takePhoto),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(AppIcons.image),
            title: Text(s.fromGallery),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return picked == null ? null : File(picked.path);
  } catch (_) {
    // Permission refused, or no camera (a simulator).
    if (context.mounted) showSnack(context, s.cameraUnavailable, error: true);
    return null;
  }
}
