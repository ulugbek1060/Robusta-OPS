// Runs the app's API layer against a real server. Skipped unless pointed at
// one, since it signs in and places a ticket:
//
//   flutter test test/live_api_test.dart \
//     --dart-define=API_BASE_URL=http://localhost:4100/api \
//     --dart-define=TEST_PHONE=998901112201 --dart-define=TEST_PASSWORD=parol123
//
// Use a seeded scratch database (npm run seed with a different MONGODB_URI),
// never production.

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

      final orders = await repo.allOrders();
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
      expect((await repo.allOrders()).length, orders.length + 1);

      // Availability toggles, and is put back.
      final off = await repo.setAvailable(item.id, false);
      expect(off.available, isFalse);
      expect((await repo.setAvailable(item.id, true)).available, isTrue);

      final customers = await repo.customers(q: '');
      if (customers.docs.isNotEmpty) {
        final (c, _) = await repo.customer(customers.docs.first.id);
        final up = await repo.adjustPoints(c.id, 5);
        expect(up.loyaltyPoints, c.loyaltyPoints + 5);
        await repo.adjustPoints(c.id, -5);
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
      await expectLater(repo.allOrders(), throwsA(isA<ApiException>()));
      expect(unauthorized, 1);
      expect(await store.read(), isNull);
    },
    skip: skip,
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
