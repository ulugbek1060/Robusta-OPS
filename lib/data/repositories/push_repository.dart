import '../../core/api/api_client.dart';

/// `PUT`/`DELETE /push/token` from docs/mobile-push-notifications.md. The server keeps
/// one FCM token per device id and attaches it to whoever's bearer token sent it.
class PushRepository {
  PushRepository(this._api);

  final ApiClient _api;

  /// Saves this device's token for the current token holder (guest or customer).
  /// Repeating the same values is harmless. `400` means a malformed device id,
  /// token or platform; `401` that the bearer token is gone.
  ///
  /// [lang] (`uz`, `ru` or `en`) is the language of this device's order pushes
  /// (docs/mobile-language.md); calling again with a new one only changes this device.
  Future<void> register({
    required String deviceId,
    required String token,
    required String platform,
    required String lang,
  }) => _api.put(
    '/push/token',
    body: {
      'deviceId': deviceId,
      'token': token,
      'platform': platform,
      'lang': lang,
    },
  );

  /// Stops notifications to this device. Logout and account deletion already clear
  /// the account's devices, so this is only for the in-app switch.
  Future<void> unregister(String deviceId) =>
      _api.delete('/push/token', body: {'deviceId': deviceId});
}
