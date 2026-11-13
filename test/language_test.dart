import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/core/i18n/app_lang.dart';
import 'package:robustamobile/core/i18n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';
import 'pump_app.dart';
import 'package:robustamobile/core/app_icons.dart';

/// docs/mobile-language.md: the chosen language rides on every request as
/// `Accept-Language`, and on this device's push token as `lang`.
void main() {
  testWidgets('requests and the push token carry the language', (tester) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true},
    );

    // The test phone is in English.
    expect(api.language, 'en');
    expect(api.pushDevice!['lang'], 'en');
  });

  testWidgets('switching the language in Profile applies at once and is kept', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true},
    );

    await tester.tap(find.byIcon(IconlyLight.profile));
    await tester.pumpAndSettle();
    // The settings sit low on Profile: scroll them clear of the nav bar.
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();
    api.requests.clear();
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();

    // The same device and token, sent again with the new language.
    expect(api.requests, ['PUT /push/token']);
    expect(api.pushDevice!['lang'], 'ru');
    expect(api.language, 'ru');
    expect(find.text('Русский'), findsOneWidget);
    // The app's own words switch too, on the screen that is already open.
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Профиль'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('language'), 'ru');

    // Labels the app owns follow along: categories and the currency.
    await tester.tap(find.byIcon(IconlyLight.home));
    await tester.pumpAndSettle();
    expect(find.text('Кофе'), findsWidgets);
    expect(find.textContaining('сум'), findsWidgets);
  });

  testWidgets('a language picked earlier wins over the phone\'s', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true, 'language': 'uz'},
    );

    expect(api.language, 'uz');
    expect(api.pushDevice!['lang'], 'uz');
    expect(find.text('Qahva'), findsWidgets);
  });

  for (final (lang, s) in [('ru', S(AppLang.ru)), ('uz', S(AppLang.uz))]) {
    testWidgets('a whole checkout reads and fits in $lang', (tester) async {
      final api = FakeApi();
      final tokens = MemoryTokenStorage()..write('guest-tok');
      await pumpApp(
        tester,
        tokens: tokens,
        api: api,
        prefs: {'onboarded': true, 'language': lang},
      );
      expect(find.text(s.tabHome), findsOneWidget);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.viewCart));
      await tester.pumpAndSettle();
      expect(find.text(s.yourOrder), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, s.nameHint),
        'Jamshid',
      );
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      await swipeToOrder(tester);
      expect(find.text(s.kickerPlaced), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 13));
    });
  }
}
