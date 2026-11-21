enum OrderStatus {
  /// Offered to the café, which has until `acceptBy` to accept or decline it
  /// (docs/mobile-order-acceptance.md).
  pending('pending'),
  newOrder('new'),
  ready('ready'),
  completed('completed'),
  cancelled('cancelled');

  const OrderStatus(this.wire);

  /// Value used by the API, including the `status` query filter.
  final String wire;

  bool get isFinal => this == completed || this == cancelled;

  static OrderStatus parse(String? s) =>
      values.where((v) => v.wire == s).firstOrNull ?? newOrder;
}

/// Why a `cancelled` order was cancelled.
enum CancelReason {
  /// Staff pressed "Cancel order" while it was still pending.
  declined('declined'),

  /// Nobody at the café answered within two minutes.
  timeout('timeout'),

  /// Accepted first, cancelled later by staff.
  staff('staff');

  const CancelReason(this.wire);

  final String wire;

  /// `null` for anything else, including old orders that predate the field.
  static CancelReason? parse(String? s) =>
      values.where((v) => v.wire == s).firstOrNull;
}

class OrderLine {
  const OrderLine({
    required this.menuItemId,
    required this.name,
    required this.qty,
    required this.price,
    required this.lineTotal,
    this.sizeLabel,
    this.isProduct = false,
    this.variantLabel,
    this.grindId,
  });

  final String menuItemId;

  /// A shelf product (docs/products.md): its pack ("250 g") and grind.
  final bool isProduct;
  final String? variantLabel;
  final String? grindId;
  final String name;
  final int qty;
  final double price;
  final double lineTotal;

  /// "S", "M" or "L" when the drink was ordered in a size.
  final String? sizeLabel;

  /// "Latte · M", "Brazil Santos · 250 g", or just the name.
  String get displayName {
    final detail = sizeLabel ?? variantLabel;
    return detail == null ? name : '$name · $detail';
  }

  factory OrderLine.fromJson(Map<String, dynamic> j) => OrderLine(
    menuItemId: j['menuItemId'] as String? ?? '',
    name: j['name'] as String? ?? '',
    qty: (j['qty'] as num?)?.toInt() ?? 0,
    price: (j['price'] as num?)?.toDouble() ?? 0,
    sizeLabel: (j['size'] as Map<String, dynamic>?)?['label'] as String?,
    isProduct: j['kind'] == 'product',
    variantLabel: (j['variant'] as Map<String, dynamic>?)?['label'] as String?,
    grindId: (j['grind'] as Map<String, dynamic>?)?['id'] as String?,
    lineTotal: (j['lineTotal'] as num?)?.toDouble() ?? 0,
  );
}

class Order {
  const Order({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.status,
    required this.lines,
    required this.total,
    required this.placedAt,
    this.note,
    this.readyAt,
    this.completedAt,
    this.acceptBy,
    this.acceptedAt,
    this.cancelReason,
    this.pickupAt,
    this.pickupScheduled = false,
  });

  final String id;
  final String branchId;
  final String branchName;
  final OrderStatus status;
  final List<OrderLine> lines;
  final double total;
  final String? note;
  final DateTime? placedAt;
  final DateTime? readyAt;
  final DateTime? completedAt;

  /// While [OrderStatus.pending]: when the café's two minutes run out. `null` otherwise.
  final DateTime? acceptBy;
  final DateTime? acceptedAt;
  final CancelReason? cancelReason;

  /// When it should be ready (docs/pickup-time.md); null on older orders.
  final DateTime? pickupAt;

  /// True when the customer chose a time; false for "now".
  final bool pickupScheduled;

  /// The café declined it or never answered. The server has put its items back in
  /// the cart, so the customer can try again from there.
  bool get notAccepted =>
      status == OrderStatus.cancelled &&
      (cancelReason == CancelReason.declined ||
          cancelReason == CancelReason.timeout);

  factory Order.fromJson(Map<String, dynamic> j) => Order(
    id: j['id'].toString(),
    branchId: j['branchId'] as String? ?? '',
    branchName: j['branchName'] as String? ?? '',
    status: OrderStatus.parse(j['status'] as String?),
    lines: [
      for (final l in j['lines'] as List? ?? const [])
        OrderLine.fromJson(l as Map<String, dynamic>),
    ],
    total: (j['total'] as num?)?.toDouble() ?? 0,
    note: j['note'] as String?,
    placedAt: DateTime.tryParse(j['placedAt'] as String? ?? ''),
    readyAt: DateTime.tryParse(j['readyAt'] as String? ?? ''),
    completedAt: DateTime.tryParse(j['completedAt'] as String? ?? ''),
    acceptBy: DateTime.tryParse(j['acceptBy'] as String? ?? ''),
    acceptedAt: DateTime.tryParse(j['acceptedAt'] as String? ?? ''),
    cancelReason: CancelReason.parse(j['cancelReason'] as String?),
    pickupAt: DateTime.tryParse(j['pickupAt'] as String? ?? ''),
    pickupScheduled: j['pickupMode'] == 'scheduled',
  );
}
