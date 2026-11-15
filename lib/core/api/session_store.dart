import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The staff session is the same signed cookie the web panel uses
/// (`robusta_staff`, set by `POST /staff-auth/login`). A phone has no cookie
/// jar, so the app keeps the cookie's value here and sends it back by hand.
abstract class SessionStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();

  /// "Remember me". When false, the session is kept in memory only: closing
  /// the app signs the worker out, and nothing is left on the device. Set it
  /// before signing in, since the sign-in response is what writes the cookie.
  Future<void> setPersistent(bool persistent);
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'staff_cookie';
  final FlutterSecureStorage _storage;

  // Cached: every request reads it, and the keychain is slow.
  String? _cached;
  bool _loaded = false;
  bool _persistent = true;

  @override
  Future<void> setPersistent(bool persistent) async {
    _persistent = persistent;
    // Switching it off forgets any session saved by an earlier sign-in.
    if (!persistent) await _storage.delete(key: _key);
  }

  @override
  Future<String?> read() async {
    if (_loaded) return _cached;
    _cached = await _storage.read(key: _key);
    _loaded = true;
    return _cached;
  }

  @override
  Future<void> write(String value) async {
    _cached = value;
    _loaded = true;
    if (_persistent) await _storage.write(key: _key, value: value);
  }

  @override
  Future<void> clear() async {
    _cached = null;
    _loaded = true;
    await _storage.delete(key: _key);
  }
}

class MemorySessionStore implements SessionStore {
  String? _value;

  @override
  Future<void> setPersistent(bool persistent) async {}

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;

  @override
  Future<void> clear() async => _value = null;
}
