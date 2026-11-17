import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/range_picker.dart';

/// Every change to this branch's shelf, newest first: receipts, sales,
/// returns, write-offs and counts, filtered by reason and dates.
class StockHistoryTab extends ConsumerStatefulWidget {
  const StockHistoryTab({super.key, required this.costs});

  /// Managers see what each receipt cost.
  final bool costs;

  @override
  ConsumerState<StockHistoryTab> createState() => _StockHistoryTabState();
}

class _StockHistoryTabState extends ConsumerState<StockHistoryTab> {
  final _list = GlobalKey<PagedListState<StockMoveRecord>>();
  StockReason? _reason;
  DayRange? _range;

  void _set(VoidCallback change) {
    setState(change);
    _list.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final c = context.colors;
    return Column(
      children: [
        const SizedBox(height: AppSpace.sm),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
            children: [
              for (final r in <StockReason?>[
                null,
                // Cost corrections are the owner's; staff never make them.
                ...StockReason.values.where((r) => r != StockReason.costFix),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.sm),
                  child: ChoiceChip(
                    label: Text(r == null ? s.allReasons : s.reason(r)),
                    selected: _reason == r,
                    onSelected: (_) => _set(() => _reason = r),
                  ),
                ),
            ],
          ),
        ),
        RangePicker(
          value: _range,
          allowAny: true,
          onChanged: (r) => _set(() => _range = r),
        ),
        Expanded(
          child: PagedList<StockMoveRecord>(
            key: _list,
            load: (page) => ref
                .read(repoProvider)
                .stockMoves(page: page, reason: _reason, range: _range),
            empty: EmptyState(icon: AppIcons.package, text: s.movesEmpty),
            itemBuilder: (context, m) {
              final up = m.delta > 0;
              final detail = [
                s.reason(m.reason),
                s.when(m.at),
                if (m.byName.isNotEmpty) m.byName,
                if (m.orderId != null) s.orderN(m.orderId!),
                if (widget.costs && m.unitCost != null)
                  '${s.cost}: ${money(m.unitCost!, lang)}',
                if (m.supplier.isNotEmpty) m.supplier,
                if (m.invoiceNo.isNotEmpty) '№ ${m.invoiceNo}',
              ].join(' · ');
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.page,
                ),
                title: Text(
                  '${m.productName} · ${m.variantLabel}',
                  style: sans(
                    fontSize: AppFont.bodyLg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  m.note.isEmpty ? detail : '$detail\n${m.note}',
                  style: sans(fontSize: AppFont.body, color: c.muted),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${up ? '+' : ''}${m.delta}',
                      style: display(
                        AppFont.title,
                        color: up
                            ? c.forest
                            : m.delta < 0
                            ? c.danger
                            : c.muted,
                      ),
                    ),
                    Text(
                      s.nowOnShelf(m.qtyAfter),
                      style: sans(fontSize: AppFont.small, color: c.muted),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
