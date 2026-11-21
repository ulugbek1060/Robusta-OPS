import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/core/app_icons.dart';
import 'package:robustamobile/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';
import 'pump_app.dart';

void main() {
  tearDown(() => AppColors.current = AppPalette.light);

  testWidgets('a saved dark theme applies from launch', (tester) async {
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: FakeApi(),
      prefs: {'onboarded': true, 'theme_mode': 'dark'},
    );

    expect(AppColors.isDark, isTrue);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(
      Theme.of(tester.element(find.byWidget(scaffold))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('picking Dark in Profile switches at once and is kept', (
    tester,
  ) async {
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: FakeApi(),
      prefs: {'onboarded': true},
    );
    // The test phone is light.
    expect(AppColors.isDark, isFalse);

    await tester.tap(find.byIcon(AppIcons.profile));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(AppColors.isDark, isTrue);
    // The open screen repaints: the row's subtitle shows the new choice.
    expect(find.text('Dark'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('theme_mode'), 'dark');

    // And back, without leaving the screen.
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(AppColors.isDark, isFalse);
    expect(tester.takeException(), isNull);
  });
}
