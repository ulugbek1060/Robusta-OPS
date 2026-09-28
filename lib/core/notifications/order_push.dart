/// The `data` payload of an order push, from docs/mobile-push-notifications.md:
/// `{ type: order_status, orderId, status, branchId }`, plus `cancelReason` when the
/// café declined the order or let it time out (docs/mobile-order-acceptance.md).
/// FCM data values are always strings.
class OrderPush {
  const OrderPush({
    required this.orderId,
    this.status,
    this.branchId,
    this.cancelReason,
    this.title,
    this.body,
  });

  /// The only `data.type` the app acts on; anything else is not ours to handle.
  static const type = 'order_status';

  final String orderId;

  /// The order's status when the push was sent — `ready` today. The screens still
  /// read the real status from `GET /orders/:id`; a push can be late or lost.
  final String? status;
  final String? branchId;

  /// `declined` or `timeout` on a "not accepted" push; `null` on a "ready" one.
  final String? cancelReason;

  /// The café did not take the order. Shown as an in-app banner while the app is
  /// open, rather than as a notification.
  bool get notAccepted =>
      status == 'cancelled' &&
      (cancelReason == 'declined' || cancelReason == 'timeout');

  /// From the `notification` block, for the notification the app shows itself
  /// while it is in the foreground.
  final String? title;
  final String? body;

  /// Notification tag / `apns-collapse-id`: a second push about the same order
  /// replaces the first instead of stacking.
  String get tag => 'order-$orderId';

  /// `null` for anything that is not an order-status push with an order id.
  static OrderPush? parse(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    if (_string(data['type']) != type) return null;
    final id = _string(data['orderId']);
    if (id == null) return null;
    return OrderPush(
      orderId: id,
      status: _string(data['status']),
      branchId: _string(data['branchId']),
      cancelReason: _string(data['cancelReason']),
      title: title,
      body: body,
    );
  }

  static String? _string(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}
