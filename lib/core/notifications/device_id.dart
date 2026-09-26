import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

const _key = 'device_id';

/// Names this phone to the server, which keeps one FCM token per device id.
///
/// Random, and kept for as long as the app is installed: nothing about the
/// hardware goes into it (the Android id and friends are guessable and follow
/// the user across reinstalls), and a reinstall simply looks like a new device.
/// 32 hex characters fit the server's `[A-Za-z0-9._:-]{8,200}`.
String deviceId(SharedPreferences prefs) {
  final stored = prefs.getString(_key);
  if (stored != null) return stored;

  final random = Random.secure();
  final id = String.fromCharCodes(
    List.generate(32, (_) => '0123456789abcdef'.codeUnitAt(random.nextInt(16))),
  );
  // Not awaited: the value is in the in-memory cache already, so the next call
  // in this run returns the same id even if the write is still on its way.
  prefs.setString(_key, id);
  return id;
}
