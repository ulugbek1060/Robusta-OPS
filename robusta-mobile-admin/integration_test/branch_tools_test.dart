// Visits the screens that bring the app level with the web staff panel — the
// menu editor, the shelf's tabs, history filters — pausing on each so
// screenshots can be taken from outside (`xcrun simctl io booted screenshot`).
// Needs a seeded scratch server and a manager's login (the reports are
// managers-only):
//
//   flutter test integration_test/branch_tools_test.dart -d <simulator> \
//     --dart-define=API_BASE_URL=http://localhost:4100/api \
//     --dart-define=TEST_PHONE=998901112201 --dart-define=TEST_PASSWORD=parol123
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:robusta_mobile_admin/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

const _phone = String.fromEnvironment('TEST_PHONE');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _pause = int.fromEnvironment('PAUSE_SEC', defaultValue: 3);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int seconds = 2]) async {
    for (var i = 0; i < seconds * 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 2);
    debugPrint('SCREEN $name');
    await settle(t, _pause);
  }

  testWidgets('branch tools', (t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', 'en');
    await prefs.remove('theme_mode');
    app.main();
    await settle(t, 2);
    bool none(Type type) => find.byType(type).evaluate().isEmpty;
    for (var i = 0; i < 30 && none(TextField) && none(NavigationBar); i++) {
      await settle(t, 1);
    }
    if (none(NavigationBar)) {
      await t.enterText(find.byType(TextField).at(0), _phone);
      await t.enterText(find.byType(TextField).at(1), _password);
      await t.tap(find.byType(FilledButton));
    }
    for (var i = 0; i < 30 && none(NavigationBar); i++) {
      await settle(t, 1);
    }
    expect(find.byType(NavigationBar), findsOneWidget);

    // History, with the channel and date filters.
    await t.tap(find.byType(NavigationDestination).at(1));
    await settle(t, 2);
    await t.tap(find.widgetWithText(ChoiceChip, 'Counter'));
    await settle(t, 1);
    await t.tap(find.widgetWithText(ChoiceChip, '7 days'));
    await shot(t, 'history-filtered');

    // Menu: the new-item button, then the editor.
    await t.tap(find.byType(NavigationDestination).at(2));
    await shot(t, 'menu');
    await t.tap(find.text('New menu item'));
    await settle(t, 1);
    await shot(t, 'editor');
    await t.enterText(find.byType(TextField).at(0), 'Walkthrough cortado');
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await shot(t, 'editor-sizes');
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(t, 'editor-detail');
    await t.pageBack();
    await settle(t, 1);

    // The shelf's four tabs.
    await t.tap(find.byType(NavigationDestination).at(4));
    await settle(t, 1);
    await t.tap(find.text('Shelf'));
    await settle(t, 2);
    await shot(t, 'shelf');
    for (final (tab, name) in [
      ('History', 'shelf-history'),
      ('Turnover', 'shelf-turnover'),
      ('Statistics', 'shelf-stats'),
    ]) {
      await t.tap(find.widgetWithText(Tab, tab));
      await settle(t, 2);
      await shot(t, name);
    }
    await t.drag(find.byType(ListView).last, const Offset(0, -1200));
    await shot(t, 'shelf-stats-lists');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
