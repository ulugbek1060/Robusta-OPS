import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/api/api_config.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'menu_editor_screen.dart';
import 'menu_item_screen.dart';

/// This branch's menu: the chain's items, which staff can only mark sold out
/// (or switch a size off), and the branch's own, which staff add and edit
/// (docs/branch-menu.md).
class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  String _query = '';
  String? _category;
  final _busy = <String>{};

  Future<void> _toggle(MenuItem m, bool on) async {
    final s = S.of(context);
    setState(() => _busy.add(m.id));
    try {
      await ref.read(menuProvider.notifier).setAvailable(m, on);
      if (mounted) showSnack(context, s.markedAvailable(m.name, on));
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(m.id));
    }
  }

  Future<void> _toggleSize(MenuItem m, MenuSize size, bool on) async {
    final s = S.of(context);
    if (on && !size.priced) {
      showSnack(context, s.sizeNeedsPrice(size.label), error: true);
      return;
    }
    final key = '${m.id}~${size.id}';
    setState(() => _busy.add(key));
    try {
      await ref.read(menuProvider.notifier).setSizeEnabled(m, size.id, on);
      if (mounted) showSnack(context, s.sizeSwitched(m.name, size.label, on));
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  /// "S 20 000 · L 25 000" for an item sold in sizes, else its one price —
  /// as this branch charges.
  static String _price(MenuItem m, AppLang lang) {
    final on = m.soldHere.enabledSizes;
    if (on.isEmpty) return money(m.soldHere.price, lang);
    return on.map((x) => '${x.label} ${money(x.price, lang)}').join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final menu = ref.watch(menuProvider);

    return Scaffold(
      appBar: AppBar(titleSpacing: AppSpace.page, title: Text(s.navMenu)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-menu-item',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<MenuItem>(builder: (_) => const MenuEditorScreen()),
        ),
        icon: const Icon(AppIcons.plus),
        label: Text(s.newMenuItem),
      ),
      body: menu.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorRetry(
          error: e,
          onRetry: () => ref.read(menuProvider.notifier).reload(),
        ),
        data: (items) {
          final live = items.where((m) => !m.archived).toList();
          final q = _query.trim().toLowerCase();
          final shown = live
              .where(
                (m) =>
                    (_category == null || m.category == _category) &&
                    (q.isEmpty ||
                        '${m.name} ${m.origin} ${s.category(m.category)}'
                            .toLowerCase()
                            .contains(q)),
              )
              .toList();
          final categories = [
            for (final c in menuCategories)
              if (live.any((m) => m.category == c)) c,
          ];

          return RefreshIndicator(
            onRefresh: () => ref.read(menuProvider.notifier).reload(),
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.x6l),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.sm,
                    AppSpace.page,
                    AppSpace.sm,
                  ),
                  child: SearchField(
                    hint: s.menuSearch,
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.page,
                    ),
                    children: [
                      for (final c in [null, ...categories])
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpace.sm),
                          child: ChoiceChip(
                            label: Text(
                              c == null ? s.allCategories : s.category(c),
                            ),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.sm,
                    AppSpace.page,
                    AppSpace.sm,
                  ),
                  child: Text(
                    s.menuHint,
                    style: sans(
                      fontSize: AppFont.body,
                      color: context.colors.muted,
                    ),
                  ),
                ),
                if (shown.isEmpty)
                  EmptyState(icon: AppIcons.coffee, text: s.menuEmpty),
                for (final m in shown)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.page,
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MenuItemScreen(id: m.id),
                      ),
                    ),
                    leading: _Thumb(url: ApiConfig.resolveImage(m.imageUrl)),
                    title: Text(
                      m.name,
                      style: sans(
                        fontSize: AppFont.title,
                        fontWeight: FontWeight.w600,
                        color: m.available
                            ? context.colors.ink
                            : context.colors.muted,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.listedHere ? _price(m, lang) : s.notSoldHere} · '
                          '${s.category(m.category)}'
                          '${m.editable ? ' · ${s.ownTag}' : ''}'
                          '${m.available ? '' : ' · ${s.unavailable}'}',
                          style: sans(
                            fontSize: AppFont.body,
                            color: m.available
                                ? context.colors.muted
                                : context.colors.danger,
                          ),
                        ),
                        // Only items the owner set up with sizes get the switches.
                        if (m.sizes.any((x) => x.priced))
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.xs),
                            child: Wrap(
                              spacing: AppSpace.xs,
                              children: [
                                // As sold at this branch: a size switched off
                                // here is off for this branch only.
                                for (final id in sizeIds)
                                  if (m.soldHere.size(id) case final size?)
                                    FilterChip(
                                      label: Text(size.label),
                                      tooltip: s.sizes,
                                      selected: size.enabled,
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      onSelected: _busy.contains('${m.id}~$id')
                                          ? null
                                          : (v) => _toggleSize(m, size, v),
                                    ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    trailing: Switch(
                      value: m.available,
                      onChanged: _busy.contains(m.id)
                          ? null
                          : (v) => _toggle(m, v),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    final placeholder = Container(
      width: size,
      height: size,
      color: context.colors.sage,
      child: Icon(
        AppIcons.coffee,
        color: context.colors.green,
        size: AppIcon.md,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: url == null
          ? placeholder
          : Image.network(
              url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
