import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show OverScrollHeaderStretchConfiguration;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/cart.dart';
import '../../data/models/line_choice.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/choices_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../branches/branch_sheet.dart';

/// The product page (docs/ui/photo_2026-11-13_22-38-01.jpg): a large photo
/// that collapses into a white bar as the page scrolls, then where it is made,
/// the name, prep time, size, options (sugar…) and "save as my usual", with
/// quantity and "Add" pinned at the foot.
///
/// Sizes and option groups come from the menu (docs/mobile-item-options.md);
/// until the server sends them, coffee and tea offer a free sugar choice.
class ItemDetailScreen extends ConsumerStatefulWidget {
  const ItemDetailScreen({
    super.key,
    required this.item,
    this.heroTag,
    this.tint,
  });

  final MenuItem item;

  /// The tag the opening card wrapped its cup in, so the cup flies here.
  final String? heroTag;

  /// The opening card's colour; the photo's backdrop wears it.
  final Color? tint;

  @override
  ConsumerState<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends ConsumerState<ItemDetailScreen> {
  int _qty = 1;
  bool _busy = false;
  late LineChoice _choice;
  late bool _usual;

  /// The big name heading in the page; once it slides under the collapsed
  /// bar, the bar takes over the name ([_titleShown]).
  final _nameKey = GlobalKey();
  final _titleShown = ValueNotifier(false);

  MenuItem get _item => widget.item;

  @override
  void dispose() {
    _titleShown.dispose();
    super.dispose();
  }

  /// Hands the name to the bar once the page's heading has scrolled under
  /// it, and back when it comes out again.
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    final box = _nameKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    final barBottom = MediaQuery.paddingOf(context).top + _PhotoHeader.bar;
    final nameBottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    _titleShown.value = nameBottom < barBottom;
    return false;
  }

  @override
  void initState() {
    super.initState();
    // Start from the drink's usual if it has one, else its defaults.
    final usual = ref.read(usualsProvider)[_item.id];
    _usual = usual != null;
    _choice = (usual ?? const LineChoice()).withDefaults(
      _item,
      drinkOptionGroups(_item, S(AppLang.en)),
    );
  }

  List<OptionGroup> get _groups => drinkOptionGroups(_item, context.s);

  void _update(LineChoice next) {
    setState(() => _choice = next);
    // A usual follows the choices while it is switched on.
    if (_usual) ref.read(usualsProvider.notifier).put(_item.id, next);
  }

  void _toggleUsual(bool on) {
    setState(() => _usual = on);
    final usuals = ref.read(usualsProvider.notifier);
    if (on) {
      usuals.put(_item.id, _choice);
      showMessage(context, context.s.usualSaved, kind: SnackKind.success);
    } else {
      usuals.remove(_item.id);
    }
  }

  /// Adds the chosen size and stays on the page, so another size can be
  /// added too (say 2 × S, then 3 × L); "In your order" shows what is in.
  Future<void> _setLineQty(String key, int qty) async {
    try {
      await ref.read(cartProvider.notifier).setQty(key, qty);
    } catch (e) {
      if (mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
    }
  }

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final s = context.s;
    // Read now: this page may be gone by the time "View cart" is tapped.
    final tabs = ref.read(tabIndexProvider.notifier);
    final size = _item.sizes.length > 1 ? _choice.sizeOf(_item) : null;
    final name = size == null ? _item.name : '${_item.name} · ${size.label}';
    final qty = _qty;
    setState(() => _busy = true);
    try {
      await ref
          .read(cartProvider.notifier)
          .add(_item, qty: _qty, choice: _choice);
      if (mounted) setState(() => _qty = 1);
      showSnack(
        messenger,
        s.addedQty(qty, name),
        kind: SnackKind.success,
        actionLabel: s.viewCart,
        onAction: () {
          if (mounted) nav.pop();
          tabs.go(1);
        },
      );
    } catch (e) {
      if (mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(
      favoritesProvider.select((f) => f.contains(_item.id)),
    );
    final branch = ref.watch(currentBranchProvider);
    // This drink's lines in the cart, one per size.
    final inCart = [...?ref.watch(cartProvider).value?.linesOf(_item.id)];
    final groups = _groups;
    final unit = _choice.unitPrice(_item, groups);
    final topPad = MediaQuery.paddingOf(context).top;

    // Each section rises in a beat after the one above it.
    var beat = 0;
    Widget enter(Widget child) => FadeSlideIn(
      delay: Motion.stagger(beat++, stepMs: 60) + Motion.fast,
      offset: const Offset(0, 22),
      child: child,
    );

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: Column(
        children: [
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _PhotoHeader(
                      item: _item,
                      heroTag: widget.heroTag,
                      tint: widget.tint ?? AppColors.card,
                      topPad: topPad,
                      saved: saved,
                      titleShown: _titleShown,
                      onBack: () => Navigator.of(context).pop(),
                      onSave: () =>
                          ref.read(favoritesProvider.notifier).toggle(_item.id),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.page,
                      AppSpace.page,
                      AppSpace.page,
                      AppSpace.x8l,
                    ),
                    sliver: SliverList.list(
                      children: [
                        if (branch != null)
                          enter(
                            _BranchRow(
                              branch: branch,
                              onTap: () => showBranchSheet(context),
                            ),
                          ),
                        enter(
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.x2l),
                            child: Text(
                              _item.name,
                              key: _nameKey,
                              style: display(AppFont.display),
                            ),
                          ),
                        ),
                        if (_item.description.isNotEmpty)
                          enter(
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpace.sm),
                              child: Text(
                                _item.description,
                                style: sans(
                                  fontSize: AppFont.bodyLg,
                                  color: AppColors.muted,
                                ).copyWith(height: 1.45),
                              ),
                            ),
                          ),
                        enter(
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.xl),
                            child: _InfoPills(item: _item),
                          ),
                        ),
                        if (_item.sizes.length > 1)
                          enter(
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpace.x6l),
                              child: _SizePicker(
                                item: _item,
                                inCart: {
                                  for (final l in inCart)
                                    if (l.sizeId != null) l.sizeId!: l.qty,
                                },
                                chosen: _choice.sizeOf(_item),
                                onPick: (id) =>
                                    _update(_choice.copyWith(sizeId: id)),
                              ),
                            ),
                          ),
                        if (inCart.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.xl),
                            child: _InCart(
                              lines: inCart,
                              showSizes: _item.sizes.length > 1,
                              onQty: _setLineQty,
                            ),
                          ),
                        if (groups.isNotEmpty) ...[
                          enter(
                            Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpace.x6l,
                                bottom: AppSpace.lg,
                              ),
                              child: Text(
                                _item.optionGroups.isEmpty
                                    ? context.s.sweetness
                                    : context.s.options,
                                style: sans(
                                  fontSize: AppFont.h3,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                ),
                              ),
                            ),
                          ),
                          for (final g in groups)
                            enter(
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpace.lg,
                                ),
                                child: _OptionCard(
                                  group: g,
                                  choice: _choice,
                                  onPick: (id) =>
                                      _update(_choice.toggle(g, id)),
                                ),
                              ),
                            ),
                        ],
                        enter(
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.xs),
                            child: _CardRow(
                              icon: _usual
                                  ? AppIcons.bookmarkActive
                                  : AppIcons.bookmark,
                              iconColor: _usual
                                  ? AppColors.green
                                  : AppColors.ink,
                              title: context.s.saveAsUsual,
                              subtitle: context.s.saveAsUsualBody,
                              trailing: Switch(
                                value: _usual,
                                activeThumbColor: Colors.white,
                                activeTrackColor: AppColors.green,
                                onChanged: _toggleUsual,
                              ),
                              onTap: () => _toggleUsual(!_usual),
                            ),
                          ),
                        ),
                        if (_item.ingredients.isNotEmpty)
                          enter(
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpace.x6l),
                              child: _Ingredients(item: _item),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _AddBar(
            summary: choiceSummary(_item, _choice, context.s),
            qty: _qty,
            total: unit * _qty,
            busy: _busy,
            onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
            onPlus: _qty < 99 ? () => setState(() => _qty++) : null,
            onAdd: _add,
          ),
        ],
      ),
    );
  }
}

/// The photo at the top. Pulled down it zooms in; scrolled up it drifts
/// slower than the page (parallax) and its corners straighten, and as the
/// photo runs out a white bar settles in behind back and heart.
///
/// The bar's title is not tied to the scroll: it rises into place on its own
/// clock once the page's name heading has gone under the bar ([titleShown]),
/// so the name is never on screen twice, and drops away when it comes back.
class _PhotoHeader extends SliverPersistentHeaderDelegate {
  _PhotoHeader({
    required this.item,
    required this.heroTag,
    required this.tint,
    required this.topPad,
    required this.saved,
    required this.titleShown,
    required this.onBack,
    required this.onSave,
  });

  final MenuItem item;
  final String? heroTag;
  final Color tint;
  final double topPad;
  final bool saved;
  final ValueListenable<bool> titleShown;
  final VoidCallback onBack;
  final VoidCallback onSave;

  static const _photo = 360.0;
  static const bar = 58.0;

  @override
  double get maxExtent => topPad + _photo;

  @override
  double get minExtent => topPad + bar;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0); // 0 open, 1 collapsed
    // The white comes in over the last stretch of the collapse, as the photo
    // runs out, so a half-collapsed header is never muddy.
    final fill = Curves.easeInOut.transform(((t - 0.55) / 0.4).clamp(0.0, 1.0));
    // The hairline and shadow only once fully pinned, with content beneath.
    final edge = ((t - 0.95) / 0.05).clamp(0.0, 1.0);
    final radius = 32 * (1 - t);

    Widget cup = CoffeeThumb(
      imageUrl: item.imageUrl,
      category: item.category,
      radius: 0,
      fit: BoxFit.cover,
    );
    if (heroTag != null) cup = Hero(tag: heroTag!, child: cup);

    return Stack(
      fit: StackFit.expand,
      children: [
        // The photo, in a frame whose bottom corners round off when open.
        // Pulled down (the header taller than its max) it grows and zooms;
        // pushed up it slides at half the page's speed (parallax) and dims
        // a touch toward the end.
        ClipRRect(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
          child: ColoredBox(
            color: tint,
            child: LayoutBuilder(
              builder: (context, box) {
                final height = math.max(box.maxHeight, maxExtent);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -shrinkOffset * 0.5,
                      height: height,
                      child: Opacity(opacity: 1 - fill, child: cup),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        // A soft shade at the top keeps the buttons readable on any photo.
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [
                  Colors.black.withValues(alpha: 0.18 * (1 - t)),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        // The collapsed bar: white, with a hairline once pinned.
        if (fill > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: minExtent,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.cream.withValues(alpha: fill),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.line.withValues(alpha: edge),
                      width: 0.5,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.05 * edge),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        // The bar's title, handed over from the page's heading.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: bar,
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: titleShown,
              builder: (context, shown, _) => ClipRect(
                child: AnimatedSlide(
                  offset: shown ? Offset.zero : const Offset(0, 0.45),
                  duration: Motion.medium,
                  curve: shown ? Motion.emphasized : Curves.easeIn,
                  child: AnimatedOpacity(
                    opacity: shown ? 1 : 0,
                    duration: shown ? Motion.medium : Motion.fast,
                    curve: Motion.curve,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 72),
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: sans(
                            fontSize: AppFont.titleMd,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: topPad + (bar - 42) / 2,
          left: AppSpace.page,
          right: AppSpace.page,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RoundIconButton(icon: AppIcons.back, onTap: onBack, size: 42),
              RoundIconButton(
                icon: saved ? AppIcons.savedActive : AppIcons.saved,
                color: saved ? AppColors.terracotta : AppColors.ink,
                onTap: onSave,
                size: 42,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_PhotoHeader old) =>
      old.saved != saved ||
      old.topPad != topPad ||
      old.item != item ||
      old.titleShown != titleShown;
}

/// Where the drink is made: the cart's branch, tap to change it.
class _BranchRow extends StatelessWidget {
  const _BranchRow({required this.branch, required this.onTap});

  final Branch branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.98,
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            AppIcons.branchActive,
            color: Colors.white,
            size: AppIcon.md,
          ),
        ),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                branch.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(
                  fontSize: AppFont.title,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              Text(
                branch.isOpen
                    ? (branch.address.isNotEmpty
                          ? branch.address
                          : context.s.openUntilShort(branch.closesAt))
                    : context.s.closedNow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(
                  fontSize: AppFont.body,
                  color: branch.isOpen ? AppColors.muted : AppColors.terracotta,
                ),
              ),
            ],
          ),
        ),
        Icon(AppIcons.forward, color: AppColors.muted),
      ],
    ),
  );
}

/// "⏱ ~5 min", caffeine and calories as soft pills.
class _InfoPills extends StatelessWidget {
  const _InfoPills({required this.item});

  final MenuItem item;

  static const _amber = Color(0xFFB7791F);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    Widget pill(IconData icon, String text, Color fgIn, Color bgIn) {
      final (fg, bg) = softPair((fgIn, bgIn));
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xl,
          vertical: AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppIcon.sm, color: fg),
            const SizedBox(width: AppSpace.xs),
            Text(
              text,
              style: sans(
                fontSize: AppFont.body,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: AppSpace.md,
      runSpacing: AppSpace.md,
      children: [
        if (item.prepMinutes != null)
          pill(
            AppIcons.prepTime,
            '~${s.minutes(item.prepMinutes!)}',
            _amber,
            const Color(0xFFFBF0DF),
          ),
        if (item.caffeineMg != null)
          pill(
            AppIcons.caffeine,
            s.mg(item.caffeineMg!),
            AppColors.green,
            AppColors.sage,
          ),
        if (item.calories != null)
          pill(
            AppIcons.calories,
            s.kcal(item.calories!),
            AppColors.forest,
            AppColors.card,
          ),
      ],
    );
  }
}

/// "Size / M · 350 ml" with a segmented toggle whose green thumb slides.
/// The small count on a size in the picker.
class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.n, required this.onGreen});

  final int n;
  final bool onGreen;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.fast,
    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
    child: Container(
      key: ValueKey(n),
      constraints: const BoxConstraints(minWidth: 16),
      height: 16,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onGreen ? Colors.white : AppColors.green,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$n',
        style: sans(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: onGreen ? AppColors.green : Colors.white,
        ),
      ),
    ),
  );
}

/// "In your order": this drink's lines already in the cart — one per size,
/// e.g. S · 2 pcs and L · 3 pcs — each with its own quantity stepper.
class _InCart extends StatelessWidget {
  const _InCart({
    required this.lines,
    required this.showSizes,
    required this.onQty,
  });

  final List<CartLine> lines;
  final bool showSizes;
  final Future<void> Function(String key, int qty) onQty;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.curve,
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
        ),
        decoration: BoxDecoration(
          color: AppColors.sage,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.inYourOrder,
              style: sans(
                fontSize: AppFont.bodyLg,
                fontWeight: FontWeight.w800,
                color: AppColors.forest,
              ),
            ),
            for (final l in lines)
              Padding(
                key: ValueKey(l.key),
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Row(
                  children: [
                    if (showSizes && l.sizeLabel != null) ...[
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.green,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          l.sizeLabel!,
                          style: sans(
                            fontSize: AppFont.bodyMd,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                    ],
                    Expanded(
                      child: Text(
                        '${s.pcs(l.qty)} · ${money(l.lineTotal, context.lang)}',
                        style: sans(
                          fontSize: AppFont.bodyMd,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    QtyStepper(
                      compact: true,
                      qty: l.qty,
                      onMinus: () => onQty(l.key, l.qty - 1),
                      onPlus: l.qty < 99 ? () => onQty(l.key, l.qty + 1) : null,
                    ),
                  ],
                ),
              ),
            if (showSizes)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Text(
                  s.pickAnotherSize,
                  style: sans(fontSize: AppFont.body, color: AppColors.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SizePicker extends StatelessWidget {
  const _SizePicker({
    required this.item,
    required this.chosen,
    required this.onPick,
    this.inCart = const {},
  });

  final MenuItem item;

  /// How many of each size (by id) are already in the cart.
  final Map<String, int> inCart;
  final SizeOption? chosen;
  final ValueChanged<String> onPick;

  static const _cell = 52.0;
  static const _height = 44.0;

  @override
  Widget build(BuildContext context) {
    final index = math.max(0, item.sizes.indexWhere((s) => s.id == chosen?.id));
    final c = chosen;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.s.size,
                style: sans(
                  fontSize: AppFont.h3,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: AppSpace.hair),
              AnimatedSwitcher(
                duration: Motion.fast,
                child: Text(
                  [
                    if (c != null) c.label,
                    if (c?.volumeMl != null) context.s.ml(c!.volumeMl!),
                  ].join(' · '),
                  key: ValueKey(c?.id),
                  style: sans(
                    fontSize: AppFont.bodyMd,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(AppSpace.xxs),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(999),
          ),
          child: SizedBox(
            width: _cell * item.sizes.length,
            height: _height,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: Motion.medium,
                  curve: Curves.easeOutBack,
                  left: _cell * index,
                  top: 0,
                  bottom: 0,
                  width: _cell,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.green,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.green.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final s in item.sizes)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onPick(s.id),
                        // A fixed cell, so the letter stays centred in the
                        // pill whether or not a count badge is showing.
                        child: SizedBox(
                          width: _cell,
                          height: _height,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              AnimatedDefaultTextStyle(
                                duration: Motion.fast,
                                style: sans(
                                  fontSize: AppFont.title,
                                  fontWeight: FontWeight.w800,
                                  color: s.id == c?.id
                                      ? Colors.white
                                      : AppColors.ink,
                                ),
                                child: Text(s.label),
                              ),
                              // Already in the cart in this size: how many.
                              if ((inCart[s.id] ?? 0) > 0)
                                Positioned(
                                  top: 1,
                                  right: 3,
                                  child: _CountBadge(
                                    n: inCart[s.id]!,
                                    onGreen: s.id == c?.id,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A grey card with the group's name and its options as chips; the chosen
/// ones turn green. Extras that cost more show their price.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.group,
    required this.choice,
    required this.onPick,
  });

  final OptionGroup group;
  final LineChoice choice;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpace.x2l),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          group.name,
          style: sans(
            fontSize: AppFont.title,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: [
            for (final o in group.options)
              _OptionChip(
                option: o,
                selected: choice.isChosen(group.id, o.id),
                onTap: () => onPick(o.id),
              ),
          ],
        ),
      ],
    ),
  );
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ItemOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.93,
    onTap: onTap,
    child: AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.curve,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x2l,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: selected ? AppColors.green : AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppColors.green.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.curve,
            child: selected
                ? const Padding(
                    padding: EdgeInsets.only(right: AppSpace.xxs),
                    child: Icon(
                      AppIcons.check,
                      size: AppIcon.xs,
                      color: Colors.white,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          AnimatedDefaultTextStyle(
            duration: Motion.medium,
            style: sans(
              fontSize: AppFont.bodyMd,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.ink,
            ),
            child: Text(
              option.priceDelta > 0
                  ? '${option.name} +${money(option.priceDelta, context.lang)}'
                  : option.name,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A grey rounded row: icon in a white circle, a title (and subtitle), and
/// whatever sits on the right.
class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Row(
          children: [
            Container(
              width: AppSize.rowIcon + 4,
              height: AppSize.rowIcon + 4,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
              ),
              child: AnimatedSwitcher(
                duration: Motion.fast,
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  icon,
                  key: ValueKey(icon),
                  size: AppIcon.md,
                  color: iconColor ?? AppColors.ink,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sans(
                      fontSize: AppFont.title,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.body,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );
}

/// What goes into the drink: a bold title with a count, then a grey card
/// with one row per ingredient: a tinted initial, the name and the amount in
/// a white pill. The rows slide in one after another.
class _Ingredients extends StatelessWidget {
  const _Ingredients({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final list = item.ingredients;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              context.s.ingredientsTitle,
              style: sans(
                fontSize: AppFont.h3,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.sm,
                vertical: AppSpace.hair,
              ),
              decoration: BoxDecoration(
                color: AppColors.sage,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${list.length}',
                style: sans(
                  fontSize: AppFont.body,
                  fontWeight: FontWeight.w800,
                  color: AppColors.green,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 64,
                    endIndent: AppSpace.x2l,
                    color: AppColors.line,
                  ),
                FadeSlideIn(
                  delay: Motion.stagger(i, stepMs: 70) + Motion.medium,
                  offset: const Offset(24, 0),
                  child: _IngredientRow(ingredient: list[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.ingredient});

  final Ingredient ingredient;

  /// A colour that says what the ingredient is, read from its name in any
  /// of the app's languages; neutral when nothing matches.
  static (Color, Color) _tint(String name) {
    final n = name.toLowerCase();
    bool has(List<String> words) => words.any(n.contains);
    if (has(['espresso', 'coffee', 'qahva', 'кофе', 'эспрессо', 'shot'])) {
      return (const Color(0xFF6E4A2C), const Color(0xFFF1E6DA));
    }
    if (has(['milk', 'cream', 'sut', 'qaymoq', 'молок', 'слив', 'foam'])) {
      return (const Color(0xFFB08A5B), const Color(0xFFFAF3E6));
    }
    if (has([
      'honey',
      'syrup',
      'caramel',
      'asal',
      'sirop',
      'мёд',
      'мед',
      'сироп',
      'карамел',
      'sugar',
      'shakar',
      'сахар',
    ])) {
      return (const Color(0xFFB7791F), const Color(0xFFFBF0DF));
    }
    if (has([
      'tea',
      'choy',
      'чай',
      'matcha',
      'матча',
      'mint',
      'yalpiz',
      'мят',
    ])) {
      return (AppColors.green, AppColors.sage);
    }
    if (has(['chocolate', 'cocoa', 'shokolad', 'kakao', 'шоколад', 'какао'])) {
      return (const Color(0xFF4A2F1A), const Color(0xFFEDE3DA));
    }
    if (has([
      'water',
      'ice',
      'suv',
      'muz',
      'вод',
      'лёд',
      'лед',
      'tonic',
      'тоник',
    ])) {
      return (const Color(0xFF3B7EA1), const Color(0xFFE3F0F6));
    }
    if (has([
      'berry',
      'raspberry',
      'malina',
      'lemon',
      'limon',
      'orange',
      'apelsin',
      'fruit',
      'мали',
      'лимон',
      'апельсин',
      'ягод',
    ])) {
      return (AppColors.terracotta, const Color(0xFFFBE5DE));
    }
    return (AppColors.forest, AppColors.surface);
  }

  @override
  Widget build(BuildContext context) {
    final name = ingredient.name.trim();
    final (fg, bg) = softPair(_tint(name));
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x2l,
        vertical: AppSpace.lg,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: fg.withValues(alpha: 0.15)),
            ),
            child: Text(
              name.isEmpty ? '•' : name.characters.first.toUpperCase(),
              style: sans(
                fontSize: AppFont.title,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sans(
                fontSize: AppFont.bodyLg,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
          if (ingredient.amount.isNotEmpty) ...[
            const SizedBox(width: AppSpace.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: AppSpace.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                ingredient.amount,
                style: sans(
                  fontSize: AppFont.body,
                  fontWeight: FontWeight.w700,
                  color: AppColors.muted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The foot: what was chosen, the quantity stepper and the green "Add"
/// button with the total, which rolls when it changes.
class _AddBar extends StatelessWidget {
  const _AddBar({
    required this.summary,
    required this.qty,
    required this.total,
    required this.busy,
    required this.onMinus,
    required this.onPlus,
    required this.onAdd,
  });

  final String summary;
  final int qty;
  final double total;
  final bool busy;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => FadeSlideIn(
    delay: Motion.fast,
    offset: const Offset(0, 60),
    child: Container(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.xl,
        AppSpace.page,
        AppSpace.xl + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.curve,
            alignment: Alignment.topLeft,
            child: summary.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.md),
                    child: AnimatedSwitcher(
                      duration: Motion.fast,
                      child: Text(
                        summary,
                        key: ValueKey(summary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sans(
                          fontSize: AppFont.body,
                          fontWeight: FontWeight.w600,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
          ),
          Row(
            children: [
              QtyStepper(qty: qty, onMinus: onMinus, onPlus: onPlus),
              const SizedBox(width: AppSpace.xl),
              Expanded(
                child: PillButton(
                  label: context.s.addToOrder(money(total, context.lang)),
                  onPressed: onAdd,
                  loading: busy,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
