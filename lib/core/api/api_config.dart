abstract final class ApiConfig {
  /// Every build talks to the live server. To use a local one instead, run with
  /// `--dart-define=API_BASE_URL=http://10.0.2.2:4100/api` (Android emulator;
  /// the iOS simulator can use `localhost`, a phone the Mac's LAN IP).
  ///
  /// This is the API root, not `/api/app`: the admin app uses `/staff-auth`
  /// and `/admin`, the same routes as the web staff panel.
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl =>
      _override.isNotEmpty ? _override : 'https://robusta.uz/api';

  /// Menu `imageUrl`s are server paths like `/uploads/abc.jpg`; `""` is no photo.
  static String? resolveImage(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    return Uri.parse(baseUrl).replace(path: path, query: '').toString();
  }
}
