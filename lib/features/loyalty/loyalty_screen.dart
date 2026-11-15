import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../customers/customer_detail_screen.dart';
import '../customers/customers_screen.dart';

/// The branch's loyalty programme: tiers, and members by balance.
class LoyaltyScreen extends ConsumerWidget {
  const LoyaltyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final data = ref.watch(allCustomersProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.loyalty)),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorRetry(
          error: e,
          onRetry: () => ref.invalidate(allCustomersProvider),
        ),
        data: (all) {
          final members = all.where((c) => c.loyaltyPoints > 0).toList()
            ..sort((a, b) => b.loyaltyPoints.compareTo(a.loyaltyPoints));
          final outstanding = all.fold<int>(0, (a, c) => a + c.loyaltyPoints);

          return RefreshIndicator(
            onRefresh: () => ref.refresh(allCustomersProvider.future),
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.x7l),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.page,
                    AppSpace.sm,
                    AppSpace.page,
                    0,
                  ),
                  child: Column(
                    children: [
                      KpiGrid(
                        tiles: [
                          KpiTile(label: s.outstanding, value: '$outstanding'),
                          KpiTile(
                            label: s.enrolled,
                            value: '${members.length}',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.x3l),
                      for (final t in Tier.values) ...[
                        Panel(
                          child: Row(
                            children: [
                              Icon(
                                t == Tier.gold
                                    ? AppIcons.crownFill
                                    : AppIcons.gift,
                                color: t == Tier.gold
                                    ? context.colors.amber
                                    : context.colors.green,
                              ),
                              const SizedBox(width: AppSpace.xl),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.tier(t),
                                      style: display(AppFont.title),
                                    ),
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
                  ),
                ),
                if (members.isEmpty)
                  EmptyState(icon: AppIcons.gift, text: s.loyaltyEmpty),
                for (final c in members)
                  CustomerTile(
                    customer: c,
                    onTap: () async {
                      final changed = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => CustomerDetailScreen(id: c.id),
                        ),
                      );
                      if (changed == true) ref.invalidate(allCustomersProvider);
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
