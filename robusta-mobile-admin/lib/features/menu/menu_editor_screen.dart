import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_config.dart';
import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'photo_picker.dart';

/// Adds or edits one of this branch's own menu items (docs/branch-menu.md),
/// with the same fields as the web panel's editor. A photo picked for a new
/// item is uploaded once the item exists. Pops with the saved item.
class MenuEditorScreen extends ConsumerStatefulWidget {
  const MenuEditorScreen({super.key, this.item});

  /// Null for a new item.
  final MenuItem? item;

  @override
  ConsumerState<MenuEditorScreen> createState() => _MenuEditorScreenState();
}

/// One S/M/L row as typed in.
class _SizeRow {
  _SizeRow(this.id, MenuSize? size)
    : enabled = size?.enabled ?? false,
      price = TextEditingController(
        text: size != null && size.price > 0 ? '${size.price.round()}' : '',
      ),
      volume = TextEditingController(
        text: size?.volumeMl != null ? '${size!.volumeMl!.round()}' : '',
      );

  final String id;
  bool enabled;
  final TextEditingController price;
  final TextEditingController volume;

  int? get priceValue => int.tryParse(price.text.trim());
  int? get volumeValue => int.tryParse(volume.text.trim());

  void dispose() {
    price.dispose();
    volume.dispose();
  }
}

class _IngredientRow {
  _IngredientRow([Ingredient? i])
    : name = TextEditingController(text: i?.name ?? ''),
      amount = TextEditingController(text: i?.amount ?? '');

  final TextEditingController name;
  final TextEditingController amount;

  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _MenuEditorScreenState extends ConsumerState<MenuEditorScreen> {
  late final MenuItem? _item = widget.item;
  late final _name = TextEditingController(text: _item?.name ?? '');
  late final _price = TextEditingController(
    text: _item != null && _item.price > 0 ? '${_item.price.round()}' : '',
  );
  late final _description = TextEditingController(
    text: _item?.description ?? '',
  );
  late final _origin = TextEditingController(text: _item?.origin ?? '');
  late final _caffeine = _countField(_item?.caffeineMg);
  late final _calories = _countField(_item?.calories);
  late final _prep = _countField(_item?.prepMinutes);
  late String _category = _item?.category ?? menuCategories.first;
  late String _roast = _item?.roast ?? '';
  late bool _available = _item?.available ?? true;
  late final List<_SizeRow> _sizes = [
    for (final id in sizeIds) _SizeRow(id, _item?.size(id)),
  ];
  late final List<_IngredientRow> _ingredients = [
    for (final i in _item?.ingredients ?? const <Ingredient>[])
      _IngredientRow(i),
  ];

  /// A photo picked here but not uploaded yet.
  File? _photo;
  String? _error;
  bool _busy = false;

  static TextEditingController _countField(num? v) =>
      TextEditingController(text: v == null ? '' : '${v.round()}');

  @override
  void dispose() {
    for (final c in [
      _name,
      _price,
      _description,
      _origin,
      _caffeine,
      _calories,
      _prep,
    ]) {
      c.dispose();
    }
    for (final r in _sizes) {
      r.dispose();
    }
    for (final r in _ingredients) {
      r.dispose();
    }
    super.dispose();
  }

  bool get _sized => _sizes.any((r) => r.enabled);

  /// The size whose price lists show: M when it is on, else the first on.
  String? get _defaultSize {
    final on = [
      for (final r in _sizes)
        if (r.enabled) r.id,
    ];
    if (on.isEmpty) return null;
    return on.contains('m') ? 'm' : on.first;
  }

  int? _count(TextEditingController c) => int.tryParse(c.text.trim());

  /// The draft, or null after setting [_error].
  MenuItemDraft? _draft(S s) {
    final name = _name.text.trim();
    final price = _count(_price);
    if (name.isEmpty || (!_sized && (price == null || price <= 0))) {
      _error = s.priceRequired;
      return null;
    }
    for (final r in _sizes) {
      if (r.enabled && (r.priceValue ?? 0) <= 0) {
        _error = s.sizePriceRequired(sizeLabel(r.id));
        return null;
      }
    }
    return MenuItemDraft(
      name: name,
      category: _category,
      price: _sized ? null : price,
      sizes: [
        // A size with a price or a volume is kept even while it is off, so
        // switching it back on later keeps its price.
        for (final r in _sizes)
          if (r.enabled || (r.priceValue ?? 0) > 0 || r.volumeValue != null)
            MenuSize(
              id: r.id,
              enabled: r.enabled,
              price: r.priceValue ?? 0,
              volumeMl: r.volumeValue,
            ),
      ],
      description: _description.text.trim(),
      roast: _roast,
      origin: _origin.text.trim(),
      caffeineMg: _count(_caffeine),
      calories: _count(_calories),
      prepMinutes: _count(_prep),
      ingredients: [
        for (final r in _ingredients)
          if (r.name.text.trim().isNotEmpty)
            Ingredient(r.name.text.trim(), r.amount.text.trim()),
      ],
      available: _available,
    );
  }

  Future<void> _save() async {
    final s = S.of(context);
    final draft = _draft(s);
    if (draft == null) {
      setState(() {});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final menu = ref.read(menuProvider.notifier);
    try {
      var saved = _item == null
          ? await menu.create(draft)
          : await menu.edit(_item, draft);
      if (_photo case final photo?) {
        saved = await menu.setPhoto(saved, photo.path);
      }
      if (!mounted) return;
      showSnack(
        context,
        _item == null ? s.addedHere(saved.name) : s.updatedHere(saved.name),
      );
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPhoto() async {
    final file = await pickMenuPhoto(context);
    if (file != null && mounted) setState(() => _photo = file);
  }

  Widget _countInput(TextEditingController c, String label) => TextField(
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
  );

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.colors;
    final existingPhoto = ApiConfig.resolveImage(_item?.imageUrl ?? '');

    return Scaffold(
      appBar: AppBar(
        title: Text(_item == null ? s.newMenuItem : s.editMenuItem),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.sm,
          AppSpace.page,
          AppSpace.x7l,
        ),
        children: [
          // ---- Photo ----
          GestureDetector(
            onTap: _busy ? null : _pickPhoto,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: _photo != null
                    ? Image.file(_photo!, fit: BoxFit.cover)
                    : existingPhoto != null
                    ? Image.network(existingPhoto, fit: BoxFit.cover)
                    : Container(
                        color: c.sage,
                        alignment: Alignment.center,
                        child: Icon(
                          AppIcons.image,
                          color: c.green,
                          size: AppIcon.xxl,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  _item == null && _photo != null ? s.photoLater : s.photoHint,
                  style: sans(fontSize: AppFont.body, color: c.muted),
                ),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _pickPhoto,
                icon: const Icon(AppIcons.camera),
                label: Text(
                  _photo != null || existingPhoto != null
                      ? s.replacePhoto
                      : s.choosePhoto,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3l),

          // ---- Basics ----
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: s.itemName),
          ),
          const SizedBox(height: AppSpace.lg),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: InputDecoration(labelText: s.categoryLabel),
            items: [
              for (final cat in menuCategories)
                DropdownMenuItem(value: cat, child: Text(s.category(cat))),
            ],
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: AppSpace.lg),
          TextField(
            controller: _price,
            enabled: !_sized,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: s.price,
              helperText: _sized
                  ? s.priceFromSize(sizeLabel(_defaultSize!))
                  : null,
            ),
          ),

          // ---- Sizes ----
          const SizedBox(height: AppSpace.x5l),
          Text(s.sizes.toUpperCase(), style: overline(context)),
          const SizedBox(height: AppSpace.xxs),
          Text(
            s.sizesEditorHint,
            style: sans(fontSize: AppFont.body, color: c.muted),
          ),
          const SizedBox(height: AppSpace.sm),
          for (final r in _sizes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Row(
                children: [
                  FilterChip(
                    label: Text(sizeLabel(r.id)),
                    selected: r.enabled,
                    onSelected: (v) => setState(() => r.enabled = v),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: TextField(
                      controller: r.price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: s.price,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: r.volume,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: s.volumeMl(sizeLabel(r.id)),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // ---- Description ----
          const SizedBox(height: AppSpace.x3l),
          TextField(
            controller: _description,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: s.itemDescription,
              hintText: s.descPlaceholder,
            ),
          ),

          // ---- Ingredients ----
          const SizedBox(height: AppSpace.x5l),
          Text(s.ingredients.toUpperCase(), style: overline(context)),
          const SizedBox(height: AppSpace.sm),
          for (final (i, r) in _ingredients.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: r.name,
                      decoration: InputDecoration(
                        labelText: s.ingredient,
                        hintText: s.ingPlaceholder,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: r.amount,
                      decoration: InputDecoration(
                        labelText: s.amount,
                        hintText: '30 ml',
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: s.delete,
                    icon: const Icon(AppIcons.x),
                    onPressed: () => setState(() {
                      _ingredients.removeAt(i).dispose();
                    }),
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  setState(() => _ingredients.add(_IngredientRow())),
              icon: const Icon(AppIcons.plus),
              label: Text(s.addIngredient),
            ),
          ),

          // ---- Coffee detail ----
          const SizedBox(height: AppSpace.x3l),
          Text(s.coffeeDetail.toUpperCase(), style: overline(context)),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _roast,
                  decoration: InputDecoration(labelText: s.roast),
                  items: [
                    DropdownMenuItem(value: '', child: Text(s.notSet)),
                    for (final r in roastLevels)
                      DropdownMenuItem(value: r, child: Text(r)),
                  ],
                  onChanged: (v) => setState(() => _roast = v ?? ''),
                ),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: TextField(
                  controller: _origin,
                  decoration: InputDecoration(labelText: s.origin),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(child: _countInput(_caffeine, s.caffeineMg)),
              const SizedBox(width: AppSpace.lg),
              Expanded(child: _countInput(_calories, s.caloriesKcal)),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(child: _countInput(_prep, s.prepMin)),
              const SizedBox(width: AppSpace.lg),
              const Spacer(),
            ],
          ),

          // ---- Availability ----
          const SizedBox(height: AppSpace.x3l),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.availableCounter),
            value: _available,
            onChanged: (v) => setState(() => _available = v),
          ),

          if (_error != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(_error!, style: sans(color: c.danger)),
          ],
          const SizedBox(height: AppSpace.x3l),
          SizedBox(
            width: double.infinity,
            height: AppSize.button,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? s.saving : s.save),
            ),
          ),
        ],
      ),
    );
  }
}
