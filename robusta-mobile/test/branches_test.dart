import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/data/models/cart.dart';
import 'package:robustamobile/data/models/menu.dart';
import 'package:robustamobile/features/branches/branch_screen.dart';
import 'package:robustamobile/features/home/branch_carousel.dart';
import 'package:robustamobile/state/app_state.dart';
import 'package:robustamobile/state/cart_state.dart';

import 'fake_api.dart';
import 'pump_app.dart';

/// Each branch has its own profile and its own menu and prices
/// (robusta-web/docs/branches-plan.md).
void main() {
  test('a branch reads its logo, background photo and bio', () {
    final b = Branch.fromJson({
      ...FakeApi.river,
      'logoUrl': '/uploads/logo.png',
      'coverUrl': '/uploads/cover.jpg',
    });
    expect(b.logoUrl, '/uploads/logo.png');
    expect(b.coverUrl, '/uploads/cover.jpg');
    expect(b.bio, contains('sunsets'));
    // An older server sends none of them.
    final bare = Branch.fromJson({'id': 'x', 'name': 'X'});
    expect([bare.logoUrl, bare.coverUrl, bare.bio], ['', '', '']);
  });

  Future<(FakeApi, ProviderContainer)> boot(WidgetTester tester) async {
    final api = FakeApi()..twoBranches = true;
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      prefs: {'onboarded': true},
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    return (api, container);
  }

  testWidgets('the branch page shows its bio and its own menu and prices', (
    tester,
  ) async {
    final (api, container) = await boot(tester);
    final river = Branch.fromJson(FakeApi.river);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => BranchScreen(branch: river)));
    await tester.pumpAndSettle();

    expect(find.text('Riverside'), findsWidgets);
    expect(find.textContaining('slowest sunsets'), findsOneWidget);
    expect(api.requests, contains('GET /branches/river'));

    final menu = await container.read(branchMenuProvider('river').future);
    // The bun is not sold here; the flat white costs this branch's price.
    expect(menu.map((m) => m.id), isNot(contains('bun')));
    expect(menu.firstWhere((m) => m.id == 'flat-white').price, 27000);
    // Nothing in the cart yet, so there is nothing to order from here.
    expect(find.text('Order from here'), findsNothing);
  });

  testWidgets(
    'moving the cart to another branch reprices it, sets aside what it does not sell, and Remove lets the order go on',
    (tester) async {
      final (api, container) = await boot(tester);
      // Runs [job] while the test clock moves, as the app's own taps would.
      Future<T> run<T>(Future<T> job) async {
        T? out;
        Object? error;
        var done = false;
        job
            .then((v) => out = v, onError: (Object e) => error = e)
            .whenComplete(() => done = true);
        for (var i = 0; i < 100 && !done; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        if (error != null) throw error!;
        expect(done, isTrue, reason: 'never finished');
        return out as T;
      }

      final chainMenu = await container.read(menuProvider.future);
      MenuItem item(String id) => chainMenu.firstWhere((m) => m.id == id);

      final cart = container.read(cartProvider.notifier);
      await run(cart.add(item('flat-white')));
      await run(cart.add(item('bun')));
      await run(cart.setBranch('old-town'));
      // Chain prices at the first branch.
      expect(container.read(cartProvider).value!.total, 25000 + 22000);

      final result = await run(cart.setBranch('river'));
      expect(result.repriced, 1);
      expect(result.notSold, 1);
      final moved = container.read(cartProvider).value!;
      expect(moved.lines.single.price, 27000);
      expect(moved.removed.single.reason, RemovedReason.notAtBranch);

      // The menu now follows the cart's branch.
      final menu = await run(container.read(menuProvider.future));
      expect(menu.map((m) => m.id), isNot(contains('bun')));
      expect(
        api.requests.where((r) => r == 'GET /menu').length,
        greaterThan(1),
      );

      // On the cart tab the set-aside bun says why, and can be taken out.
      container.read(tabIndexProvider.notifier).go(1);
      await tester.pumpAndSettle();
      expect(find.textContaining('is not sold at Riverside'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(container.read(cartProvider).value!.removed, isEmpty);
      expect(api.cartLines.keys, ['flat-white']);
      expect(find.textContaining('is not sold at Riverside'), findsNothing);
    },
  );

  testWidgets('home shows every branch on a photo card, then the top sellers', (
    tester,
  ) async {
    final (api, _) = await boot(tester);
    expect(find.byType(BranchCarousel), findsOneWidget);
    expect(find.text('Our coffee shops'), findsOneWidget);
    expect(find.text('2 branches'), findsOneWidget);
    // Under the branches: the best sellers, with a badge; the rest are picks.
    expect(find.text('Top sellers'), findsOneWidget);
    expect(find.text('#1 Top'), findsOneWidget);
    expect(find.text('#2 Top'), findsOneWidget);
    expect(find.text('#3 Top'), findsNothing);
    expect(api.requests, contains('GET /menu/top'));
    final card = find.descendant(
      of: find.byType(BranchCarousel),
      matching: find.text('Old Town'),
    );
    expect(card, findsOneWidget);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.byType(BranchScreen), findsOneWidget);
  });

  testWidgets('Order from here asks first, and only a yes moves the cart', (
    tester,
  ) async {
    final (api, container) = await boot(tester);
    final chainMenu = await container.read(menuProvider.future);
    final cart = container.read(cartProvider.notifier);
    final add = cart.add(chainMenu.firstWhere((m) => m.id == 'flat-white'));
    await tester.pumpAndSettle();
    await add;
    final setOld = cart.setBranch('old-town');
    await tester.pumpAndSettle();
    await setOld;

    final river = Branch.fromJson(FakeApi.river);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute(builder: (_) => BranchScreen(branch: river)));
    await tester.pumpAndSettle();

    api.requests.clear();
    // Cancel: the sheet closes and nothing is sent.
    await tester.tap(find.text('Order from here'));
    await tester.pumpAndSettle();
    expect(find.text('Order from Riverside?'), findsOneWidget);
    expect(find.textContaining('Your cart moves to this café'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Order from Riverside?'), findsNothing);
    expect(api.requests, isNot(contains('PUT /cart/branch')));
    expect(container.read(cartProvider).value!.branchId, 'old-town');

    // Yes: the cart moves here.
    await tester.tap(find.text('Order from here'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, order here'));
    await tester.pumpAndSettle();
    expect(api.requests, contains('PUT /cart/branch'));
    expect(container.read(cartProvider).value!.branchId, 'river');
    expect(find.text('Your order is made here'), findsOneWidget);
  });
}
