/// The `data` payload of an order push (docs/mobile-order-status-push.md):
/// `{ type: order_status, orderId, status, cancelReason, branchId }`, sent at every
/// step — confirmed, ready, picked up, cancelled. `cancelReason` is `""` unless the
/// order was cancelled. FCM data values are always strings.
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

  /// The order's status when the push was sent: `new`, `ready`, `completed` or
  /// `cancelled`. The screens still read the real status from `GET /orders/:id`; a
  /// push can be late, lost or arrive twice.
  final String? status;
  final String? branchId;

  /// `declined`, `timeout` or `staff` on a cancelled push; `null` on any other.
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

  /// Statuses the server pushes today. It may add more; the app ignores those
  /// until it knows what they mean.
  static const _statuses = {'new', 'ready', 'completed', 'cancelled'};

  /// `null` for anything that is not an order-status push with an order id and a
  /// status the app knows.
  static OrderPush? parse(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    if (_string(data['type']) != type) return null;
    final id = _string(data['orderId']);
    final status = _string(data['status']);
    if (id == null || !_statuses.contains(status)) return null;
    return OrderPush(
      orderId: id,
      status: status,
      branchId: _string(data['branchId']),
      cancelReason: _string(data['cancelReason']),
      title: title,
      body: body,
    );
  }

  static String? _string(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}
