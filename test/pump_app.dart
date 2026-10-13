import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/app.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/state/app_state.dart';
import 'package:robustamobile/state/language_state.dart';
import 'package:robustamobile/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';
import 'fake_push.dart';

/// Boots the whole app against [api] on a phone-sized surface.
Future<void> pumpApp(
  WidgetTester tester, {
  required TokenStorage tokens,
  FakeApi? api,
  FakeNotificationService? push,
  Map<String, Object> prefs = const {},
}) async {
  // A phone-sized surface so nothing overflows.
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(sp),
        tokenStorageProvider.overrideWithValue(tokens),
        if (api != null)
          apiClientProvider.overrideWith(
            (ref) => fakeClient(
              api,
              tokens,
              language: () => ref.read(languageProvider).code,
            ),
          ),
        // Always replaced: the real one needs Firebase and the notification plugin.
        notificationServiceProvider.overrideWithValue(
          push ?? FakeNotificationService(),
        ),
      ],
      child: const RobustaApp(),
    ),
  );
  await tester.pumpAndSettle();
}
