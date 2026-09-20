import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/menu.dart';
import '../../data/models/order.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../branches/branch_sheet.dart';
import '../menu/item_detail_screen.dart';
import '../orders/order_detail_screen.dart';
import '../shell/main_shell.dart';

/// Adds one drink to the cart and confirms with a snackbar that links to the cart.
Future<void> quickAdd(
  BuildContext context,
  WidgetRef ref,
  MenuItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(cartProvider.notifier).add(item);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Added ${item.name}'),
          action: SnackBarAction(
            label: 'View cart',
            onPressed: () => ref.read(tabIndexProvider.notifier).go(1),
          ),
        ),
      );
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorText(e))));
  }
}

void openItem(BuildContext context, MenuItem item) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => ItemDetailScreen(item: item)));

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider);
    final category = ref.watch(menuCategoryProvider);
    final query = ref.watch(menuSearchProvider);

    Future<void> refresh() async {
      ref.invalidate(branchesProvider);
      ref.invalidate(ordersProvider);
      ref.invalidate(cartProvider);
      ref.invalidate(menuProvider);
      await ref.read(menuProvider.future).catchError((_) => <MenuItem>[]);
    }

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: _Header()),
            const SliverToBoxAdapter(child: _BranchCard()),
            const SliverToBoxAdapter(child: _ActiveOrder()),
            const SliverToBoxAdapter(child: _SearchField()),
            ...menu.when(
              loading: () => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (e, _) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: ErrorRetry(
                    error: e,
                    onRetry: () => ref.invalidate(menuProvider),
                  ),
                ),
              ],
              data: (items) =>
                  _menuSlivers(context, ref, items, category, query),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _menuSlivers(
    BuildContext context,
    WidgetRef ref,
    List<MenuItem> items,
    MenuCategory? category,
    String query,
  ) {
    final categories = [
      for (final c in MenuCategory.values)
        if (items.any((i) => i.category == c)) c,
    ];
    final filtered = [
      for (final i in items)
        if ((category == null || i.category == category) &&
            matchesQuery(i, query))
          i,
    ];
    final browsing = category == null && query.trim().isEmpty;

    return [
      SliverToBoxAdapter(
        child: SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _CategoryChip(
                label: 'All',
                selected: category == null,
                onTap: () => ref.read(menuCategoryProvider.notifier).set(null),
              ),
              for (final c in categories)
                _CategoryChip(
                  label: c.label,
                  selected: category == c,
                  onTap: () => ref.read(menuCategoryProvider.notifier).set(c),
                ),
            ],
          ),
        ),
      ),
      if (browsing && items.isNotEmpty) ...[
        const SliverToBoxAdapter(child: _SectionTitle("This week's pour")),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 214,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length.clamp(0, 6),
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _FeaturedCard(item: items[i]),
            ),
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: _SectionTitle(
          query.trim().isNotEmpty
              ? 'Results'
              : (category?.label ?? 'All drinks'),
        ),
      ),
      if (filtered.isEmpty)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Nothing matches that.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ),
        )
      else
        SliverList.separated(
          itemCount: filtered.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _DrinkTile(item: filtered[i]),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: kNavClearance)),
    ];
  }
}

String _greeting() {
  final h = DateTime.now().hour;
  return h < 12 ? 'Good morning' : (h < 18 ? 'Good afternoon' : 'Good evening');
}

String initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '☕';
  final first = parts.first[0];
  return (parts.length > 1
          ? first + parts.last[0]
          : (parts.first.length > 1 ? first + parts.first[1] : first))
      .toUpperCase();
}

class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(
      sessionProvider.select((s) => s.profile?.fullName ?? ''),
    );
    final first = name.trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting(),
                  style: const TextStyle(color: AppColors.muted, fontSize: 14),
                ),
                Text(first.isEmpty ? 'Welcome' : first, style: display(34)),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => ref.read(tabIndexProvider.notifier).go(3),
            child: CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.sage,
              child: Text(
                initials(name),
                style: const TextStyle(
                  color: AppColors.forest,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The hero card: which branch orders go to. (The design's rewards card has no API behind it.)
class _BranchCard extends ConsumerWidget {
  const _BranchCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branch = ref.watch(currentBranchProvider);

    final Widget body = branch.when(
      loading: () => const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator(color: AppColors.cream)),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Text(
          errorText(e),
          style: const TextStyle(color: AppColors.cream),
        ),
      ),
      data: (b) => b == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No branches are open for orders right now.',
                style: TextStyle(color: AppColors.cream),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PICKUP AT',
                  style: overline(
                    color: AppColors.cream.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 6),
                Text(b.name, style: display(28, color: AppColors.cream)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: b.isOpen
                            ? const Color(0xFF9BE3A8)
                            : AppColors.terracotta,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        b.isOpen
                            ? 'Open · until ${b.closesAt}'
                            : 'Closed · opens ${b.opensAt}',
                        style: TextStyle(
                          color: AppColors.cream.withValues(alpha: 0.85),
                          fontSize: 14,
                        ),
                      ),
                    ),
                    _GlassButton(
                      label: 'Change',
                      onTap: () => showBranchSheet(context),
                    ),
                  ],
                ),
              ],
            ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: ColoredBox(
          color: AppColors.green,
          child: Stack(
            children: [
              Positioned(
                top: -70,
                right: -50,
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.cream.withValues(alpha: 0.10),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: Padding(padding: const EdgeInsets.all(22), child: body),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.cream.withValues(alpha: 0.18),
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.cream,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
    ),
  );
}

/// Shown while a ticket is still in flight, so tracking is one tap from home.
class _ActiveOrder extends ConsumerWidget {
  const _ActiveOrder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref
        .watch(ordersProvider)
        .value
        ?.docs
        .where((o) => !o.status.isFinal)
        .firstOrNull;
    if (active == null) return const SizedBox.shrink();
    final ready = active.status == OrderStatus.ready;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Material(
        color: ready ? AppColors.sage : AppColors.card,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => OrderDetailScreen(orderId: active.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  ready ? Icons.check_circle_rounded : Icons.local_cafe_rounded,
                  color: ready ? AppColors.green : AppColors.terracotta,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ready ? 'Ready for pickup' : 'Being prepared',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Order #${active.id} · ${active.branchName}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends ConsumerWidget {
  const _SearchField();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
    child: TextField(
      onChanged: ref.read(menuSearchProvider.notifier).set,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(
        hintText: 'Search the menu',
        prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
        prefixIconConstraints: BoxConstraints(minWidth: 52),
        contentPadding: EdgeInsets.symmetric(vertical: 16),
      ),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Material(
      color: selected ? AppColors.forest : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? AppColors.forest : AppColors.line),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.cream : AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
    child: Text(text, style: display(22)),
  );
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 176,
    child: Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => openItem(context, item),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: CoffeeThumb(
                  imageUrl: item.imageUrl,
                  category: item.category,
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      menuSubtitle(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      money(item.price),
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DrinkTile extends ConsumerWidget {
  const _DrinkTile({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inCart = ref.watch(
      cartProvider.select((c) => c.value?.qtyOf(item.id) ?? 0),
    );
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => openItem(context, item),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              CoffeeThumb(
                imageUrl: item.imageUrl,
                category: item.category,
                size: 60,
                radius: 16,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      menuSubtitle(item),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                money(item.price),
                style: const TextStyle(
                  color: AppColors.green,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(width: 10),
              Badge(
                isLabelVisible: inCart > 0,
                label: Text('$inCart'),
                backgroundColor: AppColors.terracotta,
                child: Material(
                  color: AppColors.green,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => quickAdd(context, ref, item),
                    child: const SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(Icons.add, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}
