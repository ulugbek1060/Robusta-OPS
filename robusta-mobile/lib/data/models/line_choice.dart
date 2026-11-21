import 'menu.dart';

/// What the customer chose for one drink: its size, options and a note for the
/// barista (docs/mobile-item-options.md). Sent with the cart line, kept as a
/// "usual", and (until the server stores choices) kept on the device.
class LineChoice {
  const LineChoice({this.sizeId, this.options = const {}, this.note = ''});

  final String? sizeId;

  /// Group id → chosen option ids.
  final Map<String, List<String>> options;
  final String note;

  bool get isEmpty =>
      sizeId == null && options.values.every((v) => v.isEmpty) && note.isEmpty;

  /// The chosen [item] size, or its default.
  SizeOption? sizeOf(MenuItem item) =>
      item.sizes.where((s) => s.id == sizeId).firstOrNull ?? item.defaultSize;

  bool isChosen(String groupId, String optionId) =>
      options[groupId]?.contains(optionId) ?? false;

  /// One unit's price: the size's price (or the item's) plus option extras.
  double unitPrice(MenuItem item, List<OptionGroup> groups) {
    var price = sizeOf(item)?.price ?? item.price;
    for (final g in groups) {
      for (final o in g.options) {
        if (isChosen(g.id, o.id)) price += o.priceDelta;
      }
    }
    return price;
  }

  /// Picks [optionId] in [group]: replaces the choice in a single group,
  /// toggles it in a multi group (up to its max).
  LineChoice toggle(OptionGroup group, String optionId) {
    final current = [...?options[group.id]];
    final List<String> next;
    if (group.multi) {
      if (current.contains(optionId)) {
        next = current..remove(optionId);
      } else if (group.max != null && current.length >= group.max!) {
        return this;
      } else {
        next = current..add(optionId);
      }
    } else if (current.contains(optionId) && !group.required) {
      next = const [];
    } else {
      next = [optionId];
    }
    return copyWith(options: {...options, group.id: next});
  }

  /// Fills each group left empty with its default option.
  LineChoice withDefaults(MenuItem item, List<OptionGroup> groups) {
    final filled = {...options};
    for (final g in groups) {
      final d = g.defaultOption;
      if ((filled[g.id]?.isEmpty ?? true) && d != null) filled[g.id] = [d.id];
    }
    return LineChoice(
      sizeId: sizeId ?? item.defaultSize?.id,
      options: filled,
      note: note,
    );
  }

  LineChoice copyWith({
    String? sizeId,
    Map<String, List<String>>? options,
    String? note,
  }) => LineChoice(
    sizeId: sizeId ?? this.sizeId,
    options: options ?? this.options,
    note: note ?? this.note,
  );

  /// The fields a cart line or usual carries.
  Map<String, Object> toJson() => {
    'sizeId': ?sizeId,
    if (options.isNotEmpty)
      'options': {
        for (final e in options.entries)
          if (e.value.isNotEmpty) e.key: e.value,
      },
    if (note.trim().isNotEmpty) 'note': note.trim(),
  };

  factory LineChoice.fromJson(Map<String, dynamic> j) => LineChoice(
    sizeId: j['sizeId'] as String?,
    options: {
      for (final e
          in (j['options'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: [for (final v in e.value as List) v as String],
    },
    note: j['note'] as String? ?? '',
  );

  @override
  bool operator ==(Object other) =>
      other is LineChoice &&
      other.sizeId == sizeId &&
      other.note == note &&
      _sameOptions(other.options, options);

  @override
  int get hashCode => Object.hash(
    sizeId,
    note,
    Object.hashAllUnordered([
      for (final e in options.entries)
        if (e.value.isNotEmpty)
          Object.hash(e.key, Object.hashAllUnordered(e.value)),
    ]),
  );

  static bool _sameOptions(
    Map<String, List<String>> a,
    Map<String, List<String>> b,
  ) {
    final keys = {...a.keys, ...b.keys};
    for (final k in keys) {
      final x = {...?a[k]};
      final y = {...?b[k]};
      if (x.length != y.length || !x.containsAll(y)) return false;
    }
    return true;
  }
}
