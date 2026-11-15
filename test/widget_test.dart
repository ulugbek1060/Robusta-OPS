import 'package:flutter_test/flutter_test.dart';
import 'package:robusta_mobile_admin/core/i18n/strings.dart';
import 'package:robusta_mobile_admin/data/models.dart';

void main() {
  test('money groups digits and uses the language unit', () {
    expect(money(25000, AppLang.uz), "25 000 so'm");
    expect(money(1250000, AppLang.ru), '1 250 000 сум');
  });

  test('order parses the server shape and counts down', () {
    final now = DateTime.now();
    final o = Order.fromJson({
      'id': '1043',
      'channel': 'app',
      'customerName': 'Aziz',
      'customerPhone': '998901234567',
      'note': '',
      'status': 'pending',
      'lines': [
        {'menuItemId': 'latte', 'name': 'Latte', 'qty': 2, 'price': 25000},
      ],
      'total': 50000,
      'placedAt': now.toUtc().toIso8601String(),
      'acceptBy': now
          .add(const Duration(seconds: 90))
          .toUtc()
          .toIso8601String(),
    });
    expect(o.status, OrderStatus.pending);
    expect(o.itemsSummary, 'Latte × 2');
    expect(o.secondsLeft(now), inInclusiveRange(89, 90));
    expect(o.timedOut().status, OrderStatus.cancelled);
  });

  test('loyalty tiers', () {
    expect(Tier.of(0), Tier.regular);
    expect(Tier.of(150), Tier.silver);
    expect(Tier.of(300), Tier.gold);
  });
}
