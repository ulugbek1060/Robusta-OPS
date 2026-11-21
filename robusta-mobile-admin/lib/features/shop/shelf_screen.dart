import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../state/shelf_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'barcode_scanner_screen.dart';
import 'stats_tab.dart';
import 'stock_history_tab.dart';
import 'turnover_tab.dart';

/// The branch's shelf (docs/products.md): how many of each shop product are
/// here, and receive / write off / count, by hand or by scanning a pack's
/// barcode; the shelf's history; and, for managers, the Turnover and
/// Statistics reports (docs/shop-cost-and-reports.md). Products and prices
/// are the owner's.
class ShelfScreen extends ConsumerStatefulWidget {
  const ShelfScreen({super.key});

  @override
  ConsumerState<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends ConsumerState<ShelfScreen> {
  String _query = '';
  bool _lowOnly = false;

  Future<void> _move(
    ShelfProduct p,
    ShelfVariant v,
    ShelfMove kind,
    bool costs,
  ) async {
    final s = S.of(context);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _MoveSheet(product: p, variant: v, kind: kind, costs: costs),
    );
    if (done == true && mounted) {
      ref.invalidate(shelfProvider);
      showSnack(context, s.shelfSaved);
    }
  }

  /// Scan (or type) a barcode, find its pack, and offer the three moves.
  Future<void> _scan(bool costs) async {
    final s = S.of(context);
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (code == null || !mounted) return;
    final (ShelfProduct, String) found;
    try {
      found = await ref.read(repoProvider).byBarcode(code);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
      return;
    }
    if (!mounted) return;
    final (product, variantId) = found;
    final variant = product.variants
        .where((v) => v.id == variantId)
        .firstOrNull;
    if (variant == null) return;
    final kind = await showModalBottomSheet<ShelfMove>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.x5l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.name, style: display(AppFont.h3)),
              Text(
                '${variant.label} · ${s.onShelfHeld(variant.qty, variant.reserved)}',
                style: sans(
                  fontSize: AppFont.body,
                  color: context.colors.muted,
                ),
              ),
              const SizedBox(height: AppSpace.x3l),
              for (final m in ShelfMove.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: SizedBox(
                    width: double.infinity,
                    height: AppSize.button,
                    child: m == ShelfMove.receive
                        ? FilledButton(
                            onPressed: () => Navigator.pop(context, m),
                            child: Text(s.shelfMove(m)),
                          )
                        : OutlinedButton(
                            onPressed: () => Navigator.pop(context, m),
                            child: Text(s.shelfMove(m)),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (kind != null && mounted) await _move(product, variant, kind, costs);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final shelf = ref.watch(shelfProvider);
    final costs = shelf.value?.canSeeCosts ?? false;
    final tabs = [
      s.shelfStock,
      s.stockHistory,
      // Costs and profit: the owner and managers only.
      if (costs) ...[s.turnover, s.statistics],
    ];

    return DefaultTabController(
      // Rebuilt when the tab count changes (costs known once the shelf loads).
      key: ValueKey(tabs.length),
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.shelf),
          actions: [
            IconButton(
              tooltip: s.scanBarcode,
              icon: const Icon(AppIcons.barcode),
              onPressed: () => _scan(costs),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t)],
          ),
        ),
        body: TabBarView(
          children: [
            _stock(context, shelf),
            StockHistoryTab(costs: costs),
            if (costs) ...[const TurnoverTab(), const StatsTab()],
          ],
        ),
      ),
    );
  }

  Widget _stock(BuildContext context, AsyncValue<Shelf> shelf) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final q = _query.trim().toLowerCase();
    return shelf.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) =>
          ErrorRetry(error: e, onRetry: () => ref.invalidate(shelfProvider)),
      data: (shelf) {
        final all = shelf.products;
        final costs = shelf.canSeeCosts;
        final shown = all
            .where(
              (p) =>
                  q.isEmpty ||
                  '${p.name} ${p.variants.map((v) => v.barcode).join(' ')}'
                      .toLowerCase()
                      .contains(q),
            )
            .where((p) => !_lowOnly || p.variants.any((v) => v.free < 3))
            .toList();
        return RefreshIndicator(
          onRefresh: () => ref.refresh(shelfProvider.future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.x5l,
            ),
            children: [
              Text(
                s.shelfHint,
                style: sans(
                  fontSize: AppFont.body,
                  color: context.colors.muted,
                ),
              ),
              // Managers: what the shelf is worth (docs/shop-cost-and-reports.md).
              if (costs) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  s.stockValue(
                    money(
                      all.fold<num>(
                        0,
                        (a, p) => p.variants.fold<num>(
                          a,
                          (b, v) => b + (v.avgCost ?? 0) * v.qty,
                        ),
                      ),
                      lang,
                    ),
                  ),
                  style: sans(
                    fontSize: AppFont.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.lg),
              SearchField(
                hint: s.search,
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: AppSpace.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: Text(s.lowOnly),
                  selected: _lowOnly,
                  onSelected: (v) => setState(() => _lowOnly = v),
                ),
              ),
              if (shown.isEmpty)
                EmptyState(icon: AppIcons.package, text: s.shelfEmpty),
              for (final p in shown)
                Card(
                  margin: const EdgeInsets.only(top: AppSpace.lg),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.x3l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: display(AppFont.title)),
                        for (final v in p.variants) ...[
                          const Divider(height: AppSpace.x3l),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${v.label} · ${money(v.price, lang)}',
                                      style: sans(
                                        fontSize: AppFont.bodyLg,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      [
                                        s.onShelfHeld(v.qty, v.reserved),
                                        if (costs)
                                          v.avgCost != null
                                              ? s.costShort(
                                                  money(v.avgCost!, lang),
                                                )
                                              : s.costUnknown,
                                      ].join(' · '),
                                      style: sans(
                                        fontSize: AppFont.body,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _FreeBadge(variant: v),
                            ],
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Wrap(
                            spacing: AppSpace.sm,
                            children: [
                              for (final m in ShelfMove.values)
                                m == ShelfMove.receive
                                    ? FilledButton.tonal(
                                        onPressed: () => _move(p, v, m, costs),
                                        child: Text(s.shelfMove(m)),
                                      )
                                    : OutlinedButton(
                                        onPressed: () => _move(p, v, m, costs),
                                        child: Text(s.shelfMove(m)),
                                      ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FreeBadge extends StatelessWidget {
  const _FreeBadge({required this.variant});

  final ShelfVariant variant;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = variant.free == 0
        ? c.danger
        : variant.low
        ? Colors.orange.shade800
        : c.forest;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        S.of(context).freeN(variant.free),
        style: sans(
          fontSize: AppFont.body,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _MoveSheet extends ConsumerStatefulWidget {
  const _MoveSheet({
    required this.product,
    required this.variant,
    required this.kind,
    required this.costs,
  });

  final ShelfProduct product;
  final ShelfVariant variant;
  final ShelfMove kind;

  /// May see what goods cost: pre-fills the price and shows the new average.
  final bool costs;

  @override
  ConsumerState<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends ConsumerState<_MoveSheet> {
  late final _qty = TextEditingController(
    text: widget.kind == ShelfMove.adjust ? '${widget.variant.qty}' : '',
  );
  final _note = TextEditingController();
  late final _cost = TextEditingController(
    text: widget.costs && widget.variant.avgCost != null
        ? '${widget.variant.avgCost!.round()}'
        : '',
  );
  final _supplier = TextEditingController();
  final _invoice = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    _note.dispose();
    _cost.dispose();
    _supplier.dispose();
    _invoice.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    final n = int.tryParse(_qty.text.trim());
    final min = widget.kind == ShelfMove.adjust ? 0 : 1;
    if (n == null || n < min) {
      setState(() => _error = s.wholeNumber);
      return;
    }
    final receive = widget.kind == ShelfMove.receive;
    final cost = _cost.text.trim().isEmpty
        ? null
        : int.tryParse(_cost.text.trim());
    if (receive &&
        _cost.text.trim().isNotEmpty &&
        (cost == null || cost <= 0)) {
      setState(() => _error = s.costInvalid);
      return;
    }
    if (widget.kind == ShelfMove.writeoff && _note.text.trim().isEmpty) {
      setState(() => _error = s.noteRequired);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(repoProvider)
          .moveStock(
            widget.kind,
            productId: widget.product.id,
            variantId: widget.variant.id,
            qty: n,
            note: _note.text.trim(),
            unitCost: receive ? cost : null,
            supplier: receive ? _supplier.text.trim() : '',
            invoiceNo: receive ? _invoice.text.trim() : '',
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "10 × 76 000 = 760 000", once both are typed in.
  String? _receiptLine(S s) {
    final qty = int.tryParse(_qty.text.trim()) ?? 0;
    final cost = int.tryParse(_cost.text.trim()) ?? 0;
    if (qty <= 0 || cost <= 0) return null;
    final lang = LanguageScope.of(context);
    return s.receiptTotal(qty, money(cost, lang), money(qty * cost, lang));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final v = widget.variant;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.x5l,
        AppSpace.x3l,
        AppSpace.x5l,
        MediaQuery.of(context).viewInsets.bottom + AppSpace.x5l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.shelfMove(widget.kind), style: display(AppFont.h3)),
          const SizedBox(height: AppSpace.xs),
          Text(
            '${widget.product.name} · ${v.label}',
            style: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
          ),
          Text(
            '${s.onShelfHeld(v.qty, v.reserved)} · ${s.freeN(v.free)}',
            style: sans(fontSize: AppFont.body, color: context.colors.muted),
          ),
          const SizedBox(height: AppSpace.x3l),
          TextField(
            controller: _qty,
            autofocus: true,
            // The receipt's total under the price follows the quantity too.
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.kind == ShelfMove.adjust
                  ? s.countedQty
                  : s.quantity,
            ),
          ),
          if (widget.kind == ShelfMove.receive) ...[
            const SizedBox(height: AppSpace.lg),
            TextField(
              controller: _cost,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.unitCost,
                hintText: s.optional,
                helperText: _receiptLine(s),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _supplier,
                    decoration: InputDecoration(labelText: s.supplier),
                  ),
                ),
                const SizedBox(width: AppSpace.lg),
                Expanded(
                  child: TextField(
                    controller: _invoice,
                    decoration: InputDecoration(labelText: s.invoiceNo),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          TextField(
            controller: _note,
            decoration: InputDecoration(
              labelText: widget.kind == ShelfMove.writeoff
                  ? s.writeoffReason
                  : s.optional,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(_error!, style: sans(color: context.colors.danger)),
          ],
          const SizedBox(height: AppSpace.x3l),
          SizedBox(
            width: double.infinity,
            height: AppSize.button,
            child: FilledButton(
              onPressed: _busy ? null : _save,
              style: widget.kind == ShelfMove.writeoff
                  ? FilledButton.styleFrom(
                      backgroundColor: context.colors.danger,
                    )
                  : null,
              child: Text(_busy ? s.saving : s.shelfMove(widget.kind)),
            ),
          ),
        ],
      ),
    );
  }
}
