import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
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
}
