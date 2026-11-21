import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/strings.dart';
import '../data/models/cart.dart';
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

  void put(String menuItemId, LineChoice choice) =>
      _save({...state, menuItemId: choice});

  void remove(String menuItemId) {
    if (!state.containsKey(menuItemId)) return;
    _save({...state}..remove(menuItemId));
  }
}

/// The choices for each cart line, by line key (drink + size, see
/// [cartLineKey]). The server keeps the size but drops options and notes, so
/// the app keeps them here and writes them into the order note
/// (docs/mobile-item-options.md). Cleared with the cart.
class LineChoices extends _StoredChoices {
  @override
  String get key => 'cart_line_choices';

  @override
  Map<String, LineChoice> build() => _load();

  void clear() => _save(const {});

  /// Moves the choice kept for line [from] to line [to], now in [sizeId].
  void move(String from, String to, String? sizeId) {
    final c = state[from];
    if (c == null || from == to) return;
    _save({
      for (final e in state.entries)
        if (e.key != from) e.key: e.value,
      to: LineChoice(sizeId: sizeId, options: c.options, note: c.note),
    });
  }

  /// Lines up the kept choices with the server's [lines]. A line priced in
  /// another size than its choice says (the chosen one was switched off) takes
  /// over that choice, as does a line whose choice was kept under the drink's
  /// id alone by an older version of the app.
  void reconcile(List<CartLine> lines) {
    final keys = {for (final l in lines) l.key};
    final next = {...state};
    var changed = false;
    for (final l in lines) {
      // Shelf products carry no drink choices.
      if (l.isProduct) continue;
      var c = next[l.key];
      if (c == null) {
        final orphan = next.keys
            .where(
              (k) => !keys.contains(k) && menuItemIdOfKey(k) == l.menuItemId,
            )
            .firstOrNull;
        if (orphan != null) {
          c = next.remove(orphan);
          changed = true;
        }
      }
      if (c == null) continue;
      if (c.sizeId != l.sizeId) {
        c = LineChoice(sizeId: l.sizeId, options: c.options, note: c.note);
        changed = true;
      }
      next[l.key] = c;
    }
    if (changed) _save(next);
  }

  /// Forgets choices for lines no longer in the cart.
  void retain(Iterable<String> lineKeys) {
    final keep = lineKeys.toSet();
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
