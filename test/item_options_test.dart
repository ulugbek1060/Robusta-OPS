import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/core/app_icons.dart';
import 'package:robustamobile/features/menu/item_detail_screen.dart';
import 'package:robustamobile/state/app_state.dart';
import 'package:robustamobile/data/models/line_choice.dart';
import 'package:robustamobile/data/models/menu.dart';

import 'fake_api.dart';
import 'pump_app.dart';

/// Sizes, options and per-drink notes (docs/mobile-item-options.md).
void main() {
  group('LineChoice', () {
    final tea = MenuItem.fromJson({
      'id': 'raspberry-tea',
      'name': 'Malinali choy',
      'category': 'Tea',
      'price': 25000,
      'sizes': [
        {
          'id': 'm',
          'label': 'M',
          'volumeMl': 350,
          'price': 25000,
          'default': true,
        },
        {'id': 'l', 'label': 'L', 'volumeMl': 450, 'price': 30000},
      ],
      'optionGroups': [
        {
          'id': 'sugar',
          'name': 'Sugar',
          'type': 'single',
          'required': true,
          'options': [
            {'id': 'less', 'name': 'Less'},
            {'id': 'regular', 'name': 'Regular', 'default': true},
          ],
        },
        {
          'id': 'extras',
          'name': 'Extras',
          'type': 'multi',
          'max': 1,
          'options': [
            {'id': 'shot', 'name': 'Extra shot', 'priceDelta': 6000},
            {'id': 'syrup', 'name': 'Syrup', 'priceDelta': 4000},
          ],
        },
      ],
    });
    final sugar = tea.optionGroups[0];
    final extras = tea.optionGroups[1];

    test('reads sizes and option groups from the menu', () {
      expect(tea.defaultSize!.id, 'm');
      expect(tea.sizes[1].volumeMl, 450);
      expect(sugar.defaultOption!.id, 'regular');
      expect(extras.multi, isTrue);
    });

    test('prices the size plus option extras', () {
      var c = const LineChoice().withDefaults(tea, tea.optionGroups);
      expect(c.sizeId, 'm');
      expect(c.options['sugar'], ['regular']);
      expect(c.unitPrice(tea, tea.optionGroups), 25000);

      c = c.copyWith(sizeId: 'l').toggle(extras, 'shot');
      expect(c.unitPrice(tea, tea.optionGroups), 36000);
    });

    test('single groups swap, multi groups respect their max', () {
      var c = const LineChoice().withDefaults(tea, tea.optionGroups);
      c = c.toggle(sugar, 'less');
      expect(c.options['sugar'], ['less']);
      // Required: tapping the chosen one keeps it.
      expect(c.toggle(sugar, 'less').options['sugar'], ['less']);

      c = c.toggle(extras, 'shot').toggle(extras, 'syrup');
      expect(c.options['extras'], ['shot']); // max 1
      expect(c.toggle(extras, 'shot').options['extras'], isEmpty);
    });

    test('sends size, options and note the way the spec asks', () {
      final c = const LineChoice(
        sizeId: 'l',
        options: {
          'sugar': ['less'],
          'extras': [],
        },
        note: '  Not too hot ',
      );
      expect(c.toJson(), {
        'sizeId': 'l',
        'options': {
          'sugar': ['less'],
        },
        'note': 'Not too hot',
      });
      expect(LineChoice.fromJson(c.toJson()), c.copyWith(note: 'Not too hot'));
    });
  });

  testWidgets(
    'a sugar choice goes with the cart line and into the order note',
    (tester) async {
      final api = FakeApi();
      await pumpApp(
        tester,
        tokens: MemoryTokenStorage()..write('tok'),
        api: api,
        prefs: {'onboarded': true},
      );

      // Open the first top pick (Flat White) on its photo.
      await tester.tap(
        find
            .byWidgetPredicate(
              (w) => w is Hero && '${w.tag}'.startsWith('pick-'),
            )
            .first,
      );
      await tester.pumpAndSettle();

      // Coffee offers sugar even before the server sends option groups.
      expect(find.text('Sweetness'), findsOneWidget);
      await tester.tap(find.text('Less'));
      await tester.pumpAndSettle();
      expect(find.text('Sugar: Less'), findsOneWidget); // the summary above Add

      await tester.tap(find.text("Add to order · 25 000 so'm"));
      await tester.pumpAndSettle();

      expect(api.cartBody.single, {
        'menuItemId': 'flat-white',
        'qty': 1,
        'options': {
          'sugar': ['less'],
        },
      });

      // The cart shows the choice under the drink, and the order note carries
      // it while the server cannot store it per line.
      await tester.tap(find.text('View cart'));
      await tester.pumpAndSettle();
      expect(find.text('Sugar: Less'), findsOneWidget);
      await swipeToOrder(tester);
      expect(api.orderBody!['note'], 'Flat White: Sugar: Less');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 13));
    },
  );

  testWidgets('one drink in two sizes: 2 × S and 3 × L, shown on its page', (
    tester,
  ) async {
    final api = FakeApi();
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: api,
      prefs: {'onboarded': true},
    );

    // Sencha is sold in S / M / L.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final sencha = (await container.read(
      menuProvider.future,
    )).firstWhere((m) => m.id == 'sencha');
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => ItemDetailScreen(item: sencha)));
    await tester.pumpAndSettle();

    Future<void> addSize(String label, int qty) async {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      for (var i = 1; i < qty; i++) {
        await tester.tap(find.byIcon(AppIcons.add).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.textContaining('Add to order'));
      await tester.pumpAndSettle();
    }

    // Where the size letters sit before anything is in the cart.
    // Measured from the "Size" heading beside the picker, since the page
    // itself shifts once the branch row appears above.
    Offset letter(String l) =>
        tester.getCenter(find.text(l).first) -
        tester.getCenter(find.text('Size'));
    final before = {
      for (final l in ['S', 'M', 'L']) l: letter(l),
    };

    await addSize('S', 2);
    // The count badge does not move the letters in the picker.
    for (final l in ['S', 'M', 'L']) {
      expect(letter(l), before[l], reason: '$l moved');
    }
    // …and each letter sits in the middle of the pill, level with the green
    // marker behind the chosen size.
    final marker = find.byType(AnimatedPositioned);
    expect(marker, findsOneWidget);
    for (final l in ['S', 'M', 'L']) {
      expect(
        tester.getCenter(find.text(l).first).dy,
        tester.getCenter(marker).dy,
        reason: '$l is off-centre',
      );
    }
    // The page stays open after adding, so another size can follow.
    expect(find.byType(ItemDetailScreen), findsOneWidget);
    await addSize('L', 3);

    expect(api.cartLines, {'sencha~s': 2, 'sencha~l': 3});
    expect(find.text('In your order'), findsOneWidget);
    expect(find.textContaining('2 pcs'), findsOneWidget);
    expect(find.textContaining('3 pcs'), findsOneWidget);

    // Adding S again tops up the S line rather than replacing L.
    await addSize('S', 1);
    expect(api.cartLines, {'sencha~s': 3, 'sencha~l': 3});

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 13));
  });
}
