import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/notifications/order_push.dart';

/// docs/mobile-order-status-push.md, section 2: the six pushes, and what to ignore.
void main() {
  Map<String, dynamic> data(String status, [String cancelReason = '']) => {
    'type': 'order_status',
    'orderId': '1271',
    'status': status,
    'cancelReason': cancelReason,
    'branchId': 'mill-lane',
  };

  test('every step the server pushes is parsed', () {
    for (final (status, reason) in [
      ('new', ''),
      ('ready', ''),
      ('completed', ''),
      ('cancelled', 'declined'),
      ('cancelled', 'timeout'),
      ('cancelled', 'staff'),
    ]) {
      final push = OrderPush.parse(
        data(status, reason),
        title: 'Title',
        body: 'Body',
      );
      expect(push, isNotNull, reason: '$status/$reason');
      expect(push!.orderId, '1271');
      expect(push.status, status);
      expect(push.tag, 'order-1271');
      expect(push.title, 'Title');
      expect(push.body, 'Body');
    }
  });

  test('an empty cancelReason means none', () {
    expect(OrderPush.parse(data('ready'))!.cancelReason, isNull);
  });

  test('only declined and timed out count as not accepted', () {
    expect(OrderPush.parse(data('cancelled', 'declined'))!.notAccepted, isTrue);
    expect(OrderPush.parse(data('cancelled', 'timeout'))!.notAccepted, isTrue);
    // Cancelled by staff after accepting: the cart is not restored, no Try again.
    expect(OrderPush.parse(data('cancelled', 'staff'))!.notAccepted, isFalse);
    expect(OrderPush.parse(data('completed'))!.notAccepted, isFalse);
  });

  test('another type, an unknown status or no order id is ignored', () {
    expect(OrderPush.parse({...data('ready'), 'type': 'promo'}), isNull);
    expect(OrderPush.parse(data('refunded')), isNull);
    expect(OrderPush.parse(data('')), isNull);
    expect(OrderPush.parse({...data('ready'), 'orderId': ''}), isNull);
  });
}
