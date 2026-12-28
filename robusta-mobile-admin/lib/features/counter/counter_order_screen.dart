import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../state/branch_data.dart';
import '../../state/shelf_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Ring up a ticket at the till. Prices are looked up on the server; the
/// phone number, when given, credits this branch's loyalty balance.
class CounterOrderScreen extends ConsumerStatefulWidget {
  const CounterOrderScreen({super.key});

  @override
  ConsumerState<CounterOrderScreen> createState() => _CounterOrderScreenState();
}

class _CounterOrderScreenState extends ConsumerState<CounterOrderScreen> {
  final _qty = <String, int>{};
  final _name = TextEditingController();
  final _phone = TextEditingController(text: phoneFieldText(null));
  final _note = TextEditingController();
  Channel _channel = Channel.counter;
  String _query = '';
  String? _category;
  bool _busy = false;

  /// Menu drinks, or shop products from the shelf (docs/products.md).
  bool _shop = false;

  /// The grind chosen per shelf pick (`p:productId~variantId`).
  final _grind = <String, String>{};

  /// A shelf pick's ticket key: `p:productId~variantId[~grind]`.
  String _shelfKey(ShelfProduct p, ShelfVariant v) {
    final base = 'p:${p.id}~${v.id}';
    if (p.grindOptions.isEmpty) return base;
    final g =
        _grind[base] ??
        (p.grindOptions.contains('whole') ? 'whole' : p.grindOptions.first);
    return '$base~$g';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  /// What can go on the ticket: each item, once per size when it has sizes on.
  /// The key is `menuItemId`, or `menuItemId~sizeId`.
  static List<({String key, MenuItem item, MenuSize? size})> _picks(
    Iterable<MenuItem> items,
  ) => [
    for (final m in items)
      if (m.enabledSizes.isEmpty)
        (key: m.id, item: m, size: null)
      else
        for (final x in m.enabledSizes)
          (key: '${m.id}~${x.id}', item: m, size: x),
  ];

  void _bump(String id, int d) =>
      setState(() => _qty[id] = ((_qty[id] ?? 0) + d).clamp(0, 99));

  Future<void> _details() async {
    final s = S.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpace.x5l,
            0,
            AppSpace.x5l,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpace.x5l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.details, style: display(AppFont.h3)),
              const SizedBox(height: AppSpace.x3l),
              Text(s.channelLabel.toUpperCase(), style: overline(context)),
              const SizedBox(height: AppSpace.sm),
              SegmentedButton<Channel>(
                showSelectedIcon: false,
                segments: [
                  for (final c in Channel.values)
                    ButtonSegment(value: c, label: Text(s.channel(c))),
                ],
                selected: {_channel},
                onSelectionChanged: (v) {
                  setSheet(() {});
                  setState(() => _channel = v.first);
                },
              ),
              const SizedBox(height: AppSpace.x3l),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: s.customerName,
                  hintText: s.walkIn,
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: const [PhoneInputFormatter()],
                decoration: InputDecoration(
                  labelText: s.phoneForLoyalty,
                  helperText: s.optional,
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              TextField(
                controller: _note,
                decoration: InputDecoration(
                  labelText: s.note,
                  hintText: s.notePlaceholder,
                ),
              ),
              const SizedBox(height: AppSpace.x3l),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(s.back),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    setState(() {});
  }

  Future<void> _place() async {
    final s = S.of(context);
    if (!_qty.values.any((q) => q > 0)) {
      showSnack(context, s.addOne, error: true);
      return;
    }
    final phone = phoneValue(_phone.text);
    if (phone.isNotEmpty && !isPhoneComplete(phone)) {
      showSnack(context, s.phoneIncomplete, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final order = await ref
          .read(boardProvider.notifier)
          .createOrder(
            channel: _channel,
            customerName: _name.text.trim().isEmpty
                ? s.walkIn
                : _name.text.trim(),
            customerPhone: phone,
            note: _note.text.trim(),
            lines: Map.of(_qty),
          );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(s.placed(order.id))));
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final menu = ref.watch(menuProvider);

    // As this branch sells them: only what it stocks, at its own prices.
    final all = (menu.value ?? const <MenuItem>[])
        .where((m) => m.available && !m.archived && m.listedHere)
        .map((m) => m.soldHere)
        .toList();
    final allPicks = _picks(all);
    // Shelf goods this branch has right now.
    final shelf = [
      for (final p
          in ref.watch(shelfProvider).value?.products ?? const <ShelfProduct>[])
        if (p.active)
          for (final v in p.variants)
            if (v.enabled && v.free > 0) (product: p, variant: v),
    ];
    final total =
        allPicks.fold<num>(
          0,
          (a, p) => a + (p.size?.price ?? p.item.price) * (_qty[p.key] ?? 0),
        ) +
        shelf.fold<num>(
          0,
          (a, x) =>
              a +
              x.variant.price * (_qty[_shelfKey(x.product, x.variant)] ?? 0),
        );
    // A size switched off meanwhile drops out of the count and the ticket.
    final live = {
      for (final p in allPicks) p.key,
      for (final x in shelf) _shelfKey(x.product, x.variant),
    };
    _qty.removeWhere((k, _) => !live.contains(k));
    final count = _qty.values.fold<int>(0, (a, q) => a + q);
    final q = _query.trim().toLowerCase();
    final shown = all
        .where(
          (m) =>
              (_category == null || m.category == _category) &&
              (q.isEmpty || m.name.toLowerCase().contains(q)),
        )
        .toList();
    final picks = _picks(shown);
    final categories = [
      for (final c in menuCategories)
        if (all.any((m) => m.category == c)) c,
    ];
    final hasDetails =
        _name.text.trim().isNotEmpty ||
        phoneValue(_phone.text).isNotEmpty ||
        _note.text.trim().isNotEmpty ||
        _channel != Channel.counter;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.counterOrder),
        actions: [
          TextButton.icon(
            onPressed: _details,
            icon: Icon(
              hasDetails ? AppIcons.userCircleFill : AppIcons.userCircle,
              size: AppIcon.md,
            ),
            label: Text(s.details),
          ),
          const SizedBox(width: AppSpace.sm),
        ],
      ),
      body: menu.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorRetry(
          error: e,
          onRetry: () => ref.read(menuProvider.notifier).reload(),
        ),
        data: (_) => Column(
          children: [
            if (shelf.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.sm,
                  AppSpace.page,
                  0,
                ),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: false, label: Text(s.menuTab)),
                    ButtonSegment(value: true, label: Text(s.shopTab)),
                  ],
                  selected: {_shop},
                  onSelectionChanged: (v) => setState(() => _shop = v.first),
                ),
              ),
            if (_shop && shelf.isNotEmpty)
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.sm,
                    AppSpace.page,
                    AppSpace.x3l,
                  ),
                  itemCount: shelf.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final (:product, :variant) = shelf[i];
                    final key = _shelfKey(product, variant);
                    final base = 'p:${product.id}~${variant.id}';
                    final n = _qty[key] ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${product.name} · ${variant.label}',
                                  style: sans(
                                    fontSize: AppFont.title,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${money(variant.price, lang)} · ${s.leftN(variant.free)}',
                                  style: sans(
                                    fontSize: AppFont.body,
                                    color: context.colors.muted,
                                  ),
                                ),
                                if (product.grindOptions.isNotEmpty)
                                  DropdownButton<String>(
                                    isDense: true,
                                    value: key.split('~').last,
                                    underline: const SizedBox.shrink(),
                                    items: [
                                      for (final g in product.grindOptions)
                                        DropdownMenuItem(
                                          value: g,
                                          child: Text(
                                            s.grindName(g),
                                            style: sans(fontSize: AppFont.body),
                                          ),
                                        ),
                                    ],
                                    // The count moves with the grind.
                                    onChanged: (g) => setState(() {
                                      final q = _qty.remove(key) ?? 0;
                                      _grind[base] = g!;
                                      final next = _shelfKey(product, variant);
                                      if (q > 0) _qty[next] = q;
                                    }),
                                  ),
                              ],
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: n == 0 ? null : () => _bump(key, -1),
                            icon: const Icon(
                              AppIcons.minusBold,
                              size: AppIcon.sm,
                            ),
                          ),
                          SizedBox(
                            width: 32,
                            child: Text(
                              '$n',
                              textAlign: TextAlign.center,
                              style: display(AppFont.title),
                            ),
                          ),
                          IconButton.filled(
                            onPressed: n >= variant.free
                                ? null
                                : () => _bump(key, 1),
                            icon: const Icon(
                              AppIcons.plusBold,
                              size: AppIcon.sm,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              )
            else ...[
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
              Expanded(
                child: shown.isEmpty
                    ? ListView(
                        children: [
                          EmptyState(
                            icon: AppIcons.coffee,
                            text: all.isEmpty ? s.noItems : s.menuEmpty,
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.page,
                          AppSpace.sm,
                          AppSpace.page,
                          AppSpace.x3l,
                        ),
                        itemCount: picks.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (_, i) {
                          final (:key, item: m, :size) = picks[i];
                          final n = _qty[key] ?? 0;
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpace.sm,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        size == null
                                            ? m.name
                                            : '${m.name} · ${size.label}'
                                                  '${size.volumeMl != null ? ' (${size.volumeMl} ml)' : ''}',
                                        style: sans(
                                          fontSize: AppFont.title,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${money(size?.price ?? m.price, lang)} · ${s.category(m.category)}',
                                        style: sans(
                                          fontSize: AppFont.body,
                                          color: context.colors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton.outlined(
                                  onPressed: n == 0
                                      ? null
                                      : () => _bump(key, -1),
                                  icon: const Icon(
                                    AppIcons.minusBold,
                                    size: AppIcon.sm,
                                  ),
                                ),
                                SizedBox(
                                  width: 32,
                                  child: Text(
                                    '$n',
                                    textAlign: TextAlign.center,
                                    style: display(AppFont.title),
                                  ),
                                ),
                                IconButton.filled(
                                  onPressed: () => _bump(key, 1),
                                  icon: const Icon(
                                    AppIcons.plusBold,
                                    size: AppIcon.sm,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.xl,
            AppSpace.page,
            AppSpace.xl,
          ),
          decoration: BoxDecoration(
            color: context.colors.page,
            border: Border(top: BorderSide(color: context.colors.line)),
          ),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(money(total, lang), style: display(AppFont.h3)),
                  Text(
                    '${s.items}: $count',
                    style: sans(
                      fontSize: AppFont.body,
                      color: context.colors.muted,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                height: AppSize.button,
                child: FilledButton(
                  onPressed: _busy || count == 0 ? null : _place,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x3l,
                    ),
                    child: Text(_busy ? s.placing : s.place),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
