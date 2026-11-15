import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/core/notifications/order_push.dart';

import 'fake_api.dart';
import 'fake_push.dart';
import 'pump_app.dart';
import 'package:robustamobile/core/app_icons.dart';

/// docs/mobile-order-acceptance.md: waiting for the café to accept an order, and
/// what the app does when it accepts, declines, or never answers.
void main() {
  const waiting = 'Waiting for the café to accept your order…';
  const declined = "The café couldn't accept your order.";
  const timedOut =
      "The café didn't respond in time. Please try your order again.";

  const declinedPush = OrderPush(
    orderId: '1271',
    status: 'cancelled',
    cancelReason: 'declined',
    branchId: 'old-town',
    title: 'Your order was declined',
    body: "The café couldn't accept order #1271. Please try again.",
  );

  /// Signed in, one Flat White in the cart, ending on the waiting screen.
  Future<(FakeApi, FakeNotificationService)> placeOrder(
    WidgetTester tester,
  ) async {
    final api = FakeApi();
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View cart'));
    await tester.pumpAndSettle();
    await swipeToOrder(tester);
    return (api, push);
  }

  /// One 5 s poll, and whatever it changes on screen.
  Future<void> nextPoll(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  /// Leaves every screen so the polls and countdowns stop before the test ends.
  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  }

  Future<void> openSeededOrder(
    WidgetTester tester,
    FakeApi api, {
    FakeNotificationService? push,
  }) async {
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );
    // Through the history: home's banner only lists orders still in flight.
    await tester.tap(find.byIcon(AppIcons.profile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#1271 · Old Town'));
    await tester.pumpAndSettle();
  }

  testWidgets('Place order waits for the café, with a countdown', (
    tester,
  ) async {
    final (api, _) = await placeOrder(tester);

    expect(find.text(waiting), findsOneWidget);
    expect(find.text('Order #1271'), findsOneWidget);
    expect(find.text('Flat White'), findsOneWidget);
    // Counted down from `acceptBy`, two minutes after the order was placed.
    expect(find.textContaining(RegExp(r'^(2:00|1:5\d)$')), findsOneWidget);

    // Polled every 5 s while pending, not every 12 s.
    final before = api.requests.where((r) => r == 'GET /orders/1271').length;
    await nextPoll(tester);
    expect(
      api.requests.where((r) => r == 'GET /orders/1271').length,
      before + 1,
    );
    expect(find.text(waiting), findsOneWidget);

    await leave(tester);
  });

  testWidgets('accepted: the waiting screen turns into order tracking', (
    tester,
  ) async {
    final (api, _) = await placeOrder(tester);

    api.accept();
    await nextPoll(tester);

    expect(find.text(waiting), findsNothing);
    expect(find.text('ACCEPTED'), findsOneWidget);
    expect(find.text('Confirmed — being prepared'), findsOneWidget);

    await leave(tester);
  });

  testWidgets('declined: Try again opens the cart with the items back', (
    tester,
  ) async {
    final (api, _) = await placeOrder(tester);
    expect(api.cartLines, isEmpty);

    api.notAccept('declined');
    await nextPoll(tester);

    expect(find.text(declined), findsOneWidget);
    expect(find.text('Back to menu'), findsOneWidget);
    // Final: nothing left to poll for.
    final polls = api.requests.where((r) => r == 'GET /orders/1271').length;
    await nextPoll(tester);
    expect(
      api.requests.where((r) => r == 'GET /orders/1271'),
      hasLength(polls),
    );

    final before = api.requests.length;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    // The cart is read back; its branch's menu (and prices) follow.
    expect(api.requests.skip(before), contains('GET /cart'));
    expect(find.text('Your order'), findsOneWidget);
    expect(find.text('Prepared at Old Town'), findsOneWidget);
    expect(placeOrderSwipe, findsOneWidget);

    await leave(tester);
  });

  testWidgets('timed out: its own message, and Back to menu goes home', (
    tester,
  ) async {
    final (api, _) = await placeOrder(tester);

    api.notAccept('timeout');
    await nextPoll(tester);

    expect(find.text(timedOut), findsOneWidget);
    expect(find.text(declined), findsNothing);

    await tester.tap(find.text('Back to menu'));
    await tester.pumpAndSettle();
    expect(find.text('Mira'), findsOneWidget);
    expect(find.text(timedOut), findsNothing);

    await leave(tester);
  });

  testWidgets('Try again opens the menu when the cart came back empty', (
    tester,
  ) async {
    final api = FakeApi()
      ..seedOrder(status: 'cancelled', cancelReason: 'timeout');
    await openSeededOrder(tester, api);
    expect(find.text(timedOut), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Your order'), findsNothing);
    expect(find.text('Mira'), findsOneWidget);

    await leave(tester);
  });

  testWidgets('a staff cancellation keeps the plain cancelled screen', (
    tester,
  ) async {
    final api = FakeApi()
      ..seedOrder(status: 'cancelled', cancelReason: 'staff');
    await openSeededOrder(tester, api);

    expect(find.text('Order cancelled'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    await leave(tester);
  });

  testWidgets('the countdown comes from acceptBy, and 0:00 is not a timeout', (
    tester,
  ) async {
    // Past its deadline, but the server has not said so yet.
    final api = FakeApi()
      ..seedOrder(
        status: 'pending',
        acceptBy: DateTime.now().subtract(const Duration(seconds: 1)),
      );
    await openSeededOrder(tester, api);

    expect(find.text(waiting), findsOneWidget);
    expect(find.text('0:00'), findsOneWidget);
    expect(find.text('Still waiting…'), findsOneWidget);
    expect(find.text(timedOut), findsNothing);

    // Only the server decides it timed out.
    api.notAccept('timeout');
    await nextPoll(tester);
    expect(find.text(timedOut), findsOneWidget);

    await leave(tester);
  });

  testWidgets('a lost connection says so, and keeps retrying', (tester) async {
    final (api, _) = await placeOrder(tester);

    api.offline = true;
    await nextPoll(tester);
    expect(find.text('Reconnecting…'), findsOneWidget);
    expect(find.text(waiting), findsOneWidget);

    api
      ..offline = false
      ..accept();
    await nextPoll(tester);
    expect(find.text('Reconnecting…'), findsNothing);
    expect(find.text('Confirmed — being prepared'), findsOneWidget);

    await leave(tester);
  });

  testWidgets('the orders list labels waiting and not accepted orders', (
    tester,
  ) async {
    final api = FakeApi()
      ..seedOrder(
        status: 'pending',
        acceptBy: DateTime.now().add(const Duration(seconds: 90)),
      );
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      prefs: {'onboarded': true},
    );
    // Home's in-flight banner knows the difference too.
    expect(find.text('Waiting for café'), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.profile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Order history'));
    await tester.pumpAndSettle();

    expect(find.text('Waiting for café'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^1:(29|30) left for the café to accept$')),
      findsOneWidget,
    );

    // Seeded rather than placed, so put back by hand what the server would.
    api
      ..notAccept('declined')
      ..cartLines = {'flat-white': 1}
      ..cartBranchId = 'old-town';
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();

    expect(find.text('Not accepted'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Your order'), findsOneWidget);

    await leave(tester);
  });

  testWidgets('a not-accepted push on that order refreshes it, quietly', (
    tester,
  ) async {
    final (api, push) = await placeOrder(tester);

    api.notAccept('declined');
    push.arrive(declinedPush);
    await tester.pumpAndSettle();

    // Straight from the push's refresh, well before the next 5 s poll.
    expect(find.text(declined), findsOneWidget);
    expect(push.shown, isEmpty);
    expect(find.byType(SnackBar), findsNothing);

    await leave(tester);
  });

  testWidgets(
    'a not-accepted push elsewhere is a banner that opens the order',
    (tester) async {
      final api = FakeApi()
        ..seedOrder(status: 'cancelled', cancelReason: 'declined');
      final push = FakeNotificationService();
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage()..write('tok'),
        api: api,
        push: push,
        prefs: {'onboarded': true},
      );

      push.arrive(declinedPush);
      await tester.pumpAndSettle();

      expect(push.shown, isEmpty);
      expect(find.text(declinedPush.body!), findsOneWidget);

      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(find.text('Order #1271'), findsOneWidget);
      expect(find.text(declined), findsOneWidget);

      await leave(tester);
    },
  );

  testWidgets('a tapped not-accepted push opens the result screen', (
    tester,
  ) async {
    final api = FakeApi()
      ..seedOrder(status: 'cancelled', cancelReason: 'timeout');
    final push = FakeNotificationService();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      push: push,
      prefs: {'onboarded': true},
    );

    push.tap(const OrderPush(orderId: '1271'));
    await tester.pumpAndSettle();

    expect(find.text(timedOut), findsOneWidget);

    await leave(tester);
  });
}
