import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/app.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/state/app_state.dart';
import 'package:robustamobile/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  required TokenStorage tokens,
  FakeApi? api,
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
          apiClientProvider.overrideWith((ref) => fakeClient(api, tokens)),
      ],
      child: const RobustaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed out: onboarding, then the phone screen', (tester) async {
    await pumpApp(tester, tokens: MemoryTokenStorage());

    expect(find.text('Coffee that keeps its own pace'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets(
    'phone screen rejects a too-short number without calling the API',
    (tester) async {
      final api = FakeApi();
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage(),
        api: api,
        prefs: {'onboarded': true},
      );

      await tester.enterText(find.byType(TextField), '12');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      expect(find.textContaining('country code'), findsOneWidget);
      expect(api.requests, isEmpty);
    },
  );

  testWidgets('signed in: home shows the branch and menu; + adds to the cart', (
    tester,
  ) async {
    final api = FakeApi();
    final tokens = MemoryTokenStorage()..write('tok');
    await pumpApp(tester, tokens: tokens, api: api, prefs: {'onboarded': true});

    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('Old Town'), findsOneWidget);
    expect(find.text('Flat White'), findsWidgets);

    // Scroll the drink list clear of the floating nav before tapping.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    expect(api.cartLines, {'flat-white': 1});
    expect(find.text('Added Flat White'), findsOneWidget);

    // The cart tab shows the priced line the server returned.
    await tester.tap(find.text('View cart'));
    await tester.pumpAndSettle();
    expect(find.text('Your order'), findsOneWidget);
    expect(find.text('Place order · \$4.75'), findsOneWidget);

    // Checkout: the ticket opens on its tracking screen.
    await tester.tap(find.text('Place order · \$4.75'));
    await tester.pumpAndSettle();
    expect(api.requests, contains('POST /orders'));
    expect(find.text('ORDER PLACED'), findsOneWidget);
    expect(find.text('Order #1271'), findsOneWidget);
    expect(find.text('We are making your drinks'), findsOneWidget);
    expect(api.cartLines, isEmpty);

    // The store marks it ready; the screen picks that up on its next poll (every 12 s).
    api.order!['status'] = 'ready';
    await tester.pump(const Duration(seconds: 13));
    await tester.pump();
    expect(find.text('Ready for pickup'), findsOneWidget);

    // Back on home, the in-flight ticket is one tap away.
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cart').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Order #1271 · Old Town'), findsOneWidget);

    // Leave so the tracking poll loop stops before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}
