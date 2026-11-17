import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_config.dart';
import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'menu_editor_screen.dart';
import 'photo_picker.dart';

/// One menu item as this branch sells it: photo, price, sizes and facts.
/// Staff switch the item and its sizes on or off here. The branch's own items
/// can also be edited, re-photographed and deleted; a chain item's details
/// are the owner's. Reads [menuProvider], so the list behind stays in step.
class MenuItemScreen extends ConsumerStatefulWidget {
  const MenuItemScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<MenuItemScreen> createState() => _MenuItemScreenState();
}

class _MenuItemScreenState extends ConsumerState<MenuItemScreen> {
  final _busy = <String>{};

  Future<void> _run(String key, Future<void> Function() action) async {
    final s = S.of(context);
    setState(() => _busy.add(key));
    try {
      await action();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  void _toggle(MenuItem m, bool on) {
    final s = S.of(context);
    _run(m.id, () async {
      await ref.read(menuProvider.notifier).setAvailable(m, on);
      if (mounted) showSnack(context, s.markedAvailable(m.name, on));
    });
  }

  void _toggleSize(MenuItem m, MenuSize size, bool on) {
    final s = S.of(context);
    if (on && !size.priced) {
      showSnack(context, s.sizeNeedsPrice(size.label), error: true);
      return;
    }
    _run('${m.id}~${size.id}', () async {
      await ref.read(menuProvider.notifier).setSizeEnabled(m, size.id, on);
      if (mounted) showSnack(context, s.sizeSwitched(m.name, size.label, on));
    });
  }

  void _edit(MenuItem item) => Navigator.of(context).push(
    MaterialPageRoute<MenuItem>(builder: (_) => MenuEditorScreen(item: item)),
  );

  Future<void> _replacePhoto(MenuItem item) async {
    final s = S.of(context);
    final file = await pickMenuPhoto(context);
    if (file == null || !mounted) return;
    await _run('photo', () async {
      await ref.read(menuProvider.notifier).setPhoto(item, file.path);
      if (mounted) showSnack(context, s.photoSaved);
    });
  }

  Future<void> _removePhoto(MenuItem item) => _run('photo', () async {
    final s = S.of(context);
    await ref.read(menuProvider.notifier).removePhoto(item);
    if (mounted) showSnack(context, s.photoRemoved);
  });

  Future<void> _delete(MenuItem item) async {
    final s = S.of(context);
    final ok = await confirm(
      context,
      title: s.deleteItem,
      body: s.deleteItemAsk(item.name),
      yes: s.delete,
      danger: true,
    );
    if (!ok || !mounted) return;
    await _run(item.id, () async {
      await ref.read(menuProvider.notifier).delete(item);
      if (!mounted) return;
      showSnack(context, s.removedFromMenu(item.name));
      Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final menu = ref.watch(menuProvider);
    final item = menu.value?.where((m) => m.id == widget.id).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(item?.name ?? ''),
        actions: [
          if (item != null && item.editable) ...[
            IconButton(
              tooltip: s.edit,
              icon: const Icon(AppIcons.pencil),
              onPressed: () => _edit(item),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => switch (v) {
                'photo' => _replacePhoto(item),
                'unphoto' => _removePhoto(item),
                _ => _delete(item),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'photo',
                  child: Text(
                    item.imageUrl.isEmpty ? s.choosePhoto : s.replacePhoto,
                  ),
                ),
                if (item.imageUrl.isNotEmpty)
                  PopupMenuItem(value: 'unphoto', child: Text(s.removePhoto)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    s.deleteItem,
                    style: TextStyle(color: context.colors.danger),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: switch (menu) {
        AsyncValue(value: final _?) when item == null => EmptyState(
          icon: AppIcons.coffee,
          text: s.itemGone,
        ),
        AsyncValue(value: _?) => _body(context, item!),
        AsyncError(:final error) => ErrorRetry(
          error: error,
          onRetry: () => ref.read(menuProvider.notifier).reload(),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _body(BuildContext context, MenuItem item) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final here = item.soldHere;
    final sized = item.sizes.any((x) => x.priced);
    final facts = [
      if (item.roast.isNotEmpty) (s.roast, item.roast),
      if (item.origin.isNotEmpty) (s.origin, item.origin),
      if (item.caffeineMg case final n? when n > 0) (s.caffeine, s.mg(n)),
      if (item.calories case final n? when n > 0) (s.calories, s.kcal(n)),
      if (item.prepMinutes case final n? when n > 0) (s.prepTime, s.minutes(n)),
    ];

    return RefreshIndicator(
      onRefresh: () => ref.read(menuProvider.notifier).reload(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.x7l,
        ),
        children: [
          _Photo(url: ApiConfig.resolveImage(item.imageUrl)),
          const SizedBox(height: AppSpace.x3l),
          Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            children: [
              Tag(s.category(item.category)),
              Tag(item.editable ? s.ownTag : s.chainTag, tone: TagTone.muted),
              if (!item.listedHere)
                Tag(s.notSoldHere, tone: TagTone.muted)
              else if (!item.available)
                Tag(s.unavailable, tone: TagTone.danger),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(item.name, style: display(AppFont.h1)),
          if (item.listedHere && !sized) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(
              money(here.price, lang),
              style: display(AppFont.h3, color: context.colors.forest),
            ),
          ],
          const SizedBox(height: AppSpace.x5l),
          Panel(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x3l,
              AppSpace.md,
              AppSpace.md,
              AppSpace.md,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.inStockHere,
                        style: sans(
                          fontSize: AppFont.title,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpace.hair),
                      Text(
                        s.inStockHint,
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Switch(
                  value: item.available,
                  onChanged: _busy.contains(item.id)
                      ? null
                      : (v) => _toggle(item, v),
                ),
              ],
            ),
          ),
          if (sized) ...[
            const SizedBox(height: AppSpace.x5l),
            Text(s.sizes.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.xxs),
            Text(
              s.sizesHint,
              style: sans(fontSize: AppFont.body, color: context.colors.muted),
            ),
            const SizedBox(height: AppSpace.sm),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
              child: Column(
                children: [
                  for (final id in sizeIds)
                    // As sold at this branch: off here is off here only.
                    if (here.size(id) case final size?)
                      _SizeRow(
                        size: size,
                        lang: lang,
                        busy: _busy.contains('${item.id}~$id'),
                        onChanged: (v) => _toggleSize(item, size, v),
                      ),
                ],
              ),
            ),
          ],
          if (item.description.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x5l),
            Text(s.itemDescription.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.sm),
            Text(
              item.description,
              style: sans(fontSize: AppFont.bodyLg, height: 1.45),
            ),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x5l),
            Text(s.details.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.sm),
            Panel(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x3l,
                vertical: AppSpace.xs,
              ),
              child: Column(
                children: [
                  for (final (i, (label, value)) in facts.indexed) ...[
                    if (i > 0) Divider(height: 1, color: context.colors.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.lg,
                      ),
                      child: Row(
                        children: [
                          Text(
                            label,
                            style: sans(
                              fontSize: AppFont.bodyMd,
                              color: context.colors.muted,
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Text(
                              value,
                              textAlign: TextAlign.right,
                              style: sans(
                                fontSize: AppFont.bodyMd,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpace.x5l),
          Text(
            item.editable ? s.ownItemHint : s.chainReadonly,
            style: sans(fontSize: AppFont.body, color: context.colors.muted),
          ),
          if (item.ingredients.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x5l),
            Text(s.ingredients.toUpperCase(), style: overline(context)),
            const SizedBox(height: AppSpace.sm),
            for (final i in item.ingredients)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        i.name,
                        style: sans(fontSize: AppFont.bodyMd),
                      ),
                    ),
                    Text(
                      i.amount,
                      style: sans(
                        fontSize: AppFont.bodyMd,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One size: its label, volume and price, with a switch for this branch.
class _SizeRow extends StatelessWidget {
  const _SizeRow({
    required this.size,
    required this.lang,
    required this.busy,
    required this.onChanged,
  });

  final MenuSize size;
  final AppLang lang;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = S(lang);
    final c = context.colors;
    final on = size.enabled;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x3l,
        AppSpace.xs,
        AppSpace.md,
        AppSpace.xs,
      ),
      child: Row(
        children: [
          Container(
            width: AppSize.rowIcon,
            height: AppSize.rowIcon,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? c.sage : c.page,
              shape: BoxShape.circle,
              border: on ? null : Border.all(color: c.line),
            ),
            child: Text(
              size.label,
              style: sans(
                fontSize: AppFont.title,
                fontWeight: FontWeight.w700,
                color: on ? c.forest : c.muted,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  size.priced ? money(size.price, lang) : s.noPriceYet,
                  style: sans(
                    fontSize: AppFont.title,
                    fontWeight: FontWeight.w600,
                    color: on ? c.ink : c.muted,
                  ),
                ),
                if (size.volumeMl case final v? when v > 0)
                  Text(
                    s.ml(v),
                    style: sans(fontSize: AppFont.body, color: c.muted),
                  ),
              ],
            ),
          ),
          Switch(value: on, onChanged: busy ? null : onChanged),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: context.colors.sage,
      alignment: Alignment.center,
      child: Icon(
        AppIcons.coffee,
        color: context.colors.green,
        size: AppIcon.xxl,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: url == null
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
