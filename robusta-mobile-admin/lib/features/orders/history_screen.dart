import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/board.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/range_picker.dart';
import 'order_sheet.dart';

/// Every ticket of the branch, paged from the server, with search and
/// filters by status, channel and dates, as on the web panel.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _list = GlobalKey<PagedListState<Order>>();
  String _q = '';
  OrderStatus? _status;
  Channel? _channel;
  DayRange? _range;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() => _q = v);
      _list.currentState?.reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    // A ticket changed on the board shows its new status here too.
    final live = {
      for (final o in ref.watch(boardProvider.select((b) => b.orders))) o.id: o,
    };

    return Scaffold(
      appBar: AppBar(titleSpacing: AppSpace.page, title: Text(s.historyTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.sm,
            ),
            child: SearchField(hint: s.historySearch, onChanged: _search),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              children: [
                for (final st in <OrderStatus?>[null, ...OrderStatus.values])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.sm),
                    child: ChoiceChip(
                      label: Text(st == null ? s.allStatuses : s.status(st)),
                      selected: _status == st,
                      onSelected: (_) {
                        setState(() => _status = st);
                        _list.currentState?.reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              children: [
                for (final ch in <Channel?>[null, ...Channel.values])
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpace.sm),
                    child: ChoiceChip(
                      label: Text(ch == null ? s.allChannels : s.channel(ch)),
                      selected: _channel == ch,
                      onSelected: (_) {
                        setState(() => _channel = ch);
                        _list.currentState?.reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
          RangePicker(
            value: _range,
            allowAny: true,
            onChanged: (r) {
              setState(() => _range = r);
              _list.currentState?.reload();
            },
          ),
          Expanded(
            child: PagedList<Order>(
              key: _list,
              load: (page) => ref
                  .read(repoProvider)
                  .orders(
                    page: page,
                    q: _q,
                    status: _status,
                    channel: _channel,
                    range: _range,
                  ),
              empty: EmptyState(icon: AppIcons.receipt, text: s.historyEmpty),
              header: (total) =>
                  Text(s.matching(total), style: overline(context)),
              itemBuilder: (context, row) {
                final o = live[row.id] ?? row;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.page,
                  ),
                  onTap: () => showOrderSheet(context, o.id, fallback: o),
                  title: Row(
                    children: [
                      Text('#${o.id}', style: display(AppFont.title)),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Text(
                          o.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sans(fontSize: AppFont.bodyLg),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    '${s.when(o.placedAt)} · ${s.channel(o.channel)}\n${o.itemsSummary}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sans(
                      fontSize: AppFont.body,
                      color: context.colors.muted,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        money(o.total, lang),
                        style: sans(
                          fontSize: AppFont.bodyMd,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xxs),
                      Tag.status(o.status, s),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
