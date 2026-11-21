// Signs in and visits every screen, pausing on each so screenshots can be
// taken from outside (`xcrun simctl io booted screenshot`). Needs a seeded
// scratch server:
//
//   flutter test integration_test -d <simulator> \
//     --dart-define=API_BASE_URL=http://localhost:4100/api \
//     --dart-define=TEST_PHONE=998901112201 --dart-define=TEST_PASSWORD=parol123
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:robusta_mobile_admin/core/app_icons.dart';
import 'package:robusta_mobile_admin/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

const _phone = String.fromEnvironment('TEST_PHONE');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _pause = int.fromEnvironment('PAUSE_SEC', defaultValue: 4);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester t, String name) async {
    await t
        .pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        )
        .catchError((_) => 0);
    debugPrint('SCREEN $name');
    // Real time passes while frames keep pumping (timers, the live stream).
    for (var i = 0; i < _pause * 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  testWidgets('walkthrough', (t) async {
    // The checks below read English labels; the theme follows the device.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', 'en');
    await prefs.remove('theme_mode');
    app.main();
    await t.pump(const Duration(seconds: 2));
    // A session kept from an earlier run opens the branch directly.
    bool none(Type type) => find.byType(type).evaluate().isEmpty;
    for (var i = 0; i < 30 && none(TextField) && none(NavigationBar); i++) {
      await t.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (none(NavigationBar)) {
      await t.enterText(find.byType(TextField).at(0), _phone);
      await t.enterText(find.byType(TextField).at(1), _password);
      await t.tap(find.byType(FilledButton));
    }
    for (
      var i = 0;
      i < 50 && find.byType(NavigationBar).evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(find.byType(NavigationBar), findsOneWidget);
    await shot(t, 'live');

    Future<void> tab(int i, String name) async {
      await t.tap(find.byType(NavigationDestination).at(i));
      await shot(t, name);
    }

    await tab(1, 'history');
    await tab(2, 'menu');
    await tab(3, 'customers');
    await tab(4, 'more');
    await t.tap(find.byType(ListTile).at(0));
    await shot(t, 'analytics');
    await t.tap(find.byType(BackButton).last);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(ListTile).at(1));
    await shot(t, 'loyalty');
    await t.tap(find.byType(BackButton).last);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(ListTile).at(2));
    await shot(t, 'store');
    await t.tap(find.byType(BackButton).last);
    await t.pump(const Duration(seconds: 1));
    await tab(0, 'live-again');
    await t.tap(find.byType(FloatingActionButton));
    await shot(t, 'counter');
    await t.tap(find.byIcon(AppIcons.plusBold).first);
    await t.tap(find.byIcon(AppIcons.plusBold).first);
    await t.pump();
    expect(find.text('Items: 2'), findsOneWidget);
    await shot(t, 'counter-filled');
    await t.tap(find.byType(BackButton).last);
    // Waits here for an app order placed from outside; the alert lays over.
    await shot(t, 'pending-wait');
    await shot(t, 'pending');
    expect(find.text('Accept order'), findsOneWidget);
    await t.tap(find.text('Accept order'));
    for (
      var i = 0;
      i < 30 && find.text('Accept order').evaluate().isNotEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(find.text('Accept order'), findsNothing);
    await shot(t, 'accepted');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
