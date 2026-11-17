import '../../core/i18n/app_lang.dart';

/// What kind of shelf product it is (docs/products.md).
enum ShopCategory {
  beans('beans', 'Coffee beans', 'Kofe donachalari', 'Кофе в зёрнах'),
  ground('ground', 'Ground coffee', 'Maydalangan kofe', 'Молотый кофе'),
  drip('drip', 'Drip bags', 'Drip-paketlar', 'Дрип-пакеты'),
  capsules('capsules', 'Capsules', 'Kapsulalar', 'Капсулы'),
  instant('instant', 'Instant coffee', 'Eruvchan kofe', 'Растворимый кофе'),
  accessories('accessories', 'Accessories', 'Aksessuarlar', 'Аксессуары');

  const ShopCategory(this.wire, this.en, this.uz, this.ru);

  final String wire;
  final String en;
  final String uz;
  final String ru;

  String labelIn(AppLang lang) => switch (lang) {
    AppLang.en => en,
    AppLang.uz => uz,
    AppLang.ru => ru,
  };

  static ShopCategory? parse(String? s) =>
      values.where((c) => c.wire == s).firstOrNull;
}

/// One way the customer can have the beans ground; the server sends its label
/// in every language.
class GrindOption {
  const GrindOption({required this.id, required this.labels});

  final String id;
  final Map<String, String> labels;

  String labelIn(AppLang lang) => labels[lang.code] ?? labels['en'] ?? id;

  factory GrindOption.fromJson(Map<String, dynamic> j) => GrindOption(
    id: j['id'] as String? ?? '',
    labels: {
      for (final e
          in (j['labels'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: e.value as String? ?? '',
      if (j['labels'] == null) 'en': j['label'] as String? ?? '',
    },
  );
}

/// A pack size: "250 g", "1 kg", "10 pcs". [inStock] is null when no branch
/// is chosen yet, so nothing is known about the shelf.
class ShopVariant {
  const ShopVariant({
    required this.id,
    required this.label,
    required this.price,
    this.weightG,
    this.inStock,
    this.lowStock = false,
  });

  final String id;
  final String label;
  final double price;
  final int? weightG;
  final bool? inStock;
  final bool lowStock;

  bool get soldOut => inStock == false;

  factory ShopVariant.fromJson(Map<String, dynamic> j) => ShopVariant(
    id: j['id'] as String? ?? '',
    label: j['label'] as String? ?? '',
    price: (j['price'] as num?)?.toDouble() ?? 0,
    weightG: (j['weightG'] as num?)?.toInt(),
    inStock: j['inStock'] as bool?,
    lowStock: j['lowStock'] as bool? ?? false,
  );
}

class ShopProduct {
  const ShopProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.variants,
    this.description = '',
    this.imageUrl = '',
    this.imageUrls = const [],
    this.origin = '',
    this.process = '',
    this.roast = '',
    this.arabicaPercent,
    this.tasteNotes = const [],
    this.scaScore,
    this.grindOptions = const [],
    this.priceFrom = 0,
    this.inStock,
  });

  final String id;
  final String name;
  final ShopCategory? category;
  final String description;
  final String imageUrl;
  final List<String> imageUrls;
  final String origin;
  final String process;
  final String roast;
  final num? arabicaPercent;
  final List<String> tasteNotes;
  final num? scaScore;
  final List<GrindOption> grindOptions;
  final List<ShopVariant> variants;
  final double priceFrom;

  /// Whether the chosen branch has any of it; null before a branch is chosen.
  final bool? inStock;

  bool get soldOut => inStock == false;

  /// Whole beans when offered, else the first grind; null when there is no choice.
  GrindOption? get defaultGrind =>
      grindOptions.where((g) => g.id == 'whole').firstOrNull ??
      grindOptions.firstOrNull;

  /// The first variant the shelf has (or the first at all).
  ShopVariant? get defaultVariant =>
      variants.where((v) => !v.soldOut).firstOrNull ?? variants.firstOrNull;

  factory ShopProduct.fromJson(Map<String, dynamic> j) => ShopProduct(
    id: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    category: ShopCategory.parse(j['category'] as String?),
    description: j['description'] as String? ?? '',
    imageUrl: j['imageUrl'] as String? ?? '',
    imageUrls: [
      for (final u in j['imageUrls'] as List? ?? const [])
        if (u is String) u,
    ],
    origin: j['origin'] as String? ?? '',
    process: j['process'] as String? ?? '',
    roast: j['roast'] as String? ?? '',
    arabicaPercent: j['arabicaPercent'] as num?,
    tasteNotes: [
      for (final n in j['tasteNotes'] as List? ?? const [])
        if (n is String) n,
    ],
    scaScore: j['scaScore'] as num?,
    grindOptions: [
      for (final g in j['grindOptions'] as List? ?? const [])
        if (g is Map<String, dynamic>) GrindOption.fromJson(g),
    ],
    variants: [
      for (final v in j['variants'] as List? ?? const [])
        if (v is Map<String, dynamic>) ShopVariant.fromJson(v),
    ],
    priceFrom: (j['priceFrom'] as num?)?.toDouble() ?? 0,
    inStock: j['inStock'] as bool?,
  );
}

/// A branch that has the product now, with the variants it has.
class ProductAtBranch {
  const ProductAtBranch({
    required this.branchId,
    required this.name,
    required this.address,
    required this.isOpen,
    required this.variants,
  });

  final String branchId;
  final String name;
  final String address;
  final bool isOpen;
  final List<ShopVariant> variants;

  factory ProductAtBranch.fromJson(Map<String, dynamic> j) => ProductAtBranch(
    branchId: j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    address: j['address'] as String? ?? '',
    isOpen: j['isOpen'] as bool? ?? false,
    variants: [
      for (final v in j['variants'] as List? ?? const [])
        if (v is Map<String, dynamic>) ShopVariant.fromJson(v),
    ],
  );
}
