// "Remember me" end to end on a device. Same defines as walkthrough_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:robusta_mobile_admin/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

const _phone = String.fromEnvironment('TEST_PHONE');
const _password = String.fromEnvironment('TEST_PASSWORD');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester t, Finder f) async {
    for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(f, findsWidgets);
  }

  testWidgets('unticked: signed in now, nothing kept on the phone', (t) async {
    const storage = FlutterSecureStorage();
    await storage.deleteAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.setString('language', 'en');

    app.main();
    await waitFor(t, find.text('Remember me'));
    // On by default.
    expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    debugPrint('SCREEN login');
    await t.pump(const Duration(seconds: 3));
    await Future<void>.delayed(const Duration(seconds: 3));

    await t.tap(find.text('Remember me'));
    await t.pump();
    expect(t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);
    await t.enterText(find.byType(TextField).at(0), _phone);
    await t.enterText(find.byType(TextField).at(1), _password);
    await t.tap(find.byType(FilledButton));
    await waitFor(t, find.byType(NavigationBar));

    // Signed in, but nothing that would survive closing the app.
    expect(await storage.read(key: 'staff_cookie'), isNull);
    expect(prefs.getBool('remember_me'), isFalse);
    expect(prefs.getString('remembered_phone'), isNull);
  });
}
