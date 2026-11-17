import 'menu.dart' show Branch;

/// A cart line's identity: the drink and its size. The same drink in two sizes
/// is two lines (`latte~s`, `latte~l`); a one-price item is just its id. Matches
/// the server's `lineId`.
String cartLineKey(String menuItemId, String? sizeId) =>
    sizeId == null ? menuItemId : '$menuItemId~$sizeId';

/// The menu item id of a [cartLineKey].
String menuItemIdOfKey(String key) => key.split('~').first;

/// A line as the app sends it with `PUT /cart`.
class CartDraft {
  const CartDraft({required this.menuItemId, required this.qty, this.sizeId});

  final String menuItemId;
  final String? sizeId;
  final int qty;

  String get key => cartLineKey(menuItemId, sizeId);

  CartDraft withQty(int qty) =>
      CartDraft(menuItemId: menuItemId, sizeId: sizeId, qty: qty);
}

class CartLine {
  const CartLine({
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.qty,
    required this.lineTotal,
    this.imageUrl = '',
    this.lineId,
    this.sizeId,
    this.sizeLabel,
    this.optionNames = const [],
    this.note = '',
  });

  final String menuItemId;
  final String name;

  /// Unit price, including the size and any option extras.
  final double price;
  final int qty;
  final double lineTotal;
  final String imageUrl;

  /// The server's id for this line, once it sends one (docs/mobile-item-options.md).
  final String? lineId;

  /// The size the server priced this line in (`s`, `m`, `l`), when the item has sizes.
  final String? sizeId;

  /// The chosen size's label ("M"), when the server sends sizes.
  final String? sizeLabel;

  /// The chosen options, as the server names them ("Kam").
  final List<String> optionNames;

  /// This drink's note for the barista.
  final String note;

  /// This line's identity: the drink and its size (see [cartLineKey]).
  String get key => lineId ?? cartLineKey(menuItemId, sizeId);

  /// Whether the server returned this line's options and note itself. Until
  /// it does, the app keeps them on the device (see LineChoices). The size is
  /// kept by the server already ([sizeId]).
  bool get serverHasChoices => optionNames.isNotEmpty || note.isNotEmpty;

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
    menuItemId: j['menuItemId'] as String,
    name: j['name'] as String? ?? '',
    price: (j['price'] as num?)?.toDouble() ?? 0,
    qty: (j['qty'] as num?)?.toInt() ?? 0,
    lineTotal: (j['lineTotal'] as num?)?.toDouble() ?? 0,
    imageUrl: j['imageUrl'] as String? ?? '',
    lineId: j['lineId'] as String?,
    sizeId: j['sizeId'] as String?,
    sizeLabel: (j['size'] as Map<String, dynamic>?)?['label'] as String?,
    optionNames: [
      for (final o in j['options'] as List? ?? const [])
        if (o is Map<String, dynamic>) o['name'] as String? ?? '',
    ],
    note: j['note'] as String? ?? '',
  );
}

/// `notAtBranch`: still on the menu, but the cart's branch does not sell it.
enum RemovedReason { unavailable, notFound, notAtBranch }

/// A stored line that can no longer be sold. It stays in the server cart and comes back
/// if the item returns to the menu.
class RemovedLine {
  const RemovedLine({
    required this.menuItemId,
    required this.name,
    required this.reason,
  });

  final String menuItemId;
  final String name;
  final RemovedReason reason;

  factory RemovedLine.fromJson(Map<String, dynamic> j) => RemovedLine(
    menuItemId: j['menuItemId'] as String,
    name: j['name'] as String? ?? '',
    reason: switch (j['reason']) {
      'not_found' => RemovedReason.notFound,
      'not_at_branch' => RemovedReason.notAtBranch,
      _ => RemovedReason.unavailable,
    },
  );
}

class Cart {
  const Cart({
    this.branchId,
    this.branch,
    this.lines = const [],
    this.total = 0,
    this.removed = const [],
    this.prepMinutes = 5,
  });

  final String? branchId;

  /// The chosen branch's details (name, hours, `isOpen`), or `null` when none is chosen yet,
  /// or when the chosen one has since been archived. Set with `PUT /cart/branch`.
  final Branch? branch;
  final List<CartLine> lines;
  final double total;
  final List<RemovedLine> removed;

  /// Minutes the branch needs to make these items: "Now" is ready after this.
  final int prepMinutes;

  bool get isEmpty => lines.isEmpty;
  int get itemCount => lines.fold(0, (sum, l) => sum + l.qty);

  /// At least one item, a branch chosen, and that branch open.
  bool get canOrder => lines.isNotEmpty && (branch?.isOpen ?? false);

  /// How many of [menuItemId] are in the cart, all sizes together.
  int qtyOf(String menuItemId) =>
      linesOf(menuItemId).fold(0, (sum, l) => sum + l.qty);

  /// The lines of [menuItemId] — one per size.
  Iterable<CartLine> linesOf(String menuItemId) =>
      lines.where((l) => l.menuItemId == menuItemId);

  factory Cart.fromJson(Map<String, dynamic> j) => Cart(
    branchId: j['branchId'] as String?,
    branch: j['branch'] is Map<String, dynamic>
        ? Branch.fromJson(j['branch'] as Map<String, dynamic>)
        : null,
    lines: [
      for (final l in j['lines'] as List? ?? const [])
        CartLine.fromJson(l as Map<String, dynamic>),
    ],
    total: (j['total'] as num?)?.toDouble() ?? 0,
    removed: [
      for (final r in j['removed'] as List? ?? const [])
        RemovedLine.fromJson(r as Map<String, dynamic>),
    ],
    prepMinutes: (j['prepMinutes'] as num?)?.round() ?? 5,
  );
}
