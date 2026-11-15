import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robusta_mobile_admin/core/api/session_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('remember me: the session survives a restart', () async {
    final store = SecureSessionStore();
    await store.setPersistent(true);
    await store.write('token-a');
    // A fresh instance is what the app sees after being closed and reopened.
    expect(await SecureSessionStore().read(), 'token-a');
  });

  test('not remembered: usable now, gone after a restart', () async {
    final store = SecureSessionStore();
    await store.setPersistent(false);
    await store.write('token-b');
    expect(await store.read(), 'token-b');
    expect(await SecureSessionStore().read(), isNull);
  });

  test('turning it off forgets a session saved earlier', () async {
    await SecureSessionStore().write('old');
    final store = SecureSessionStore();
    await store.setPersistent(false);
    expect(await SecureSessionStore().read(), isNull);
  });
}
