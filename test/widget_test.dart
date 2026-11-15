import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/features/home/branch_carousel.dart';
import 'package:robustamobile/core/api/token_storage.dart';

import 'fake_api.dart';
import 'pump_app.dart';
import 'package:robustamobile/core/app_icons.dart';

void main() {
  testWidgets('first launch: onboarding, then home as a guest, no sign-in', (
    tester,
  ) async {
    final api = FakeApi();
    final tokens = MemoryTokenStorage();
    await pumpApp(tester, tokens: tokens, api: api);

    // One call, no credentials, and the token is kept for the cart and orders.
    expect(api.requests, contains('POST /auth/guest'));
    expect(await tokens.read(), 'guest-tok');

    // The title rises word by word; it is read out as one sentence.
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      find.bySemanticsLabel('Coffee that keeps its own pace'),
      findsOneWidget,
    );
    semantics.dispose();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Send code'), findsNothing);
    expect(find.text('Flat White'), findsWidgets);
  });

  testWidgets('a stored guest token is reused, not replaced', (tester) async {
    final api = FakeApi();
    final tokens = MemoryTokenStorage()..write('guest-tok');
    await pumpApp(tester, tokens: tokens, api: api, prefs: {'onboarded': true});

    expect(api.requests, contains('GET /session'));
    expect(api.requests, isNot(contains('POST /auth/guest')));
    expect(find.text('Flat White'), findsWidgets);
  });

  testWidgets(
    'the profile tab offers sign-up; a too-short number never reaches the API',
    (tester) async {
      final api = FakeApi();
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage(),
        api: api,
        prefs: {'onboarded': true},
      );

      await tester.tap(find.byIcon(AppIcons.profile));
      await tester.pumpAndSettle();
      expect(find.text('Guest'), findsOneWidget);
      expect(find.text('Sign out'), findsNothing);
      expect(find.text('Your details'), findsNothing);

      await tester.tap(find.text('Sign up or sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in or sign up'), findsOneWidget);

      api.requests.clear();
      await tester.enterText(find.byType(TextField), '12');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      expect(find.textContaining('country code'), findsOneWidget);
      expect(api.requests, isEmpty);
    },
  );

  testWidgets(
    'debug builds prefill the OTP field with devCode, but Verify still requires a tap',
    (tester) async {
      final api = FakeApi();
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage(),
        api: api,
        prefs: {'onboarded': true},
      );

      await tester.tap(find.byIcon(AppIcons.profile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign up or sign in'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '+998 90 555 00 11');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();

      // devCode came back on the request and is prefilled, but nothing auto-verifies.
      expect(find.text('Check your texts'), findsOneWidget);
      expect(find.textContaining('Dev code'), findsOneWidget);
      expect(find.text(api.otpCode), findsOneWidget);
      expect(api.requests, isNot(contains('POST /auth/otp/verify')));

      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();

      expect(api.requests, contains('POST /auth/otp/verify'));
      expect(find.text('Mira Okonkwo'), findsOneWidget);
      // Sign out is at the foot of the profile.
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Sign out'), findsOneWidget);
    },
  );

  testWidgets(
    'a fresh sign-up must give a name and date of birth before it can shop',
    (tester) async {
      final api = FakeApi()..freshSignUp = true;
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage(),
        api: api,
        prefs: {'onboarded': true},
      );

      await tester.tap(find.byIcon(AppIcons.profile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign up or sign in'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '+998 90 555 00 11');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();

      // profileComplete is false: routed straight to the profile screen, not the app.
      expect(find.text('Make it yours'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Your name needs 2 to 80 characters.'), findsOneWidget);
      expect(api.requests, isNot(contains('PUT /me/profile')));

      await tester.enterText(find.byType(TextField), 'Jamshid Tashkentov');
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Add your date of birth.'), findsOneWidget);
      expect(api.requests, isNot(contains('PUT /me/profile')));

      // Pick a date: the picker opens on a valid past date, so OK alone confirms it.
      await tester.tap(find.byIcon(AppIcons.calendar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(api.requests, contains('PUT /me/profile'));
      // Complete now: back on the app, still on the profile tab picked earlier.
      expect(find.text('Make it yours'), findsNothing);
      expect(find.text('Jamshid Tashkentov'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Sign out'), findsOneWidget);
    },
  );

  testWidgets('guest checkout asks for a name and sends it with the order', (
    tester,
  ) async {
    final api = FakeApi();
    final tokens = MemoryTokenStorage()..write('guest-tok');
    await pumpApp(tester, tokens: tokens, api: api, prefs: {'onboarded': true});

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View cart'));
    await tester.pumpAndSettle();

    // No name yet: stopped on the device, nothing is sent.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await swipeToOrder(tester);
    expect(find.text('Your name needs 2 to 80 characters.'), findsOneWidget);
    expect(api.requests, isNot(contains('POST /orders')));

    await tester.enterText(
      find.widgetWithText(TextField, 'Jamshid'),
      'Jamshid',
    );
    await tester.enterText(
      find.widgetWithText(TextField, '+998 90 123 45 67'),
      '+998 90 555 00 11',
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await swipeToOrder(tester);

    expect(api.orderBody, {'name': 'Jamshid', 'phone': '+998 90 555 00 11'});
    expect(find.text('ORDER PLACED'), findsOneWidget);
    expect(find.text('Sign up to earn points'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });

  testWidgets('tapping a card flies its cup into the detail page', (
    tester,
  ) async {
    final tokens = MemoryTokenStorage()..write('tok');
    await pumpApp(
      tester,
      tokens: tokens,
      api: FakeApi(),
      prefs: {'onboarded': true},
    );

    // The top pick's card, away from its heart and + buttons (below the branch cards).
    final pick = find.byWidgetPredicate(
      (w) => w is Hero && '${w.tag}'.startsWith('pick-'),
    );
    await tester.ensureVisible(pick.first);
    await tester.pumpAndSettle();
    await tester.tap(pick.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-flight, the cup rides in the overlay between the two pages.
    expect(find.byType(Hero), findsWidgets);
    await tester.pumpAndSettle();

    expect(find.text("Add to order · 25\u00A0000\u00A0so'm"), findsOneWidget);
  });

  testWidgets('signed in: home shows the branch and menu; + adds to the cart', (
    tester,
  ) async {
    final api = FakeApi();
    final tokens = MemoryTokenStorage()..write('tok');
    await pumpApp(tester, tokens: tokens, api: api, prefs: {'onboarded': true});

    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('Flat White'), findsWidgets);
    // Nothing in the cart yet, so no branch is picked: Old Town shows only
    // among the branch cards, not as the order's branch.
    expect(find.text('Old Town'), findsOneWidget);
    expect(find.text('Your pickup'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(BranchCarousel),
        matching: find.text('Old Town'),
      ),
      findsOneWidget,
    );

    // Scroll the drink list clear of the branch cards and the floating nav before tapping.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.add).first);
    await tester.pumpAndSettle();

    expect(api.cartLines, {'flat-white': 1});
    expect(find.text('Added Flat White'), findsOneWidget);
    // With only one branch, it is chosen automatically once the cart has an item (the branch
    // card scrolled off screen to reach "+" above, so this is checked on the cart tab instead).
    expect(api.requests, contains('PUT /cart/branch'));

    // The cart tab shows the priced line the server returned, and the branch it auto-picked.
    await tester.tap(find.text('View cart'));
    await tester.pumpAndSettle();
    expect(find.text('Your order'), findsOneWidget);
    expect(find.text('Prepared at Old Town'), findsOneWidget);
    expect(placeOrderSwipe, findsOneWidget);

    // Checkout: the ticket opens on its tracking screen.
    await swipeToOrder(tester);
    expect(api.requests, contains('POST /orders'));
    // A customer sends nothing extra and is not asked to sign up.
    expect(api.orderBody, isEmpty);
    expect(find.text('Sign up to earn points'), findsNothing);
    expect(find.text('ORDER PLACED'), findsOneWidget);
    expect(find.text('Order #1271'), findsOneWidget);
    // Offered to the café first: nothing is being made until it accepts.
    expect(
      find.text('Waiting for the café to accept your order…'),
      findsOneWidget,
    );
    expect(api.cartLines, isEmpty);

    // Staff accept; the waiting screen picks that up on its next poll (every 5 s).
    api.accept();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed — being prepared'), findsOneWidget);
    expect(find.text('ACCEPTED'), findsOneWidget);

    // The store marks it ready; the screen picks that up on its next poll (every 12 s).
    api.order!['status'] = 'ready';
    await tester.pump(const Duration(seconds: 13));
    await tester.pump();
    expect(find.text('Ready for pickup'), findsOneWidget);

    // Back on home, the in-flight ticket is one tap away.
    await tester.tap(find.byIcon(AppIcons.backArrow));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cart').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-0')));
    await tester.pumpAndSettle();
    // Scroll back to the top: the branch card collapsed when the cart emptied on checkout,
    // which shortened the page and left the earlier scroll position past its new end.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('Order #1271 · Old Town'), findsOneWidget);

    // Leave so the tracking poll loop stops before the test ends.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}
