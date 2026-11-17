/// The shapes the admin routes return. Field names follow the server's
/// Mongoose models (robusta-web/server/src/models).
library;

import '../core/api/api_client.dart' show Json;

export '../core/api/api_client.dart' show Json;

DateTime? _date(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

num? _num(Object? v) => v is num ? v : null;

String _str(Object? v) => v is String ? v : '';

// ---- Orders -----------------------------------------------------------------

enum OrderStatus {
  /// A mobile-app ticket waiting for the branch to accept it.
  pending('pending'),
  newOrder('new'),
  ready('ready'),
  completed('completed'),
  cancelled('cancelled');

  const OrderStatus(this.wire);
  final String wire;

  static OrderStatus parse(Object? v) =>
      values.firstWhere((s) => s.wire == v, orElse: () => newOrder);

  bool get isOpen => this == pending || this == newOrder || this == ready;
}

enum Channel {
  app('app'),
  kiosk('kiosk'),
  counter('counter');

  const Channel(this.wire);
  final String wire;

  static Channel parse(Object? v) =>
      values.firstWhere((c) => c.wire == v, orElse: () => counter);
}

class OrderLine {
  const OrderLine({
    required this.menuItemId,
    required this.name,
    required this.qty,
    required this.price,
    this.sizeLabel,
    this.isProduct = false,
    this.variantLabel,
    this.grindId,
  });

  final String menuItemId;
  final String name;
  final int qty;

  /// A shelf product (docs/products.md): taken off the shelf, not made. Its
  /// pack ("250 g") and the grind the customer asked for.
  final bool isProduct;
  final String? variantLabel;
  final String? grindId;

  /// Ground before it is handed over (anything but whole beans).
  bool get needsGrinding => grindId != null && grindId != 'whole';

  /// The price when the ticket was placed.
  final num price;

  /// "S", "M" or "L" when the item was sold in a size.
  final String? sizeLabel;

  /// "Latte (M)", "Brazil Santos (250 g)", or just the name.
  String get displayName {
    final detail = sizeLabel ?? variantLabel;
    return detail == null ? name : '$name ($detail)';
  }

  factory OrderLine.fromJson(Json j) => OrderLine(
    menuItemId: _str(j['menuItemId']),
    name: _str(j['name']),
    qty: (_num(j['qty']) ?? 1).toInt(),
    price: _num(j['price']) ?? 0,
    sizeLabel: (j['size'] as Json?)?['label'] as String?,
    isProduct: j['kind'] == 'product',
    variantLabel: (j['variant'] as Json?)?['label'] as String?,
    grindId: (j['grind'] as Json?)?['id'] as String?,
  );
}

class Order {
  const Order({
    required this.id,
    required this.channel,
    required this.customerName,
    required this.customerPhone,
    required this.note,
    required this.status,
    required this.lines,
    required this.total,
    required this.placedAt,
    this.customerId,
    this.readyAt,
    this.completedAt,
    this.acceptBy,
    this.cancelReason,
    this.pickupAt,
    this.pickupScheduled = false,
  });

  final String id;
  final Channel channel;
  final String? customerId;
  final String customerName;
  final String customerPhone;
  final String note;
  final OrderStatus status;
  final List<OrderLine> lines;
  final num total;
  final DateTime placedAt;
  final DateTime? readyAt;
  final DateTime? completedAt;

  /// Pending tickets only: when the time to accept runs out.
  final DateTime? acceptBy;

  /// `declined`, `timeout` or `staff`.
  final String? cancelReason;

  /// App tickets: when the customer collects it — the time it should be
  /// ready (docs/pickup-time.md). Null on counter tickets.
  final DateTime? pickupAt;

  /// True when the customer chose a time; false for "now".
  final bool pickupScheduled;

  /// When this ticket is due: its pickup time, or when it was placed.
  DateTime get dueAt => pickupAt ?? placedAt;

  factory Order.fromJson(Json j) => Order(
    id: '${j['id']}',
    channel: Channel.parse(j['channel']),
    customerId: j['customerId'] as String?,
    customerName: _str(j['customerName']),
    customerPhone: _str(j['customerPhone']),
    note: _str(j['note']),
    status: OrderStatus.parse(j['status']),
    lines: [
      for (final l in j['lines'] as List? ?? const [])
        OrderLine.fromJson(l as Json),
    ],
    total: _num(j['total']) ?? 0,
    placedAt: _date(j['placedAt']) ?? DateTime.now(),
    readyAt: _date(j['readyAt']),
    completedAt: _date(j['completedAt']),
    acceptBy: _date(j['acceptBy']),
    cancelReason: j['cancelReason'] as String?,
    pickupAt: _date(j['pickupAt']),
    pickupScheduled: j['pickupMode'] == 'scheduled',
  );

  /// How an `ORDER_EXPIRED` answer leaves the ticket.
  Order timedOut() => Order(
    id: id,
    channel: channel,
    customerId: customerId,
    customerName: customerName,
    customerPhone: customerPhone,
    note: note,
    status: OrderStatus.cancelled,
    lines: lines,
    total: total,
    placedAt: placedAt,
    readyAt: readyAt,
    completedAt: completedAt,
    cancelReason: 'timeout',
    pickupAt: pickupAt,
    pickupScheduled: pickupScheduled,
  );

  /// "Latte × 2, Croissant".
  String get itemsSummary =>
      lines.map((l) => l.qty > 1 ? '${l.name} × ${l.qty}' : l.name).join(', ');

  /// Seconds left to accept a pending ticket, 0 when none.
  int secondsLeft(DateTime now) {
    final by = acceptBy;
    if (status != OrderStatus.pending || by == null) return 0;
    final ms = by.difference(now).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }
}

// ---- Menu -------------------------------------------------------------------

const menuCategories = ['Coffee', 'Tea', 'Pastry', 'Food', 'Other'];

/// The fixed drink sizes, in order. Each is switched on or off per item.
const sizeIds = ['s', 'm', 'l'];

String sizeLabel(String id) => id.toUpperCase();

/// One size of a menu item. [price] is the full price of that size; a size
/// that is off keeps its price for when it is switched back on.
class MenuSize {
  const MenuSize({
    required this.id,
    required this.enabled,
    required this.price,
    this.volumeMl,
  });

  final String id;
  final bool enabled;
  final num price;
  final num? volumeMl;

  String get label => sizeLabel(id);

  /// Can be switched on: it has a price.
  bool get priced => price > 0;

  factory MenuSize.fromJson(Json j) => MenuSize(
    id: _str(j['id']),
    enabled: j['enabled'] as bool? ?? false,
    price: _num(j['price']) ?? 0,
    volumeMl: _num(j['volumeMl']),
  );
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.roast,
    required this.origin,
    required this.imageUrl,
    required this.available,
    required this.archived,
    this.caffeineMg,
    this.calories,
    this.prepMinutes,
    this.sizes = const [],
    this.atBranch,
  });

  final String id;
  final String name;
  final String category;

  /// How this branch sells the item: sold here or not, at its own price and
  /// sizes (the owner sets these per branch). The other fields stay the
  /// chain's. Null from an older server: as the chain sells it.
  final AtBranch? atBranch;

  /// False only when this branch does not sell the item.
  bool get listedHere => atBranch?.listed ?? true;

  /// The item at this branch's price and sizes — what goes on a ticket here.
  MenuItem get soldHere {
    final b = atBranch;
    if (b == null) return this;
    return MenuItem(
      id: id,
      name: name,
      category: category,
      price: b.price,
      description: description,
      roast: roast,
      origin: origin,
      imageUrl: imageUrl,
      available: available,
      archived: archived,
      caffeineMg: caffeineMg,
      calories: calories,
      prepMinutes: prepMinutes,
      sizes: b.sizes,
      atBranch: b,
    );
  }

  /// With sizes on, the default size's price.
  final num price;

  /// S, M and L as the owner set them up, on or off. Empty: one price.
  final List<MenuSize> sizes;

  /// The sizes on sale now, in S/M/L order.
  List<MenuSize> get enabledSizes => [
    for (final id in sizeIds) ...sizes.where((x) => x.id == id && x.enabled),
  ];

  /// The size [id], if set up for this item.
  MenuSize? size(String id) => sizes.where((x) => x.id == id).firstOrNull;
  final String description;
  final String roast;
  final String origin;
  final String imageUrl;
  final bool available;
  final bool archived;
  final num? caffeineMg;
  final num? calories;
  final num? prepMinutes;

  factory MenuItem.fromJson(Json j) => MenuItem(
    id: _str(j['id']),
    name: _str(j['name']),
    category: _str(j['category']),
    price: _num(j['price']) ?? 0,
    description: _str(j['description']),
    roast: _str(j['roast']),
    origin: _str(j['origin']),
    imageUrl: _str(j['imageUrl']),
    available: j['available'] as bool? ?? true,
    archived: j['archived'] as bool? ?? false,
    caffeineMg: _num(j['caffeineMg']),
    calories: _num(j['calories']),
    prepMinutes: _num(j['prepMinutes']),
    sizes: [
      for (final x in j['sizes'] as List? ?? const [])
        if (x is Json) MenuSize.fromJson(x),
    ],
    atBranch: j['atBranch'] is Json
        ? AtBranch.fromJson(j['atBranch'] as Json)
        : null,
  );
}

/// One menu item as this branch sells it (`atBranch` on `/admin/menu`).
class AtBranch {
  const AtBranch({
    required this.listed,
    required this.price,
    required this.sizes,
    required this.overridden,
  });

  final bool listed;
  final num price;
  final List<MenuSize> sizes;

  /// The owner set something of this branch's own (price, not sold, a size off).
  final bool overridden;

  factory AtBranch.fromJson(Json j) => AtBranch(
    listed: j['listed'] as bool? ?? true,
    price: _num(j['price']) ?? 0,
    sizes: [
      for (final x in j['sizes'] as List? ?? const [])
        if (x is Json) MenuSize.fromJson(x),
    ],
    overridden: j['overridden'] as bool? ?? false,
  );
}

// ---- Customers --------------------------------------------------------------

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.loyaltyPoints,
    this.createdAt,
  });

  final String id;
  final String name;
  final String phone;
  final String email;
  final int loyaltyPoints;
  final DateTime? createdAt;

  factory Customer.fromJson(Json j) => Customer(
    id: _str(j['id']),
    name: _str(j['name']),
    phone: _str(j['phone']),
    email: _str(j['email']),
    loyaltyPoints: (_num(j['loyaltyPoints']) ?? 0).toInt(),
    createdAt: _date(j['createdAt']),
  );
}

/// The loyalty tiers the web panel shows (AdminLoyalty.tsx).
enum Tier {
  regular(0),
  silver(100),
  gold(300);

  const Tier(this.from);
  final int from;

  static Tier of(int points) =>
      values.lastWhere((t) => points >= t.from, orElse: () => regular);
}

// ---- Branch & session -------------------------------------------------------

class Branch {
  const Branch({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.opensAt,
    required this.closesAt,
    required this.isOpen,
    this.active = true,
  });

  final String id;
  final String name;
  final String address;
  final String phone;
  final String opensAt;
  final String closesAt;
  final bool isOpen;

  /// False when the owner made the branch inactive: customers don't see it in
  /// the app, but staff keep working (older records have no field: active).
  final bool active;

  factory Branch.fromJson(Json j) => Branch(
    id: _str(j['id']),
    name: _str(j['name']),
    address: _str(j['address']),
    phone: _str(j['phone']),
    opensAt: _str(j['opensAt']),
    closesAt: _str(j['closesAt']),
    isOpen: j['isOpen'] as bool? ?? true,
    active: j['active'] as bool? ?? true,
  );
}

/// `POST /staff-auth/login` and `GET /staff-auth/me`.
class StaffSession {
  const StaffSession({
    required this.name,
    required this.workerId,
    required this.branchId,
    this.branch,
  });

  final String name;
  final String workerId;
  final String branchId;
  final Branch? branch;

  factory StaffSession.fromJson(Json j) => StaffSession(
    name: _str(j['name']),
    workerId: _str(j['workerId']),
    branchId: _str(j['branchId']),
    branch: j['branch'] is Json ? Branch.fromJson(j['branch'] as Json) : null,
  );
}

// ---- Paging & analytics -----------------------------------------------------

class Paged<T> {
  const Paged({
    required this.docs,
    required this.page,
    required this.totalDocs,
    required this.hasNextPage,
  });

  final List<T> docs;
  final int page;
  final int totalDocs;
  final bool hasNextPage;

  factory Paged.fromJson(Json j, T Function(Json) parse) {
    final docs = [
      for (final d in j['docs'] as List? ?? const []) parse(d as Json),
    ];
    return Paged(
      docs: docs,
      page: (_num(j['page']) ?? 1).toInt(),
      totalDocs: (_num(j['totalDocs']) ?? docs.length).toInt(),
      hasNextPage: j['hasNextPage'] as bool? ?? false,
    );
  }
}

class ChannelStat {
  const ChannelStat(this.orders, this.revenue);
  final int orders;
  final num revenue;
}

class TopItem {
  const TopItem(this.name, this.units, this.revenue);
  final String name;
  final int units;
  final num revenue;
}

class AnalyticsSummary {
  const AnalyticsSummary({
    required this.days,
    required this.revenue,
    required this.orders,
    required this.avgOrder,
    required this.unitsSold,
    required this.perChannel,
    required this.topItems,
    required this.buckets,
  });

  final int days;
  final num revenue;
  final int orders;
  final num avgOrder;
  final int unitsSold;
  final Map<Channel, ChannelStat> perChannel;
  final List<TopItem> topItems;

  /// Daily revenue, oldest first: (`YYYY-MM-DD`, revenue).
  final List<(String, num)> buckets;

  factory AnalyticsSummary.fromJson(Json j) {
    final channels = j['perChannel'] as Json? ?? const {};
    return AnalyticsSummary(
      days: (_num(j['days']) ?? 30).toInt(),
      revenue: _num(j['revenue']) ?? 0,
      orders: (_num(j['orders']) ?? 0).toInt(),
      avgOrder: _num(j['avgOrder']) ?? 0,
      unitsSold: (_num(j['unitsSold']) ?? 0).toInt(),
      perChannel: {
        for (final c in Channel.values)
          c: ChannelStat(
            (_num((channels[c.wire] as Json?)?['orders']) ?? 0).toInt(),
            _num((channels[c.wire] as Json?)?['revenue']) ?? 0,
          ),
      },
      topItems: [
        for (final t in j['topItems'] as List? ?? const [])
          TopItem(
            _str((t as Json)['name']),
            (_num(t['units']) ?? 0).toInt(),
            _num(t['revenue']) ?? 0,
          ),
      ],
      buckets: [
        for (final b in j['buckets'] as List? ?? const [])
          (_str((b as Json)['date']), _num(b['revenue']) ?? 0),
      ],
    );
  }
}

// ---- Shop (docs/products.md) ----

/// One pack of a shelf product as this branch has it.
class ShelfVariant {
  const ShelfVariant({
    required this.id,
    required this.label,
    required this.price,
    required this.enabled,
    required this.qty,
    required this.reserved,
    required this.free,
    required this.low,
    this.barcode = '',
    this.avgCost,
  });

  final String id;
  final String label;
  final num price;
  final bool enabled;

  /// On the shelf; [reserved] of them are held for accepted app orders.
  final int qty;
  final int reserved;
  final int free;
  final bool low;
  final String barcode;

  /// Average cost of one unit; sent to managers only (docs/shop-cost-and-reports.md).
  final num? avgCost;

  factory ShelfVariant.fromJson(Json j) => ShelfVariant(
    id: _str(j['id']),
    label: _str(j['label']),
    price: _num(j['price']) ?? 0,
    enabled: j['enabled'] != false,
    qty: (_num(j['qty']) ?? 0).toInt(),
    reserved: (_num(j['reserved']) ?? 0).toInt(),
    free: (_num(j['free']) ?? 0).toInt(),
    low: j['low'] == true,
    barcode: _str(j['barcode']),
    avgCost: _num(j['avgCost']),
  );
}

class ShelfProduct {
  const ShelfProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.active,
    required this.grindOptions,
    required this.variants,
  });

  final String id;
  final String name;
  final String category;
  final bool active;
  final List<String> grindOptions;
  final List<ShelfVariant> variants;

  factory ShelfProduct.fromJson(Json j) => ShelfProduct(
    id: _str(j['id']),
    name: _str(j['name']),
    category: _str(j['category']),
    active: j['active'] != false,
    grindOptions: [
      for (final g in j['grindOptions'] as List? ?? const [])
        if (g is String) g,
    ],
    variants: [
      for (final v in j['variants'] as List? ?? const [])
        if (v is Json) ShelfVariant.fromJson(v),
    ],
  );
}

/// How staff change a shelf count.
enum ShelfMove {
  receive('receive'),
  writeoff('writeoff'),
  adjust('adjust');

  const ShelfMove(this.wire);

  final String wire;
}

/// The shelf, and whether this person may see what goods cost.
class Shelf {
  const Shelf({required this.products, required this.canSeeCosts});

  final List<ShelfProduct> products;
  final bool canSeeCosts;
}
