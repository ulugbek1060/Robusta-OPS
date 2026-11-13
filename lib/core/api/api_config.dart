class ApiConfig {
  /// Every build talks to the live server. To use a local one instead, run
  /// with `--dart-define=API_BASE_URL=http://localhost:4100/api/app`
  /// (Android emulator: `10.0.2.2`; a phone: the Mac's LAN IP).
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl =>
      _override.isNotEmpty ? _override : 'https://robusta.uz/api/app';

  /// `imageUrl` values are server paths such as `/uploads/abc.jpg`; `""` means no photo.
  /// Resolved against the server origin (assumption: uploads are not under `/api/app`).
  static String? resolveImage(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    final base = Uri.parse(baseUrl);
    return base.replace(path: path, query: '').toString();
  }
}
