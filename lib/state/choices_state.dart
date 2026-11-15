import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/strings.dart';
import '../data/models/line_choice.dart';
import '../data/models/menu.dart';
import 'app_state.dart';
import 'session.dart';

/// A map of menu item id → [LineChoice], kept in SharedPreferences under [key].
abstract class _StoredChoices extends Notifier<Map<String, LineChoice>> {
  String get key;

  Map<String, LineChoice> _load() {
    final raw = ref.read(prefsProvider).getString(key);
    if (raw == null) return const {};
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final e in j.entries)
          e.key: LineChoice.fromJson(e.value as Map<String, dynamic>),
      };
    } catch (_) {
      return const {};
    }
  }

  void _save(Map<String, LineChoice> next) {
    state = next;
    ref
        .read(prefsProvider)
        .setString(
          key,
          jsonEncode({for (final e in next.entries) e.key: e.value.toJson()}),
        );
  }

  /// Takes the size the server actually priced each line in — it falls back
  /// to the default when a chosen size is switched off — so the next cart
  /// update does not send a size that is no longer sold.
  void syncSizes(Map<String, String> sizeByItem) {
    var next = state;
    for (final e in sizeByItem.entries) {
      final current = next[e.key];
      if (current != null && current.sizeId != e.value) {
        next = {...next, e.key: current.copyWith(sizeId: e.value)};
      }
    }
    if (!identical(next, state)) _save(next);
  }

  void put(String menuItemId, LineChoice choice) =>
      _save({...state, menuItemId: choice});

  void remove(String menuItemId) {
    if (!state.containsKey(menuItemId)) return;
    _save({...state}..remove(menuItemId));
  }
}

/// The choices for each drink in the cart. The current server keeps one line
/// per drink and drops its choices, so the app keeps them here and writes them
/// into the order note (docs/mobile-item-options.md). Cleared with the cart.
class LineChoices extends _StoredChoices {
  @override
  String get key => 'cart_line_choices';

  @override
  Map<String, LineChoice> build() => _load();

  void clear() => _save(const {});

  /// Clears a kept size that [menu] no longer sells, so the server picks the
  /// default. Items missing from [menu] are left alone.
  void dropUnsoldSizes(List<MenuItem> menu) {
    final byId = {for (final m in menu) m.id: m};
    var changed = false;
    final next = <String, LineChoice>{};
    for (final e in state.entries) {
      final item = byId[e.key];
      final c = e.value;
      if (item != null &&
          c.sizeId != null &&
          !item.sizes.any((x) => x.id == c.sizeId)) {
        next[e.key] = LineChoice(options: c.options, note: c.note);
        changed = true;
      } else {
        next[e.key] = c;
      }
    }
    if (changed) _save(next);
  }

  /// Forgets choices for drinks no longer in the cart.
  void retain(Iterable<String> menuItemIds) {
    final keep = menuItemIds.toSet();
    if (state.keys.every(keep.contains)) return;
    _save({
      for (final e in state.entries)
        if (keep.contains(e.key)) e.key: e.value,
    });
  }
}

final lineChoicesProvider =
    NotifierProvider<LineChoices, Map<String, LineChoice>>(LineChoices.new);

/// "Save as my usual": one remembered set of choices per drink, kept per
/// account on the device until `/me/usuals` exists (docs/mobile-item-options.md).
class Usuals extends _StoredChoices {
  @override
  String get key =>
      'usuals_${ref.read(sessionProvider).profile?.id ?? 'guest'}';

  @override
  Map<String, LineChoice> build() {
    ref.watch(sessionProvider.select((s) => s.profile?.id));
    return _load();
  }
}

final usualsProvider = NotifierProvider<Usuals, Map<String, LineChoice>>(
  Usuals.new,
);

/// The option groups offered for [item]: the server's, or, until the server
/// sends any, a free sugar choice for coffee and tea.
List<OptionGroup> drinkOptionGroups(MenuItem item, S s) {
  if (item.optionGroups.isNotEmpty) return item.optionGroups;
  final drink =
      item.category == MenuCategory.coffee || item.category == MenuCategory.tea;
  if (!drink) return const [];
  return [
    OptionGroup(
      id: 'sugar',
      name: s.sugar,
      required: true,
      options: [
        ItemOption(id: 'none', name: s.sugarNone),
        ItemOption(id: 'less', name: s.sugarLess),
        ItemOption(id: 'regular', name: s.sugarRegular, isDefault: true),
        ItemOption(id: 'more', name: s.sugarMore),
      ],
    ),
  ];
}

/// "M · Sugar: Less · "No ice"": [choice] for [item] in words, leaving out
/// defaults so a plain drink reads as just its name. [sizeLabel] overrides the
/// size (the server's, which wins); [withSize] false leaves the size out.
String choiceSummary(
  MenuItem item,
  LineChoice choice,
  S s, {
  bool withSize = true,
  String? sizeLabel,
}) {
  final parts = <String>[];
  final size = sizeLabel ?? choice.sizeOf(item)?.label;
  if (withSize && size != null && item.sizes.length > 1) parts.add(size);
  for (final g in drinkOptionGroups(item, s)) {
    final picked = [
      for (final o in g.options)
        if (choice.isChosen(g.id, o.id) && !o.isDefault) o.name,
    ];
    if (picked.isNotEmpty) parts.add('${g.name}: ${picked.join(', ')}');
  }
  if (choice.note.trim().isNotEmpty) parts.add('"${choice.note.trim()}"');
  return parts.join(' · ');
}
