import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/features/cart/pickup_picker.dart';

void main() {
  test(
    'Times start 10 minutes after "Now" is ready and stop before closing',
    () {
      final now = DateTime(2026, 11, 17, 10, 39);
      final slots = pickupSlots(
        now,
        prepMinutes: 5,
        opensAt: '08:00',
        closesAt: '12:00',
      );
      expect(slots.first, DateTime(2026, 11, 17, 11, 0));
      expect(slots.last, DateTime(2026, 11, 17, 11, 50));
      expect(slots, hasLength(6));
    },
  );

  test('No times are left after closing', () {
    final now = DateTime(2026, 11, 17, 11, 55);
    expect(pickupSlots(now, opensAt: '08:00', closesAt: '12:00'), isEmpty);
  });

  test('"Now" sends asap, a time sends scheduled', () {
    final now = DateTime(2026, 11, 17, 10, 39);
    expect(PickupSelection.now.toJson(now, 5), {'mode': 'asap'});
    final at = DateTime(2026, 11, 17, 11, 0);
    expect(PickupSelection.at(at).toJson(now, 5), {
      'mode': 'scheduled',
      'at': at.toUtc().toIso8601String(),
    });
  });

  testWidgets('Tapping a time chip picks it', (tester) async {
    PickupSelection? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PickupPicker(
            selection: PickupSelection.now,
            prepMinutes: 5,
            onChanged: (p) => picked = p,
          ),
        ),
      ),
    );
    expect(find.text('Now'), findsOneWidget);
    // Close to midnight there are no later times today.
    if (pickupSlots(DateTime.now()).isNotEmpty) {
      await tester.tap(find.textContaining('min').first);
      await tester.pump();
      expect(picked?.isNow, isFalse);
    }
    await tester.tap(find.text('Now'));
    expect(picked?.isNow, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
