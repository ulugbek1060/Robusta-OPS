import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/token_storage.dart';
import 'package:robustamobile/theme/app_theme.dart';

import 'fake_api.dart';
import 'pump_app.dart';

/// The home chips stay pinned and follow the scroll: tapping one scrolls to
/// its section, and scrolling selects the chip of the section in view.
void main() {
  /// Whether the chip labelled [label] is drawn selected.
  bool selected(WidgetTester tester, String label) {
    final chip = find.descendant(
      of: find.byKey(const ValueKey('home-chip-bar'), skipOffstage: false),
      matching: find.text(label, skipOffstage: false),
    );
    final box = tester.widget<AnimatedContainer>(
      find
          .ancestor(
            of: chip.first,
            matching: find.byType(AnimatedContainer, skipOffstage: false),
          )
          .first,
    );
    return (box.decoration as BoxDecoration?)?.color == AppColors.green;
  }

  /// The bottom edge of the pinned chip bar. (The test finder counts a
  /// pinned header as offstage, so these finders include offstage widgets.)
  double barBottom(WidgetTester tester) => tester
      .getBottomLeft(
        find.byKey(const ValueKey('home-chip-bar'), skipOffstage: false),
      )
      .dy;

  testWidgets('a chip scrolls to its section, and the scroll moves the chip', (
    tester,
  ) async {
    await pumpApp(
      tester,
      tokens: MemoryTokenStorage()..write('tok'),
      api: FakeApi(),
      prefs: {'onboarded': true},
    );
    expect(selected(tester, 'All'), isTrue);

    // The chip, not a drink card's "Tea" in the rows above the menu. The
    // chips start below the branch and top-seller rows, so scroll to them.
    final tea = find
        .descendant(
          of: find.byKey(const ValueKey('home-chip-bar'), skipOffstage: false),
          matching: find.text('Tea', skipOffstage: false),
        )
        .first;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(tea);
    await tester.pumpAndSettle();

    // The Tea section now starts right under the pinned chips.
    final section = tester.getTopLeft(
      find.byKey(const ValueKey('section-Tea')),
    );
    expect(section.dy - barBottom(tester), inInclusiveRange(-1, 1));
    // The chip row slid to centre "Tea" (so "All" is out of view).
    expect(selected(tester, 'Tea'), isTrue);

    // Back at the top, before any section: "All" again.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(selected(tester, 'All'), isTrue);
    expect(selected(tester, 'Tea'), isFalse);

    // Scrolled by hand until Coffee's section passes under the chips: Coffee.
    // (Past the branch cards first, so the section is built.)
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final coffee = tester.getTopLeft(
      find.byKey(const ValueKey('section-Coffee')),
    );
    // The bar pins as the header scrolls away: aim below where it pins.
    final pinned =
        tester.getTopLeft(find.byType(CustomScrollView)).dy + AppSize.chipBar;
    await tester.drag(
      find.byType(CustomScrollView),
      Offset(0, -(coffee.dy - pinned + 40)),
    );
    await tester.pumpAndSettle();
    expect(selected(tester, 'Coffee'), isTrue);
    expect(selected(tester, 'All'), isFalse);
  });
}
