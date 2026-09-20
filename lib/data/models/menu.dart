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
  });

  final String id;
  final String name;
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
  );
}
