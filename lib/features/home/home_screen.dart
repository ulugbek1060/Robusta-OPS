import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../data/models/cart.dart';
import '../../data/models/menu.dart';
import '../../data/models/order.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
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
  final s = context.s;
  try {
    await ref.read(cartProvider.notifier).add(item);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.added(item.name)),
          persist: false,
          action: SnackBarAction(
            label: s.viewCart,
            onPressed: () => ref.read(tabIndexProvider.notifier).go(1),
          ),
        ),
      );
  } catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(errorText(e, s))));
  }
}

/// Opens [item]'s detail. Pass the [heroTag] the card wrapped its cup in to
/// fly it across, and the card's [tint] so the page picks up the same colour.
void openItem(
  BuildContext context,
  MenuItem item, {
  String? heroTag,
  Color? tint,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ItemDetailScreen(item: item, heroTag: heroTag, tint: tint),
  ),
);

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
            const SliverToBoxAdapter(child: FadeSlideIn(child: _Header())),
            const SliverToBoxAdapter(child: _BranchCard()),
            const SliverToBoxAdapter(child: _ActiveOrder()),
            SliverToBoxAdapter(
              child: FadeSlideIn(
                delay: Motion.stagger(1),
                child: const _SearchField(),
              ),
            ),
            ...menu.when(
              loading: () => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeCap: StrokeCap.round,
                    ),
                  ),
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
        child: FadeSlideIn(
          delay: Motion.stagger(2),
          child: SizedBox(
            // Tall enough, and unclipped, for the selected chip's shadow.
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              children: [
                _CategoryChip(
                  label: context.s.all,
                  selected: category == null,
                  onTap: () =>
                      ref.read(menuCategoryProvider.notifier).set(null),
                ),
                for (final c in categories)
                  _CategoryChip(
                    label: c.labelIn(context.lang),
                    selected: category == c,
                    onTap: () => ref.read(menuCategoryProvider.notifier).set(c),
                  ),
              ],
            ),
          ),
        ),
      ),
      if (browsing && items.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: FadeSlideIn(
            delay: Motion.stagger(3),
            child: _SectionTitle(context.s.topPicks),
          ),
        ),
        SliverToBoxAdapter(
          child: FadeSlideIn(
            delay: Motion.stagger(4),
            offset: const Offset(40, 0),
            child: _PicksRow(items: items.take(6).toList()),
          ),
        ),
      ],
      SliverToBoxAdapter(
        child: _ListHeader(
          title: query.trim().isNotEmpty
              ? context.s.results
              : (category?.labelIn(context.lang) ?? context.s.allDrinks),
          itemCount: filtered.length,
        ),
      ),
      if (filtered.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Center(
              child: Text(
                context.s.nothingMatches,
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ),
        )
      else
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            // Keyed by category so switching it replays the cards' entrance.
            child: _DrinkGrid(key: ValueKey(category), items: filtered),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: kNavClearance)),
    ];
  }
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
                  context.s.hello,
                  style: TextStyle(color: AppColors.muted, fontSize: 20),
                ),
                Text(
                  first.isEmpty ? context.s.welcome : first,
                  style: display(28),
                ),
              ],
            ),
          ),
          RoundIconButton(
            icon: Icons.notifications_none_rounded,
            onTap: () => showMessage(context, context.s.noNotifications),
            color: AppColors.ink,
            size: 52,
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => ref.read(tabIndexProvider.notifier).go(3),
            child: CircleAvatar(
              radius: 26,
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

/// The hero card: which branch the cart's order goes to. Hidden until something is in the cart —
/// the branch is now chosen on the cart screen, not before browsing (docs/mobile-cart-branch.md).
/// (The design's rewards card has no API behind it.)
class _BranchCard extends ConsumerWidget {
  const _BranchCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider).value;
    final show = cart != null && cart.lines.isNotEmpty;
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Motion.medium,
        child: show
            ? FadeSlideIn(
                key: const ValueKey('branch'),
                child: _branchBody(context, cart),
              )
            : const SizedBox(width: double.infinity),
      ),
    );
  }

  Widget _branchBody(BuildContext context, Cart cart) {
    final b = cart.branch;

    final Widget body = b == null
        ? Row(
            children: [
              Expanded(
                child: Text(
                  context.s.chooseBranchForOrder,
                  style: display(20, color: AppColors.cream),
                ),
              ),
              const SizedBox(width: 12),
              _GlassButton(
                label: context.s.choose,
                onTap: () => showBranchSheet(context),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.s.pickupAt,
                style: overline(color: AppColors.cream.withValues(alpha: 0.7)),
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
                          ? const Color(0xFFC5D9A0)
                          : AppColors.terracotta,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      b.isOpen
                          ? context.s.openUntil(b.closesAt)
                          : context.s.closedOpensAt(b.opensAt),
                      style: TextStyle(
                        color: AppColors.cream.withValues(alpha: 0.85),
                        fontSize: 14,
                      ),
                    ),
                  ),
                  _GlassButton(
                    label: context.s.change,
                    onTap: () => showBranchSheet(context),
                  ),
                ],
              ),
            ],
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.green.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF62823D), AppColors.green],
              ),
            ),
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
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: body,
                  ),
                ),
              ],
            ),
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
  Widget build(BuildContext context) => Pressable(
    child: Material(
      color: AppColors.cream.withValues(alpha: 0.2),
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
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: active == null
          ? const SizedBox(width: double.infinity)
          : FadeSlideIn(child: _card(context, active)),
    );
  }

  Widget _card(BuildContext context, Order active) {
    final ready = active.status == OrderStatus.ready;
    final waiting = active.status == OrderStatus.pending;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Material(
        color: ready ? AppColors.sage : AppColors.card,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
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
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    ready
                        ? Icons.check_circle_rounded
                        : waiting
                        ? Icons.hourglass_top_rounded
                        : Icons.local_cafe_rounded,
                    color: AppColors.green,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ready
                            ? context.s.readyForPickup
                            : waiting
                            ? context.s.waitingForCafe
                            : context.s.beingPrepared,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        context.s.orderAt(active.id, active.branchName),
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
      decoration: InputDecoration(
        hintText: context.s.search,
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
    padding: const EdgeInsets.only(right: 10, top: 4, bottom: 4),
    child: Pressable(
      scale: 0.93,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? AppColors.green : AppColors.line,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.green.withValues(alpha: 0.30),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: Motion.medium,
            style: sans(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: selected ? Colors.white : AppColors.ink,
            ),
            child: Text(label),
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

/// Section title paired with a result count and a (stubbed) filter button —
/// the design's "N items" pill next to the grid.
class _ListHeader extends StatelessWidget {
  const _ListHeader({required this.title, required this.itemCount});

  final String title;
  final int itemCount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
    child: Row(
      children: [
        Expanded(child: Text(title, style: display(22))),
        Material(
          color: AppColors.card,
          shape: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: Motion.fast,
                  child: Text(
                    key: ValueKey(itemCount),
                    context.s.itemCount(itemCount),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                RoundIconButton(
                  icon: Icons.tune_rounded,
                  onTap: () => showMessage(context, context.s.filtersSoon),
                  color: AppColors.ink,
                  size: 36,
                  iconSize: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// A round, translucent, blurred-glass button — the favourite heart on the
/// hero and grid cards.
class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    this.color = AppColors.ink,
    this.size = 34,
    this.iconSize = 16,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.85,
    child: Material(
      color: Colors.white.withValues(alpha: 0.95),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: AnimatedSwitcher(
            duration: Motion.medium,
            switchInCurve: Curves.elasticOut,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              icon,
              key: ValueKey(icon),
              size: iconSize,
              color: color,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A drink card as in docs/ui/home_page.jpg: a rounded photo tile with the
/// favourite heart in its corner and a round green "+" overlapping its foot,
/// then the name, a subtitle, the prep time and the price underneath.
class _ItemCard extends ConsumerWidget {
  const _ItemCard({
    required this.item,
    required this.width,
    required this.heroPrefix,
    this.imageHeight,
  });

  final MenuItem item;
  final double width;

  /// The photo tile's height; square ([width]) when not given.
  final double? imageHeight;

  /// Keeps hero tags unique when the same drink is in two sections.
  final String heroPrefix;

  /// Height of everything below the photo tile.
  static const infoHeight = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFav = ref.watch(
      favoritesProvider.select((s) => s.contains(item.id)),
    );
    final tag = '$heroPrefix-${item.id}';
    final subtitle = menuSubtitle(item, context.lang);

    return Pressable(
      onTap: () => openItem(context, item, heroTag: tag, tint: AppColors.card),
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: width,
              height: imageHeight ?? width,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Hero(
                        tag: tag,
                        child: CoffeeThumb(
                          imageUrl: item.imageUrl,
                          category: item.category,
                          radius: 28,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _GlassIconButton(
                      icon: isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFav ? AppColors.terracotta : AppColors.ink,
                      size: 40,
                      iconSize: 20,
                      onTap: () =>
                          ref.read(favoritesProvider.notifier).toggle(item.id),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: _AddButton(
                      onTap: () => quickAdd(context, ref, item),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: infoHeight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(fontSize: 14, color: AppColors.muted),
                    ),
                    const SizedBox(height: 4),
                    _MetaRow(item: item),
                    const Spacer(),
                    Text(
                      money(item.price, context.lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "⚡ 5 min · Coffee": what the menu knows about the drink. (The mockup's
/// walking distance has no data behind it.)
class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.item});

  final MenuItem item;

  static const _amber = Color(0xFFB7791F);

  @override
  Widget build(BuildContext context) {
    final prep = item.prepMinutes;
    final category = item.category?.labelIn(context.lang);
    final muted = sans(fontSize: 14, color: AppColors.muted);
    // One line of text, so a long category or language trims with "…"
    // instead of overflowing the card.
    return SizedBox(
      height: 20,
      child: Text.rich(
        TextSpan(
          children: [
            if (prep != null) ...[
              const WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(Icons.bolt_rounded, size: 17, color: _amber),
              ),
              TextSpan(
                text: context.s.minutes(prep),
                style: sans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _amber,
                ),
              ),
            ],
            if (prep != null && category != null)
              TextSpan(text: ' · ', style: muted),
            if (category != null) TextSpan(text: category, style: muted),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// The round green "+" that adds one drink straight to the cart.
class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.88,
    child: Material(
      color: AppColors.green,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: AppColors.green.withValues(alpha: 0.5),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 52,
          height: 52,
          child: Icon(Icons.add_rounded, color: Colors.white, size: 30),
        ),
      ),
    ),
  );
}

/// The "Top picks" row: cards side by side, scrolled sideways.
class _PicksRow extends StatelessWidget {
  const _PicksRow({required this.items});

  final List<MenuItem> items;

  static const _cardWidth = 176.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _cardWidth + _ItemCard.infoHeight,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: 14),
      itemBuilder: (_, i) => FadeSlideIn(
        delay: Motion.stagger(i),
        offset: const Offset(30, 0),
        child: _ItemCard(item: items[i], width: _cardWidth, heroPrefix: 'pick'),
      ),
    ),
  );
}

/// Every drink in the filter as a staggered (masonry) grid: two columns of
/// cards whose photos differ in height, each new card going into whichever
/// column is shorter so both end level.
class _DrinkGrid extends StatelessWidget {
  const _DrinkGrid({super.key, required this.items});

  final List<MenuItem> items;

  static const _gap = 14.0;

  /// Photo height as a share of the card width, cycled by position.
  static const _ratios = [1.0, 1.32, 1.18, 0.92, 1.24, 1.06];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = (box.maxWidth - _gap) / 2;
      final columns = [<Widget>[], <Widget>[]];
      final heights = [0.0, 0.0];
      for (var i = 0; i < items.length; i++) {
        final imageHeight = w * _ratios[i % _ratios.length];
        final c = heights[0] <= heights[1] ? 0 : 1;
        if (columns[c].isNotEmpty) columns[c].add(const SizedBox(height: 8));
        columns[c].add(
          FadeSlideIn(
            delay: Motion.stagger(i),
            offset: const Offset(0, 36),
            child: _ItemCard(
              item: items[i],
              width: w,
              imageHeight: imageHeight,
              heroPrefix: 'grid',
            ),
          ),
        );
        heights[c] += imageHeight + _ItemCard.infoHeight + 8;
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Column(children: columns[0])),
          const SizedBox(width: _gap),
          Expanded(child: Column(children: columns[1])),
        ],
      );
    },
  );
}
