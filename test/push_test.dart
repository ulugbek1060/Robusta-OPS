import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/core/notifications/order_push.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';
import 'fake_push.dart';
import 'pump_app.dart';
import 'package:robustamobile/core/app_icons.dart';

/// docs/mobile-push-notifications.md: registering this device, and what an
/// "order ready" push does when it arrives or is tapped.
void main() {
  const readyPush = OrderPush(
    orderId: '1271',
    status: 'ready',
    branchId: 'old-town',
    title: 'Your order is ready',
    body: 'Order #1271 is ready for pickup at Old Town.',
  );

  /// Walks a signed-in shopper through checkout, ending on the new order's screen.
  Future<void> placeAnOrder(WidgetTester tester) async {
    // Start from the home tab; the nav shows the outlined icon when it is not the
    // one open, which after an earlier checkout is the cart.
    final home = find.byIcon(IconlyLight.home);
    if (home.evaluate().isNotEmpty) {
      await tester.tap(home);
      await tester.pumpAndSettle();
    }
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View cart'));
    await tester.pumpAndSettle();
    await swipeToOrder(tester);
  }

  /// Leaves the order screen so its 12 s poll stops before the test ends.
  Future<void> stopPolling(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  }

  testWidgets('the device registers as soon as there is a guest token', (
    tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    expect(push.started, isTrue);
    // A guest gets pushes too, so registration waits for the guest token only.
    expect(api.requests.indexOf('POST /auth/guest'), isNonNegative);
    expect(api.pushDevice, isNotNull);
    expect(api.pushDevice!['token'], 'fcm-tok');
    expect(api.pushDevice!['platform'], 'android');

    // The device id is random, kept for as long as the app is installed, and
    // nothing about the hardware: 32 hex characters.
    final deviceId = api.pushDevice!['deviceId'] as String;
    expect(deviceId, matches(RegExp(r'^[0-9a-f]{32}$')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('device_id'), deviceId);
  });

  testWidgets('a device id already on the phone is reused, not replaced', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true, 'device_id': 'kept-device-id'},
    );

    expect(api.pushDevice!['deviceId'], 'kept-device-id');
  });

  testWidgets('without OS permission there is no token and no registration', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      push: FakeNotificationService(granted: false),
      prefs: {'onboarded': true},
    );

    expect(api.requests, isNot(contains('PUT /push/token')));
    expect(api.pushDevice, isNull);
  });

  testWidgets('a rotated FCM token is sent straight to the server', (
    tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );
    expect(api.pushDevice!['token'], 'fcm-tok');

    push.rotateToken('fcm-tok-2');
    await tester.pumpAndSettle();

    expect(api.pushDevice!['token'], 'fcm-tok-2');
    expect(api.pushDevice!['deviceId'], isNotNull);
  });

  testWidgets('signing in registers the device again, for the account', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true},
    );
    // Once for the guest token the app started with.
    expect(api.requests.where((r) => r == 'PUT /push/token'), hasLength(1));

    await tester.tap(find.byIcon(IconlyLight.profile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign up or sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+998 90 555 00 11');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    // And again on the customer token, so the push follows the account.
    expect(api.requests.where((r) => r == 'PUT /push/token'), hasLength(2));
    expect(api.pushDevice!['token'], 'fcm-tok');
  });

  testWidgets('a push about the order on screen refreshes it, quietly', (
    tester,
  ) async {
    final api = FakeApi()..seedOrder();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    await tester.tap(find.text('Order #1271 · Old Town'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed — being prepared'), findsOneWidget);

    // The barista marked it ready. pumpAndSettle does not reach the 12 s poll,
    // so the new status can only have come from the push.
    api.order!['status'] = 'ready';
    push.arrive(readyPush);
    await tester.pumpAndSettle();

    expect(find.text('Ready for pickup'), findsOneWidget);
    // Nothing to notify over a screen that is already showing the news.
    expect(push.shown, isEmpty);

    await stopPolling(tester);
  });

  testWidgets('a push for an order nobody is looking at is shown instead', (
    tester,
  ) async {
    final api = FakeApi()..seedOrder();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    push.arrive(readyPush);
    await tester.pumpAndSettle();

    expect(push.shown, hasLength(1));
    expect(push.shown.single.orderId, '1271');
    // Tagged so a second push about this order replaces the first.
    expect(push.shown.single.tag, 'order-1271');
  });

  testWidgets('tapping a push opens that order', (tester) async {
    final api = FakeApi()..seedOrder();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    push.tap(readyPush);
    await tester.pumpAndSettle();

    // Opened from GET /orders/:id, not from the push's own `status`.
    expect(api.requests, contains('GET /orders/1271'));
    expect(find.text('Order #1271'), findsOneWidget);
    expect(find.text('Confirmed — being prepared'), findsOneWidget);

    await stopPolling(tester);
  });

  testWidgets('a tap waits for the shell when the app is not ready for it', (
    tester,
  ) async {
    // Stands in for the cold start a tap causes: the order cannot be opened while
    // the app is still deciding where the user belongs.
    final api = FakeApi()
      ..freshSignUp = true
      ..seedOrder();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    await tester.tap(find.byIcon(IconlyLight.profile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign up or sign in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+998 90 555 00 11');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Make it yours'), findsOneWidget);

    push.tap(readyPush);
    await tester.pumpAndSettle();
    // The profile still has to be filled in: the order is held, not opened.
    expect(find.text('Make it yours'), findsOneWidget);
    expect(find.text('Order #1271'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Jamshid Tashkentov');
    await tester.tap(find.byIcon(IconlyLight.calendar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // The shell is the first place that can open it, so it does.
    expect(find.text('Order #1271'), findsOneWidget);

    await stopPolling(tester);
  });

  testWidgets('a push for an order that is not ours lands on the history', (
    tester,
  ) async {
    final api = FakeApi()..seedOrder();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    // 404: someone signed out between the push and the tap.
    push.tap(const OrderPush(orderId: '9999'));
    await tester.pumpAndSettle();

    expect(find.text('Order history'), findsOneWidget);
    expect(find.text('Order #9999'), findsNothing);
  });

  testWidgets('the first order is where the app asks for permission', (
    tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService(granted: false);
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );
    expect(api.pushDevice, isNull);

    await placeAnOrder(tester);
    expect(find.text('Get notified about your order?'), findsOneWidget);

    await tester.tap(find.text('Notify me'));
    await tester.pumpAndSettle();

    expect(push.permissionRequests, 1);
    // Permission granted, so the token finally exists and reaches the server.
    expect(api.pushDevice!['token'], 'fcm-tok');
    expect(find.text('ORDER PLACED'), findsOneWidget);

    await stopPolling(tester);
  });

  testWidgets('"Not now" is remembered: the OS dialog is never spent', (
    tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService(granted: false);
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    await placeAnOrder(tester);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(push.permissionRequests, 0);
    expect(api.pushDevice, isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('push_permission_asked'), isTrue);

    // Back for a second order: no second prompt.
    await tester.tap(find.byIcon(IconlyLight.arrow_left));
    await tester.pumpAndSettle();
    await placeAnOrder(tester);
    expect(find.text('Get notified about your order?'), findsNothing);

    await stopPolling(tester);
  });

  testWidgets('the profile switch stops and restarts pushes to this device', (
    tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );
    expect(api.pushDevice, isNotNull);

    await tester.tap(find.byIcon(IconlyLight.profile));
    await tester.pumpAndSettle();
    // The settings sit low on Profile: scroll them clear of the nav bar.
    await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(api.requests, contains('DELETE /push/token'));
    expect(api.pushDevice, isNull);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    // And a push that arrives anyway is not shown while the switch is off.
    push.arrive(readyPush);
    await tester.pumpAndSettle();
    expect(push.shown, isEmpty);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(api.pushDevice!['token'], 'fcm-tok');
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('a switch left off survives a restart, and skips registering', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage(),
      api: api,
      prefs: {'onboarded': true, 'push_enabled': false},
    );

    expect(api.requests, isNot(contains('PUT /push/token')));
    expect(api.pushDevice, isNull);
  });
}
