import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kReleaseMode;

class ApiConfig {
  /// Override with `--dart-define=API_BASE_URL=http://host:4100/api/app`
  /// (needed on a physical phone: use the Mac's LAN IP).
  static const _override = String.fromEnvironment('API_BASE_URL');

  static const _prod = 'https://robusta.uz/api/app';

  /// Debug/profile builds talk to the local robusta-crm server (PORT=4100).
  /// Android emulator reaches the Mac via 10.0.2.2; iOS simulator via localhost.
  static String get _local =>
      'http://${Platform.isAndroid ? '10.0.2.2' : 'localhost'}:4100/api/app';

  static String get baseUrl {
    if (_override.isNotEmpty) return _override;
    return kReleaseMode ? _prod : _local;
  }

  /// `imageUrl` values are server paths such as `/uploads/abc.jpg`; `""` means no photo.
  /// Resolved against the server origin (assumption: uploads are not under `/api/app`).
  static String? resolveImage(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    final base = Uri.parse(baseUrl);
    return base.replace(path: path, query: '').toString();
  }
}
