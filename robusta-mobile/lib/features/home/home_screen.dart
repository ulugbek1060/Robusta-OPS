import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../data/models/cart.dart';
import '../../data/models/menu.dart';
import '../../data/models/order.dart';
import '../shop/shop_row.dart';
import '../../state/shop_state.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/push_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/logo_refresh.dart';
import '../../widgets/motion.dart';
import '../branches/branch_screen.dart';
import '../branches/branch_sheet.dart';
import '../branches/branches_map_screen.dart';
import 'banner_carousel.dart';
import 'branch_carousel.dart';
import '../menu/item_detail_screen.dart';
import '../orders/order_detail_screen.dart';
import '../../core/app_icons.dart';

/// Adds one drink to the cart and confirms with a snackbar that links to the
/// cart. True when it was added.
Future<bool> quickAdd(
  BuildContext context,
  WidgetRef ref,
  MenuItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final s = context.s;
  try {
    await ref.read(cartProvider.notifier).add(item);
    showSnack(
      messenger,
      s.added(item.name),
      kind: SnackKind.success,
      actionLabel: s.viewCart,
      onAction: () => ref.read(tabIndexProvider.notifier).go(1),
    );
    return true;
  } catch (e) {
    showSnack(messenger, errorText(e, s), kind: SnackKind.error);
    return false;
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

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

/// The menu is one scroll: branches, top sellers, then a section per category. The
/// category chips stay pinned at the top and follow the scroll (the chip of
/// the section under them is selected); tapping one scrolls to its section.
class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scroll = ScrollController();
  final _chips = ScrollController();

  /// The pinned chip bar, measured to know where content goes under it.
  final _barKey = GlobalKey();

  /// One key per category section, and per chip (to bring it into view).
  final _sectionKeys = <MenuCategory, GlobalKey>{};
  final _chipKeys = <MenuCategory?, GlobalKey>{};

  /// `null` is "All": the top of the menu, before the first section.
  MenuCategory? _active;

  /// While a chip's scroll is running, the spy stays quiet so the chips
  /// do not flicker through every section on the way.
  bool _jumping = false;

  /// The sections on screen, in order, as last built.
  List<MenuCategory> _order = const [];

  /// Space after the last section: just enough for it to scroll up under
  /// the chips like the others, and never less than the nav bar needs.
  double _tail = _minTail;
  static const _minTail = 120.0;

  /// Re-measures [_tail] once the frame is laid out.
  void _fitTail() {
    if (!mounted || !_scroll.hasClients || _order.isEmpty) return;
    final box =
        _sectionKeys[_order.last]?.currentContext?.findRenderObject()
            as RenderBox?;
    if (box == null || !box.hasSize) return;
    final room = _scroll.position.viewportDimension - _ChipBar.height;
    final next = (room - box.size.height).clamp(_minTail, double.infinity);
    if ((next - _tail).abs() > 1) setState(() => _tail = next);
  }

  GlobalKey _sectionKey(MenuCategory c) =>
      _sectionKeys.putIfAbsent(c, GlobalKey.new);
  GlobalKey _chipKey(MenuCategory? c) =>
      _chipKeys.putIfAbsent(c, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_spyAfterLayout);
  }

  bool _spyQueued = false;

  /// The scroll listener fires before the new frame is laid out, when the
  /// sections still report where they were; look once the frame is done.
  void _spyAfterLayout() {
    if (_spyQueued) return;
    _spyQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _spyQueued = false;
      if (mounted) _spy();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _chips.dispose();
    super.dispose();
  }

  final _viewKey = GlobalKey();

  /// Where the bar's bottom edge sits once pinned: the list's top plus the
  /// bar. (Before the header has scrolled away the bar is lower; a jump
  /// has to aim for where it will be.)
  double? _pinnedLine() {
    final box = _viewKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy + _ChipBar.height;
  }

  /// The bottom edge of the pinned bar, in global coordinates.
  double? _barBottom() {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset(0, box.size.height)).dy;
  }

  double? _sectionTop(MenuCategory c) {
    final box =
        _sectionKeys[c]?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  /// Selects the chip of the last section whose top has passed under the bar.
  void _spy() {
    final start = _menuStart();
    if (_jumping) return;
    // Above the menu (branches and top sellers in view, the chips not yet
    // pinned), no section is under the chips: that is "All". Measured by
    // offset, since the chip bar may be off screen there.
    if (start != null && _scroll.offset < start - 1) {
      if (_active != null) _select(null);
      return;
    }
    final line = _barBottom();
    if (line == null) return;
    MenuCategory? next;
    for (final c in _order) {
      final top = _sectionTop(c);
      if (top != null && top <= line + 24) next = c;
    }
    if (next != _active) _select(next);
  }

  void _select(MenuCategory? c) {
    setState(() => _active = c);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealChip(c));
  }

  /// Slides the chip row so the selected chip sits in the middle.
  void _revealChip(MenuCategory? c) {
    final chip = _chipKeys[c]?.currentContext?.findRenderObject() as RenderBox?;
    final row = _chips.hasClients
        ? _chips.position.context.notificationContext?.findRenderObject()
              as RenderBox?
        : null;
    if (chip == null || row == null || !chip.attached) return;
    final x = chip.localToGlobal(Offset.zero, ancestor: row).dx;
    final target = (_chips.offset + x - (row.size.width - chip.size.width) / 2)
        .clamp(0.0, _chips.position.maxScrollExtent);
    _chips.animateTo(target, duration: Motion.medium, curve: Motion.curve);
  }

  /// Scrolls the section of [c] (or, for "All", the menu's start) up to
  /// just under the pinned chips.
  Future<void> _jumpTo(MenuCategory? c) async {
    _select(c);
    final line = _pinnedLine();
    if (line == null || !_scroll.hasClients) return;
    final double target;
    if (c == null) {
      // "All" is the menu's start: the header scrolled away, chips pinned.
      target = _menuStart() ?? 0;
    } else {
      final top = _sectionTop(c);
      if (top == null) return;
      target = _scroll.offset + top - line;
    }
    _jumping = true;
    await _scroll.animateTo(
      target.clamp(0.0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
    );
    _jumping = false;
  }

  /// Marks where the menu begins, just under the chip bar.
  final _topKey = GlobalKey();

  /// The scroll offset at which the chip bar pins (the menu's top), noted
  /// whenever that spot is on screen and so can be measured exactly.
  double? _menuStartOffset;

  double? _menuStart() {
    final box = _topKey.currentContext?.findRenderObject() as RenderBox?;
    final line = _pinnedLine();
    if (box != null && line != null && box.attached && _scroll.hasClients) {
      final top = box.localToGlobal(Offset.zero).dy;
      // Only trust it while it is in view; off screen it may be stale.
      if (top >= line - 1 - _ChipBar.height &&
          top <= MediaQuery.sizeOf(context).height) {
        _menuStartOffset = _scroll.offset + top - line;
      }
    }
    return _menuStartOffset;
  }

  Future<void> _refresh() async {
    ref.invalidate(branchesProvider);
    ref.invalidate(ordersProvider);
    ref.invalidate(cartProvider);
    ref.invalidate(menuProvider);
    ref.invalidate(topSellersProvider);
    ref.invalidate(bannersProvider);
    ref.invalidate(shopProductsProvider);
    await ref.read(menuProvider.future).catchError((_) => <MenuItem>[]);
  }

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuProvider);
    final query = ref.watch(menuSearchProvider);

    return SafeArea(
      bottom: false,
      child: LogoRefresh(
        onRefresh: _refresh,
        child: CustomScrollView(
          key: _viewKey,
          controller: _scroll,
          // Builds the menu's sections even while the branch and top-seller
          // rows push them below the screen, so a chip can measure and jump
          // to its section straight away.
          scrollCacheExtent: const ScrollCacheExtent.pixels(1600),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: FadeSlideIn(child: _Header())),
            const SliverToBoxAdapter(child: _BranchCard()),
            const SliverToBoxAdapter(child: _ActiveOrder()),
            // Every branch with its photo and drinks; out of the way while searching.
            if (query.trim().isEmpty) ...[
              // The owner's banners (docs/banners.md); nothing at all when there are none.
              const SliverToBoxAdapter(child: BannerCarousel()),
              const SliverToBoxAdapter(child: BranchCarousel()),
              // What sells best, under the branches.
              const SliverToBoxAdapter(child: TopSellersRow()),
              // Coffee to take home, from the shelf (docs/products.md).
              const SliverToBoxAdapter(child: ShopRow()),
            ],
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
              data: (items) => _menuSlivers(context, items, query),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _menuSlivers(
    BuildContext context,
    List<MenuItem> items,
    String query,
  ) {
    final matches = [
      for (final i in items)
        if (matchesQuery(i, query)) i,
    ];
    final sections = <MenuCategory, List<MenuItem>>{
      for (final c in MenuCategory.values)
        c: [
          for (final i in matches)
            if ((i.category ?? MenuCategory.other) == c) i,
        ],
    }..removeWhere((_, list) => list.isEmpty);
    _order = sections.keys.toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitTail());
    // A section the search emptied cannot stay selected.
    if (_active != null && !sections.containsKey(_active)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _select(null);
      });
    }

    return [
      SliverPersistentHeader(
        pinned: true,
        delegate: _ChipBar(
          barKey: _barKey,
          controller: _chips,
          chips: [
            _CategoryChip(
              key: _chipKey(null),
              label: context.s.all,
              selected: _active == null,
              onTap: () => _jumpTo(null),
            ),
            for (final c in sections.keys)
              _CategoryChip(
                key: _chipKey(c),
                label: c.labelIn(context.lang),
                selected: _active == c,
                onTap: () => _jumpTo(c),
              ),
          ],
        ),
      ),
      SliverToBoxAdapter(child: SizedBox(key: _topKey, height: 0)),
      if (sections.isEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x7l),
            child: Center(
              child: Text(
                context.s.nothingMatches,
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ),
        )
      else
        // One box for every section, so each one can always be measured
        // (lazily built slivers would drop the ones scrolled far away).
        SliverToBoxAdapter(
          child: Column(
            children: [
              const _PricesNote(),
              for (final MapEntry(key: c, value: list) in sections.entries)
                Column(
                  key: _sectionKey(c),
                  children: [
                    _SectionHeader(
                      key: ValueKey('section-${c.label}'),
                      title: c.labelIn(context.lang),
                      itemCount: list.length,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.page,
                      ),
                      child: DrinkGrid(items: list),
                    ),
                  ],
                ),
            ],
          ),
        ),
      // Room for the last section to scroll right up under the chips.
      SliverToBoxAdapter(child: SizedBox(height: _tail)),
    ];
  }
}

/// The pinned category chips: on the page's backdrop while in place, and
/// frosted glass with a soft shadow once content scrolls under them.
class _ChipBar extends SliverPersistentHeaderDelegate {
  _ChipBar({
    required this.barKey,
    required this.controller,
    required this.chips,
  });

  final GlobalKey barKey;
  final ScrollController controller;
  final List<Widget> chips;

  static const height = AppSize.chipBar;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ClipRect(
        clipBehavior: overlaps ? Clip.hardEdge : Clip.none,
        child: BackdropFilter(
          enabled: overlaps,
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: _chipBarBody(overlaps),
        ),
      );

  Widget _chipBarBody(bool overlaps) => AnimatedContainer(
    key: barKey,
    duration: Motion.fast,
    decoration: BoxDecoration(
      color: overlaps
          ? AppColors.cream.withValues(alpha: 0.82)
          : AppColors.cream.withValues(alpha: 0),
      boxShadow: overlaps
          ? [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.07),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ]
          : const [],
    ),
    // Not a lazy list: every chip stays built, so any of them can be
    // measured and slid into view (there are only a handful).
    child: SingleChildScrollView(
      key: const ValueKey('home-chip-bar'),
      controller: controller,
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.xs,
        AppSpace.page,
        AppSpace.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: chips,
      ),
    ),
  );

  @override
  bool shouldRebuild(_ChipBar old) => true;
}

/// A category's title over its grid, with how many drinks it holds.
/// Before a branch is chosen the menu shows chain prices; with more than one
/// branch, say that the chosen one may charge differently.
class _PricesNote extends ConsumerWidget {
  const _PricesNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(currentBranchProvider) != null;
    final many = (ref.watch(branchesProvider).value?.length ?? 0) > 1;
    if (chosen || !many) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.x2l,
        AppSpace.page,
        0,
      ),
      child: Row(
        children: [
          Icon(AppIcons.info, size: AppIcon.sm, color: AppColors.muted),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              context.s.pricesMayDiffer,
              style: sans(fontSize: AppFont.body, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    super.key,
    required this.title,
    required this.itemCount,
  });

  final String title;
  final int itemCount;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.x6l,
      AppSpace.page,
      AppSpace.xl,
    ),
    child: Row(
      children: [
        Expanded(child: Text(title, style: display(AppFont.h2))),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.xl,
            vertical: AppSpace.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            context.s.itemCount(itemCount),
            style: sans(
              fontSize: AppFont.body,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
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
    final notificationsOn = ref.watch(pushProvider.select((p) => p.on));
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.x2l,
        AppSpace.page,
        AppSpace.page,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.s.hello,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: AppFont.h3,
                  ),
                ),
                Text(
                  first.isEmpty ? context.s.welcome : first,
                  style: display(AppFont.h1),
                ),
              ],
            ),
          ),
          RoundIconButton(
            icon: notificationsOn
                ? AppIcons.notifications
                : AppIcons.notificationsOff,
            onTap: () async {
              final push = ref.read(pushProvider.notifier);
              await push.setEnabled(!notificationsOn);
              if (!context.mounted) return;
              final state = ref.read(pushProvider);
              if (state.enabled && !state.granted) {
                showMessage(context, context.s.allowNotifications);
              } else {
                showMessage(
                  context,
                  state.enabled
                      ? context.s.notificationsOn
                      : context.s.notificationsOff,
                );
              }
            },
            color: notificationsOn ? AppColors.ink : AppColors.muted,
            size: AppSize.roundButton,
          ),
          const SizedBox(width: AppSpace.md),
          // The branches map, where the coffee cup used to be
          // (docs/mobile-map-section.md). Profile is still its own tab.
          Semantics(
            button: true,
            label: context.s.branchesOnMap,
            child: Pressable(
              scale: 0.9,
              onTap: () => openBranchesMap(context),
              child: Container(
                width: AppSize.roundButton,
                height: AppSize.roundButton,
                decoration: BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.green.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(
                  AppIcons.map,
                  color: Colors.white,
                  size: AppIcon.lg,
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
                  style: display(AppFont.h3, color: AppColors.onGreen),
                ),
              ),
              const SizedBox(width: AppSpace.lg),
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
                style: overline(
                  color: AppColors.onGreen.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: AppSpace.xs),
              // Tap the branch to see its page: photo, bio, its own menu.
              Pressable(
                scale: 0.98,
                onTap: () => openBranch(context, b),
                child: Row(
                  children: [
                    BranchLogo(branch: b, size: 40, ring: true),
                    const SizedBox(width: AppSpace.lg),
                    Expanded(
                      child: Text(
                        b.name,
                        style: display(AppFont.h1, color: AppColors.onGreen),
                      ),
                    ),
                    Icon(
                      AppIcons.forward,
                      color: AppColors.onGreen.withValues(alpha: 0.8),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: b.isOpen
                          ? AppColors.greenSoft
                          : AppColors.terracotta,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      b.isOpen
                          ? context.s.openUntil(b.closesAt)
                          : context.s.closedOpensAt(b.opensAt),
                      style: TextStyle(
                        color: AppColors.onGreen.withValues(alpha: 0.85),
                        fontSize: AppFont.bodyMd,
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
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
            decoration: BoxDecoration(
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
                      color: AppColors.onGreen.withValues(alpha: 0.10),
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.x4l),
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
      color: AppColors.onGreen.withValues(alpha: 0.2),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x3l,
            vertical: AppSpace.md,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.onGreen,
              fontWeight: FontWeight.w700,
              fontSize: AppFont.bodyMd,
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
      padding: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.lg,
        AppSpace.page,
        0,
      ),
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
            padding: const EdgeInsets.all(AppSpace.x2l),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    ready
                        ? AppIcons.ready
                        : waiting
                        ? AppIcons.waiting
                        : AppIcons.preparing,
                    color: AppColors.green,
                    size: AppIcon.md,
                  ),
                ),
                const SizedBox(width: AppSpace.lg),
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
                          fontSize: AppFont.title,
                        ),
                      ),
                      Text(
                        context.s.orderAt(active.id, active.branchName),
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: AppFont.body,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(AppIcons.forward, color: AppColors.muted),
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
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.page,
      AppSpace.page,
      AppSpace.x2l,
    ),
    child: TextField(
      onChanged: ref.read(menuSearchProvider.notifier).set,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: context.s.search,
        prefixIcon: Icon(AppIcons.search, color: AppColors.muted),
        prefixIconConstraints: BoxConstraints(minWidth: 52),
        contentPadding: EdgeInsets.symmetric(vertical: AppSpace.x2l),
      ),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      right: AppSpace.md,
      top: AppSpace.xxs,
      bottom: AppSpace.xxs,
    ),
    child: Pressable(
      scale: 0.93,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.medium,
        curve: Motion.curve,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4l),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : AppColors.surface,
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
              fontSize: AppFont.bodyLg,
              color: selected ? Colors.white : AppColors.ink,
            ),
            child: Text(label),
          ),
        ),
      ),
    ),
  );
}

/// A round, translucent, blurred-glass button — the favourite heart on the
/// hero and grid cards.
class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    this.color,
    this.size = 34,
    this.iconSize = 16,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.85,
    child: Material(
      color: AppColors.surface.withValues(alpha: 0.95),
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
              color: color ?? AppColors.ink,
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
class DrinkCard extends ConsumerWidget {
  const DrinkCard({
    super.key,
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
  static const infoHeight = 104.0;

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
                    // The add button's notch is cut out of the photo, so the
                    // page's backdrop shows through it.
                    child: ClipPath(
                      clipper: const _NotchedTileClipper(),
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
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _GlassIconButton(
                      icon: isFav ? AppIcons.savedActive : AppIcons.saved,
                      color: isFav ? AppColors.terracotta : AppColors.ink,
                      size: 36,
                      iconSize: AppIcon.md,
                      onTap: () =>
                          ref.read(favoritesProvider.notifier).toggle(item.id),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.xxs,
                  AppSpace.lg,
                  AppSpace.xxs,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.titleLg,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: AppSpace.hair),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.bodyMd,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    _MetaRow(item: item),
                    const Spacer(),
                    Text(
                      money(item.price, context.lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.titleMd,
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
    final muted = sans(fontSize: AppFont.bodyMd, color: AppColors.muted);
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
                child: Icon(AppIcons.prepTime, size: AppIcon.sm, color: _amber),
              ),
              TextSpan(
                text: context.s.minutes(prep),
                style: sans(
                  fontSize: AppFont.bodyMd,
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
/// The quick-add button, set into the photo's bottom-right corner: a notch
/// in the page colour cut out of the tile (with soft inside curves where it
/// meets the edges), holding a rounded-square green button whose outer corner
/// follows the tile's. A tap turns the "+" into a tick for a moment.
class _AddButton extends StatefulWidget {
  const _AddButton({required this.onTap});

  /// True when the drink went into the cart.
  final Future<bool> Function() onTap;

  /// The photo tile's corner radius; the button's outer corner follows it.
  static const double tileRadius = 28;
  static const double _button = 42;
  static const double _gap = 5;
  static const double _radius = 15;

  /// The inside curves where the notch meets the tile's edges.
  static const double _fillet = 12;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _done = false;
  bool _busy = false;
  Timer? _reset;

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_busy) return;
    _busy = true;
    final ok = await widget.onTap();
    _busy = false;
    if (!mounted || !ok) return;
    setState(() => _done = true);
    _reset?.cancel();
    _reset = Timer(const Duration(milliseconds: 1300), () {
      if (mounted) setState(() => _done = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    const notch = _AddButton._button + _AddButton._gap;
    const box = notch + _AddButton._fillet;
    const inner = _AddButton._radius;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(inner),
        topRight: const Radius.circular(inner),
        bottomLeft: const Radius.circular(inner),
        // Concentric with the tile's corner.
        bottomRight: Radius.circular(_AddButton.tileRadius - _AddButton._gap),
      ),
    );
    return SizedBox(
      width: box,
      height: box,
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(
            right: _AddButton._gap,
            bottom: _AddButton._gap,
          ),
          child: Pressable(
            scale: 0.88,
            child: Material(
              // Deep green for the tick, in both themes.
              color: _done ? AppPalette.light.forest : AppColors.green,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _tap,
                child: SizedBox(
                  width: _AddButton._button,
                  height: _AddButton._button,
                  child: AnimatedSwitcher(
                    duration: Motion.medium,
                    switchInCurve: Curves.easeOutBack,
                    transitionBuilder: (c, a) => RotationTransition(
                      turns: Tween(begin: -0.25, end: 0.0).animate(a),
                      child: ScaleTransition(scale: a, child: c),
                    ),
                    child: Icon(
                      _done ? AppIcons.check : AppIcons.add,
                      key: ValueKey(_done),
                      color: AppColors.onGreen,
                      size: AppIcon.lg,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The notch for [_AddButton] in a box of [size] at the tile's bottom-right
/// corner: a rounded inner corner of [radius], and concave fillets of
/// [fillet] where it meets the tile's right and bottom edges.
Path _notchPath(Size size, double fillet, double radius) {
  final w = size.width, h = size.height, f = fillet, r = radius;
  return Path()
    ..moveTo(w, 0)
    // Fillet down from the tile's right edge.
    ..arcToPoint(Offset(w - f, f), radius: Radius.circular(f))
    ..lineTo(f + r, f)
    // The notch's own rounded corner.
    ..arcToPoint(Offset(f, f + r), radius: Radius.circular(r), clockwise: false)
    ..lineTo(f, h - f)
    // Fillet out to the tile's bottom edge.
    ..arcToPoint(Offset(0, h), radius: Radius.circular(f))
    ..lineTo(w, h)
    ..close();
}

/// The photo tile with [_AddButton]'s notch cut out of its corner.
class _NotchedTileClipper extends CustomClipper<Path> {
  const _NotchedTileClipper();

  @override
  Path getClip(Size size) {
    const box = _AddButton._button + _AddButton._gap + _AddButton._fillet;
    final tile = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(_AddButton.tileRadius),
        ),
      );
    final notch = _notchPath(
      const Size(box, box),
      _AddButton._fillet,
      _AddButton._radius + _AddButton._gap,
    ).shift(Offset(size.width - box, size.height - box));
    return Path.combine(PathOperation.difference, tile, notch);
  }

  @override
  bool shouldReclip(_NotchedTileClipper old) => false;
}

/// Every drink in the filter as a staggered (masonry) grid: two columns of
/// cards whose photos differ in height, each new card going into whichever
/// column is shorter so both end level.
class DrinkGrid extends StatelessWidget {
  const DrinkGrid({super.key, required this.items, this.heroPrefix = 'grid'});

  final List<MenuItem> items;

  /// Keeps hero tags unique when the same drink is on two screens.
  final String heroPrefix;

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
        if (columns[c].isNotEmpty) {
          columns[c].add(const SizedBox(height: AppSpace.sm));
        }
        columns[c].add(
          FadeSlideIn(
            delay: Motion.stagger(i),
            offset: const Offset(0, 36),
            child: DrinkCard(
              item: items[i],
              width: w,
              imageHeight: imageHeight,
              heroPrefix: heroPrefix,
            ),
          ),
        );
        heights[c] += imageHeight + DrinkCard.infoHeight + AppSpace.sm;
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
