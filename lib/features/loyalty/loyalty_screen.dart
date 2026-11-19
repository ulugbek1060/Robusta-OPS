import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';
import '../customers/customer_detail_screen.dart';
import '../customers/customers_screen.dart';

/// The branch's loyalty programme: tiers, and members by balance.
///
/// Members come a page at a time, most points first; the totals at the top
/// are the server's over the whole branch, so the phone never has to load
/// every customer to show them.
class LoyaltyScreen extends ConsumerStatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  ConsumerState<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends ConsumerState<LoyaltyScreen> {
  final _list = GlobalKey<PagedListState<Customer>>();
  LoyaltySummary? _summary;

  Future<Paged<Customer>> _load(int page) async {
    final (rows, summary) = await ref
        .read(repoProvider)
        .loyaltyMembers(page: page);
    // Each page carries the totals; the first one of a (re)load is current.
    if (page == 1 && mounted) setState(() => _summary = summary);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.loyalty)),
      body: PagedList<Customer>(
        key: _list,
        load: _load,
        header: (_) => _Overview(summary: _summary),
        // No members yet: the tiers still explain the programme.
        empty: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.sm,
                AppSpace.page,
                0,
              ),
              child: _Overview(summary: _summary),
            ),
            EmptyState(icon: AppIcons.gift, text: s.loyaltyEmpty),
          ],
        ),
        itemBuilder: (context, c) => CustomerTile(
          customer: c,
          onTap: () async {
            final changed = await Navigator.of(context).push<bool>(
              MaterialPageRoute(builder: (_) => CustomerDetailScreen(id: c.id)),
            );
            if (changed == true) _list.currentState?.reload();
          },
        ),
      ),
    );
  }
}

/// The branch-wide totals and the tiers, above the member list.
class _Overview extends StatelessWidget {
  const _Overview({required this.summary});

  final LoyaltySummary? summary;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(
      children: [
        KpiGrid(
          tiles: [
            KpiTile(
              label: s.outstanding,
              value: summary == null ? '–' : '${summary!.outstanding}',
            ),
            KpiTile(
              label: s.enrolled,
              value: summary == null ? '–' : '${summary!.enrolled}',
            ),
          ],
        ),
        const SizedBox(height: AppSpace.x3l),
        for (final t in Tier.values) ...[
          Panel(
            child: Row(
              children: [
                Icon(
                  t == Tier.gold ? AppIcons.crownFill : AppIcons.gift,
                  color: t == Tier.gold
                      ? context.colors.amber
                      : context.colors.green,
                ),
                const SizedBox(width: AppSpace.xl),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.tier(t), style: display(AppFont.title)),
                      Text(
                        s.perk(t),
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Tag(s.tierFrom(t.from)),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
        ],
        const SizedBox(height: AppSpace.md),
      ],
    );
  }
}
