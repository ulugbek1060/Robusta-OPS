enum MenuCategory {
  coffee('Coffee'),
  tea('Tea'),
  pastry('Pastry'),
  food('Food'),
  other('Other');

  const MenuCategory(this.label);

  /// The exact value the API uses for the `category` query and in responses.
  final String label;

  static MenuCategory? fromLabel(String? s) =>
      values.where((c) => c.label == s).firstOrNull;
}

class Ingredient {
  const Ingredient({required this.name, required this.amount});

  final String name;
  final String amount;

  factory Ingredient.fromJson(Map<String, dynamic> j) => Ingredient(
    name: j['name'] as String? ?? '',
    amount: j['amount'] as String? ?? '',
  );
}

/// One size of a drink (docs/mobile-item-options.md). [price] is the full
/// price of that size, not a difference.
class SizeOption {
  const SizeOption({
    required this.id,
    required this.label,
    required this.price,
    this.volumeMl,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final double price;
  final int? volumeMl;
  final bool isDefault;

  factory SizeOption.fromJson(Map<String, dynamic> j) => SizeOption(
    id: j['id'] as String,
    label: j['label'] as String? ?? '',
    price: (j['price'] as num?)?.toDouble() ?? 0,
    volumeMl: (j['volumeMl'] as num?)?.toInt(),
    isDefault: j['default'] as bool? ?? false,
  );
}

/// One choice in an [OptionGroup], e.g. "Less" sugar or oat milk.
class ItemOption {
  const ItemOption({
    required this.id,
    required this.name,
    this.priceDelta = 0,
    this.isDefault = false,
  });

  final String id;
  final String name;

  /// Added to the size price, per unit.
  final double priceDelta;
  final bool isDefault;

  factory ItemOption.fromJson(Map<String, dynamic> j) => ItemOption(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    priceDelta: (j['priceDelta'] as num?)?.toDouble() ?? 0,
    isDefault: j['default'] as bool? ?? false,
  );
}

/// A set of options for a drink: sugar level (pick one), extras (pick some).
class OptionGroup {
  const OptionGroup({
    required this.id,
    required this.name,
    required this.options,
    this.multi = false,
    this.required = false,
    this.max,
  });

  final String id;
  final String name;
  final List<ItemOption> options;

  /// `multi`: pick up to [max]; otherwise pick at most one.
  final bool multi;
  final bool required;
  final int? max;

  ItemOption? get defaultOption =>
      options.where((o) => o.isDefault).firstOrNull;

  factory OptionGroup.fromJson(Map<String, dynamic> j) => OptionGroup(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    multi: j['type'] == 'multi',
    required: j['required'] as bool? ?? false,
    max: (j['max'] as num?)?.toInt(),
    options: [
      for (final o in j['options'] as List? ?? const [])
        ItemOption.fromJson(o as Map<String, dynamic>),
    ],
  );
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.description = '',
    this.roast,
    this.origin,
    this.caffeineMg,
    this.calories,
    this.prepMinutes,
    this.ingredients = const [],
    this.imageUrl = '',
    this.sizes = const [],
    this.optionGroups = const [],
  });

  final String id;
  final String name;
  final MenuCategory? category;
  final double price;
  final String description;
  final String? roast;
  final String? origin;
  final int? caffeineMg;
  final int? calories;
  final int? prepMinutes;
  final List<Ingredient> ingredients;

  /// Server path, `""` when there is no photo. Use `ApiConfig.resolveImage`.
  final String imageUrl;

  /// Sizes to choose from; empty when the item has one size (or the server
  /// does not send sizes yet).
  final List<SizeOption> sizes;

  /// Option groups from the server (sugar, milk, extras); empty when none.
  final List<OptionGroup> optionGroups;

  SizeOption? get defaultSize =>
      sizes.where((s) => s.isDefault).firstOrNull ?? sizes.firstOrNull;

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    category: MenuCategory.fromLabel(j['category'] as String?),
    price: (j['price'] as num?)?.toDouble() ?? 0,
    description: j['description'] as String? ?? '',
    roast: j['roast'] as String?,
    origin: j['origin'] as String?,
    caffeineMg: (j['caffeineMg'] as num?)?.toInt(),
    calories: (j['calories'] as num?)?.toInt(),
    prepMinutes: (j['prepMinutes'] as num?)?.toInt(),
    ingredients: [
      for (final i in j['ingredients'] as List? ?? const [])
        Ingredient.fromJson(i as Map<String, dynamic>),
    ],
    imageUrl: j['imageUrl'] as String? ?? '',
    sizes: [
      for (final x in j['sizes'] as List? ?? const [])
        SizeOption.fromJson(x as Map<String, dynamic>),
    ],
    optionGroups: [
      for (final g in j['optionGroups'] as List? ?? const [])
        OptionGroup.fromJson(g as Map<String, dynamic>),
    ],
  );
}

class Branch {
  const Branch({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.lat,
    required this.lng,
    required this.opensAt,
    required this.closesAt,
    required this.isOpen,
    this.logoUrl = '',
    this.coverUrl = '',
    this.bio = '',
  });

  final String id;
  final String name;

  /// Server paths (`/uploads/…`), `""` when not set. Use `ApiConfig.resolveImage`.
  final String logoUrl;
  final String coverUrl;

  /// A few words about the branch, `""` when the owner wrote none.
  final String bio;
  final String address;
  final String phone;
  final double? lat;
  final double? lng;
  final String opensAt; // HH:mm
  final String closesAt; // HH:mm
  final bool isOpen;

  factory Branch.fromJson(Map<String, dynamic> j) => Branch(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    address: j['address'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    opensAt: j['opensAt'] as String? ?? '',
    closesAt: j['closesAt'] as String? ?? '',
    isOpen: j['isOpen'] as bool? ?? false,
    logoUrl: j['logoUrl'] as String? ?? '',
    coverUrl: j['coverUrl'] as String? ?? '',
    bio: j['bio'] as String? ?? '',
  );
}

/// One drink in the "Top sellers" row: [top] when it earned its place by
/// sales ([sold] units in 30 days), false when the system picked it because
/// too little has sold yet.
class TopSeller {
  const TopSeller({required this.item, required this.top, required this.sold});

  final MenuItem item;
  final bool top;
  final int sold;
}
