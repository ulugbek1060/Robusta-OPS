// Runs the app's API layer against a real server. Skipped unless pointed at
// one, since it signs in and places a ticket:
//
//   flutter test test/live_api_test.dart \
//     --dart-define=API_BASE_URL=http://localhost:4100/api \
//     --dart-define=TEST_PHONE=998901112201 --dart-define=TEST_PASSWORD=parol123
//
// Use a seeded scratch database (npm run seed with a different MONGODB_URI),
// never production.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:robusta_mobile_admin/core/api/api_client.dart';
import 'package:robusta_mobile_admin/core/api/api_exception.dart';
import 'package:robusta_mobile_admin/core/api/session_store.dart';
import 'package:robusta_mobile_admin/data/admin_repository.dart';
import 'package:robusta_mobile_admin/data/models.dart';

const _base = String.fromEnvironment('API_BASE_URL');
const _phone = String.fromEnvironment('TEST_PHONE');
const _password = String.fromEnvironment('TEST_PASSWORD');

void main() {
  final skip = _base.isEmpty || _phone.isEmpty
      ? 'set API_BASE_URL, TEST_PHONE and TEST_PASSWORD'
      : null;

  test(
    'staff session, live stream and branch routes',
    () async {
      final store = MemorySessionStore();
      var unauthorized = 0;
      final repo = AdminRepository(
        ApiClient(
          session: store,
          language: () => 'en',
          onUnauthorized: () => unauthorized++,
        ),
      );

      // Wrong password: refused, nothing stored.
      await expectLater(
        repo.login(_phone, 'wrong-password'),
        throwsA(isA<ApiException>()),
      );
      expect(await store.read(), isNull);

      // Sign-in stores the cookie, and /me accepts it.
      final session = await repo.login(_phone, _password);
      expect(await store.read(), isNotEmpty);
      expect((await repo.me()).workerId, session.workerId);

      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      final orders = await repo.liveOrders(midnight);
      final menu = await repo.menu();
      expect(menu, isNotEmpty);

      // The stream delivers a ticket placed on another "screen".
      final events = <Order>[];
      final sub = repo.orderEvents().listen(
        (j) => events.add(Order.fromJson(j)),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final item = menu.firstWhere((m) => m.available && !m.archived);
      final placed = await repo.createOrder(
        channel: Channel.counter,
        customerName: 'Stream test',
        customerPhone: '',
        note: 'from live_api_test',
        lines: {item.id: 2},
      );
      expect(placed.status, OrderStatus.newOrder);
      expect(placed.total, item.price * 2);

      final ready = await repo.setStatus(placed.id, OrderStatus.ready);
      expect(ready.status, OrderStatus.ready);
      // Moving backwards is refused with a translated message.
      await expectLater(
        repo.setStatus(placed.id, OrderStatus.newOrder),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 400)),
      );
      await repo.setStatus(placed.id, OrderStatus.completed);

      await Future<void>.delayed(const Duration(milliseconds: 500));
      await sub.cancel();
      final seen = events
          .where((o) => o.id == placed.id)
          .map((o) => o.status)
          .toList();
      expect(
        seen,
        containsAllInOrder([
          OrderStatus.newOrder,
          OrderStatus.ready,
          OrderStatus.completed,
        ]),
      );
      expect((await repo.liveOrders(midnight)).length, orders.length + 1);

      // Availability toggles, and is put back.
      final off = await repo.setAvailable(item.id, false);
      expect(off.available, isFalse);
      expect((await repo.setAvailable(item.id, true)).available, isTrue);

      final customers = await repo.customers(q: '');
      if (customers.docs.isNotEmpty) {
        final (c, _) = await repo.customer(customers.docs.first.id);
        final up = await repo.adjustPoints(c.id, 5, 'live test');
        expect(up.loyaltyPoints, c.loyaltyPoints + 5);
        // Both corrections land in the history, newest first.
        final moves = await repo.pointsMoves(c.id, limit: 1);
        expect(moves.single.delta, 5);
        expect(moves.single.note, 'live test');
        await repo.adjustPoints(c.id, -5, 'live test undo');
      }

      final a = await repo.analytics(30);
      expect(a.buckets.length, 30);
      final branch = await repo.store();
      expect(branch.id, session.branchId);

      final page = await repo.orders(status: OrderStatus.completed, limit: 5);
      expect(page.docs.every((o) => o.status == OrderStatus.completed), isTrue);

      // Logout clears the cookie; the next call is a plain 401.
      await repo.logout();
      expect(await store.read(), isNull);
      await expectLater(
        repo.me(),
        throwsA(
          isA<ApiException>().having((e) => e.isUnauthorized, '401', isTrue),
        ),
      );
      expect(unauthorized, 0, reason: 'no cookie was sent, so nothing expired');

      // A forged cookie is refused and reported as an expired session.
      await store.write('not-a-real-token');
      await expectLater(
        repo.liveOrders(midnight),
        throwsA(isA<ApiException>()),
      );
      expect(unauthorized, 1);
      expect(await store.read(), isNull);
    },
    skip: skip,
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test(
    "the branch's own menu items, the shelf's history and the reports",
    () async {
      final repo = AdminRepository(
        ApiClient(session: MemorySessionStore(), language: () => 'en'),
      );
      await repo.login(_phone, _password);

      // ---- A menu item of the branch's own: add, edit, photo, delete ----
      final draft = MenuItemDraft(
        name: 'Live test latte',
        category: 'Coffee',
        price: null,
        sizes: const [
          MenuSize(id: 's', enabled: true, price: 18000, volumeMl: 250),
          MenuSize(id: 'm', enabled: true, price: 22000),
          MenuSize(id: 'l', enabled: false, price: 26000),
        ],
        description: 'From live_api_test',
        roast: 'Medium',
        origin: 'Brazil',
        caffeineMg: 120,
        calories: null,
        prepMinutes: 4,
        ingredients: const [Ingredient('Espresso', '2 shots')],
        available: true,
      );
      final made = await repo.createMenuItem(draft);
      expect(made.editable, isTrue, reason: 'a branch owns what it adds');
      expect(made.price, 22000, reason: 'priced by the default size, M');
      expect(made.size('l')?.enabled, isFalse);
      expect(
        made.size('l')?.price,
        26000,
        reason: 'an off size keeps its price',
      );
      expect(made.ingredients.single.amount, '2 shots');
      expect(made.calories, isNull);

      final edited = await repo.updateMenuItem(
        made.id,
        MenuItemDraft(
          name: 'Live test flat white',
          category: 'Coffee',
          price: 25000,
          sizes: const [],
          description: '',
          roast: '',
          origin: '',
          caffeineMg: null,
          calories: 90,
          prepMinutes: null,
          ingredients: const [],
          available: false,
        ),
      );
      expect(edited.name, 'Live test flat white');
      expect(edited.price, 25000);
      expect(edited.available, isFalse);
      expect(edited.caffeineMg, isNull, reason: 'cleared fields are unset');
      expect(edited.calories, 90);

      // A 1×1 PNG, uploaded as the item's photo and removed again.
      final png = File('${Directory.systemTemp.path}/robusta-live-test.png')
        ..writeAsBytesSync(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
          ),
        );
      final photographed = await repo.uploadMenuImage(made.id, png.path);
      expect(photographed.imageUrl, startsWith('/uploads/'));
      expect((await repo.removeMenuImage(made.id)).imageUrl, isEmpty);

      await repo.deleteMenuItem(made.id);
      expect((await repo.menu()).any((m) => m.id == made.id), isFalse);

      // A chain item's details are the owner's.
      final chain = (await repo.menu()).firstWhere((m) => !m.editable);
      await expectLater(
        repo.updateMenuItem(chain.id, draft),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'CHAIN_ITEM_READONLY',
          ),
        ),
      );

      // ---- History filters ----
      final week = DayRange.lastDays(7);
      final counter = await repo.orders(channel: Channel.counter, range: week);
      expect(counter.docs.every((o) => o.channel == Channel.counter), isTrue);
      final weekAgo = week.from;
      expect(counter.docs.every((o) => !o.placedAt.isBefore(weekAgo)), isTrue);

      // ---- The shelf: barcode, history, reports ----
      final shelf = await repo.shelf();
      final packed = shelf.products
          .expand((p) => p.variants.map((v) => (p, v)))
          .where((pv) => pv.$2.barcode.isNotEmpty)
          .firstOrNull;
      if (packed != null) {
        final (p, v) = packed;
        final (found, variantId) = await repo.byBarcode(v.barcode);
        expect(found.id, p.id);
        expect(variantId, v.id);
      }
      await expectLater(
        repo.byBarcode('0000000000000'),
        throwsA(
          isA<ApiException>().having((e) => e.code, 'code', 'BARCODE_UNKNOWN'),
        ),
      );

      final receipts = await repo.stockMoves(reason: StockReason.receive);
      expect(
        receipts.docs.every((m) => m.reason == StockReason.receive),
        isTrue,
      );

      final month = DayRange.lastDays(30);
      if (shelf.canSeeCosts) {
        final t = await repo.turnover(month, group: TurnoverGroup.product);
        expect(t.days, 30);
        final st = await repo.shopStats(month);
        expect(st.series, isNotEmpty);
      } else {
        await expectLater(
          repo.turnover(month),
          throwsA(isA<ApiException>().having((e) => e.statusCode, '403', 403)),
        );
      }

      expect((await repo.analytics(30)).shop, isNotNull);
      await repo.logout();
    },
    skip: skip,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
