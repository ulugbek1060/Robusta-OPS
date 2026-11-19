import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/features/home/banner_carousel.dart';

import 'fake_api.dart';
import 'pump_app.dart';

/// The banner row on home (robusta-web docs/banners.md §5).
void main() {
  Map<String, dynamic> banner(String id, {String alt = ''}) => {
    'id': id,
    'image': '/uploads/$id.webp',
    'alt': alt,
  };

  Future<FakeApi> boot(WidgetTester tester, FakeApi api) async {
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      prefs: {'onboarded': true},
    );
    return api;
  }

  Finder card(String id) => find.byKey(ValueKey('banner-$id'));
  final dots = find.byKey(const ValueKey('banner-dots'));

  testWidgets('no banners: the row takes no space at all', (tester) async {
    await boot(tester, FakeApi());
    expect(find.byType(BannerCarousel, skipOffstage: false), findsOneWidget);
    expect(
      tester.getSize(find.byType(BannerCarousel, skipOffstage: false)).height,
      0,
    );
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('one banner: a single card, no dots', (tester) async {
    await boot(
      tester,
      FakeApi()..banners = [banner('b1', alt: 'Autumn latte')],
    );
    expect(card('b1'), findsOneWidget);
    expect(dots, findsNothing);
    expect(find.bySemanticsLabel('Autumn latte'), findsOneWidget);
  });

  testWidgets('several banners: dots, and a swipe moves to the next', (
    tester,
  ) async {
    await boot(
      tester,
      FakeApi()..banners = [banner('b1'), banner('b2'), banner('b3')],
    );
    expect(dots, findsOneWidget);
    expect(card('b1'), findsOneWidget);
    // Without its own description, a banner reads out its place in the row.
    expect(find.bySemanticsLabel('Banner 1 of 3'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    final rowLeft = tester.getTopLeft(find.byType(PageView)).dx;
    // The second card is now the one at the start of the row.
    expect((tester.getTopLeft(card('b2')).dx - rowLeft).abs(), lessThan(40));
  });

  testWidgets('a failing server hides the row without an error', (
    tester,
  ) async {
    await boot(tester, FakeApi()..bannersFail = true);
    expect(
      tester.getSize(find.byType(BannerCarousel, skipOffstage: false)).height,
      0,
    );
    expect(find.text('Something went wrong'), findsNothing);
  });

  testWidgets('asked for in the app language, and for the cart branch', (
    tester,
  ) async {
    final api = await boot(tester, FakeApi()..banners = [banner('b1')]);
    expect(api.requests, contains('GET /banners'));
    expect(api.language, isNotNull);
    // No branch in the cart yet: only the every-branch banners are asked for.
    expect(api.bannersBranchId, isNull);
  });

  testWidgets('hidden while searching the menu', (tester) async {
    await boot(tester, FakeApi()..banners = [banner('b1')]);
    expect(card('b1'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'flat');
    await tester.pumpAndSettle();
    expect(card('b1'), findsNothing);
  });
}
