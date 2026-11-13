import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show OverScrollHeaderStretchConfiguration;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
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

  MenuItem get _item => widget.item;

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

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final s = context.s;
    // Read now: this page is gone by the time "View cart" is tapped.
    final tabs = ref.read(tabIndexProvider.notifier);
    setState(() => _busy = true);
    try {
      await ref
          .read(cartProvider.notifier)
          .add(_item, qty: _qty, choice: _choice);
      nav.pop();
      showSnack(
        messenger,
        s.addedQty(_qty, _item.name),
        kind: SnackKind.success,
        actionLabel: s.viewCart,
        onAction: () => tabs.go(1),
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
      backgroundColor: Colors.white,
      body: Column(
        children: [
          Expanded(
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
                              chosen: _choice.sizeOf(_item),
                              onPick: (id) =>
                                  _update(_choice.copyWith(sizeId: id)),
                            ),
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
                                onPick: (id) => _update(_choice.toggle(g, id)),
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
                            iconColor: _usual ? AppColors.green : AppColors.ink,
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
/// slower than the page (parallax), its corners straighten, and a white bar
/// with the drink's name fades in over it. Back and heart stay on top.
class _PhotoHeader extends SliverPersistentHeaderDelegate {
  _PhotoHeader({
    required this.item,
    required this.heroTag,
    required this.tint,
    required this.topPad,
    required this.saved,
    required this.onBack,
    required this.onSave,
  });

  final MenuItem item;
  final String? heroTag;
  final Color tint;
  final double topPad;
  final bool saved;
  final VoidCallback onBack;
  final VoidCallback onSave;

  static const _photo = 360.0;
  static const _bar = 58.0;

  @override
  double get maxExtent => topPad + _photo;

  @override
  double get minExtent => topPad + _bar;

  @override
  OverScrollHeaderStretchConfiguration get stretchConfiguration =>
      OverScrollHeaderStretchConfiguration();

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0); // 0 open, 1 collapsed
    // The white bar takes over in the second half of the collapse, while
    // the photo fades out under it, so a half-collapsed header is never muddy.
    final bar = Curves.easeOut.transform(((t - 0.4) / 0.35).clamp(0.0, 1.0));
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
        // pushed up it slides at half the page's speed (parallax).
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
                      child: Opacity(opacity: 1 - bar, child: cup),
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
        // The collapsed bar: white, with the name.
        if (bar > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: minExtent,
            child: Opacity(
              opacity: bar,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.forest.withValues(alpha: 0.06 * bar),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.only(top: topPad),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 72),
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
        Positioned(
          top: topPad + (_bar - 42) / 2,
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
      old.saved != saved || old.topPad != topPad || old.item != item;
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
        const Icon(AppIcons.forward, color: AppColors.muted),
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
    Widget pill(IconData icon, String text, Color fg, Color bg) => Container(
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
class _SizePicker extends StatelessWidget {
  const _SizePicker({
    required this.item,
    required this.chosen,
    required this.onPick,
  });

  final MenuItem item;
  final SizeOption? chosen;
  final ValueChanged<String> onPick;

  static const _cell = 52.0;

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
            height: 44,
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
                        child: SizedBox(
                          width: _cell,
                          child: Center(
                            child: AnimatedDefaultTextStyle(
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
        color: selected ? AppColors.green : Colors.white,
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
    this.iconColor = AppColors.ink,
  });

  final IconData icon;
  final Color iconColor;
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
              decoration: const BoxDecoration(
                color: Colors.white,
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
                  color: iconColor,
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
                  const Divider(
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
    return (AppColors.forest, Colors.white);
  }

  @override
  Widget build(BuildContext context) {
    final name = ingredient.name.trim();
    final (fg, bg) = _tint(name);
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
                color: Colors.white,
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
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: AppColors.forest.withValues(alpha: 0.05),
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
