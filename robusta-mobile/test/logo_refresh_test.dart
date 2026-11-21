import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/widgets/logo_refresh.dart';

void main() {
  Future<int Function()> pumpList(
    WidgetTester tester, {
    Completer<void>? pending,
  }) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogoRefresh(
            onRefresh: () {
              calls++;
              return pending?.future ?? Future.value();
            },
            child: ListView(
              children: [
                for (var i = 0; i < 30; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    return () => calls;
  }

  double topOf(WidgetTester tester) => tester.getTopLeft(find.text('row 0')).dy;

  testWidgets(
    'a long pull refreshes, holds the gap, then slides back',
    (tester) async {
      final pending = Completer<void>();
      final calls = await pumpList(tester, pending: pending);
      final restingTop = topOf(tester);

      await tester.drag(find.text('row 0'), const Offset(0, 400));
      await tester.pump();
      expect(calls(), 1);

      // Held open, with the content pushed down, while the refresh runs.
      await tester.pump(const Duration(milliseconds: 600));
      expect(topOf(tester), greaterThan(restingTop + 40));

      pending.complete();
      await tester.pumpAndSettle();
      expect(topOf(tester), restingTop);
    },
    variant: TargetPlatformVariant.mobile(),
  );

  testWidgets(
    'a short pull springs back without refreshing',
    (tester) async {
      final calls = await pumpList(tester);
      final restingTop = topOf(tester);

      await tester.drag(find.text('row 0'), const Offset(0, 40));
      await tester.pumpAndSettle();

      expect(calls(), 0);
      expect(topOf(tester), restingTop);
    },
    variant: TargetPlatformVariant.mobile(),
  );

  testWidgets(
    'scrolled down, a pull scrolls the list instead',
    (tester) async {
      final calls = await pumpList(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(calls(), 0);
    },
    variant: TargetPlatformVariant.mobile(),
  );
}
