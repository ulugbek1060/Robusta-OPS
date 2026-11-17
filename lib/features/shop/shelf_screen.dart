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

/// The branch's shelf (docs/products.md): how many of each shop product are
/// here, and receive / write off / count. Products and prices are the owner's.
class ShelfScreen extends ConsumerStatefulWidget {
  const ShelfScreen({super.key});

  @override
  ConsumerState<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends ConsumerState<ShelfScreen> {
  String _query = '';
  bool _lowOnly = false;

  Future<void> _move(ShelfProduct p, ShelfVariant v, ShelfMove kind) async {
    final s = S.of(context);
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MoveSheet(product: p, variant: v, kind: kind),
    );
    if (done == true && mounted) {
      ref.invalidate(shelfProvider);
      showSnack(context, s.shelfSaved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final shelf = ref.watch(shelfProvider);
    final q = _query.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(title: Text(s.shelf)),
      body: shelf.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorRetry(error: e, onRetry: () => ref.invalidate(shelfProvider)),
        data: (all) {
          final shown = all
              .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${v.label} · ${money(v.price, lang)}',
                                        style: sans(
                                          fontSize: AppFont.bodyLg,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        s.onShelfHeld(v.qty, v.reserved),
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
                                          onPressed: () => _move(p, v, m),
                                          child: Text(s.shelfMove(m)),
                                        )
                                      : OutlinedButton(
                                          onPressed: () => _move(p, v, m),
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
      ),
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
  });

  final ShelfProduct product;
  final ShelfVariant variant;
  final ShelfMove kind;

  @override
  ConsumerState<_MoveSheet> createState() => _MoveSheetState();
}

class _MoveSheetState extends ConsumerState<_MoveSheet> {
  late final _qty = TextEditingController(
    text: widget.kind == ShelfMove.adjust ? '${widget.variant.qty}' : '',
  );
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _qty.dispose();
    _note.dispose();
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
          );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: widget.kind == ShelfMove.adjust
                  ? s.countedQty
                  : s.quantity,
            ),
          ),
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
