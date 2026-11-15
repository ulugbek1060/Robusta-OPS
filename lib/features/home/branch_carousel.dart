import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_config.dart';
import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/motion.dart';
import '../branches/branch_screen.dart';
import 'home_screen.dart';

/// Every branch as a card in a sideways row, the same size and feel as the
/// drink cards: its background photo, and its name over it. Tapping one opens
/// the branch's page.
class BranchCarousel extends ConsumerWidget {
  const BranchCarousel({super.key});

  static const cardWidth = 164.0;
  static const cardHeight = 200.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branches = ref.watch(branchesProvider).value ?? const <Branch>[];
    if (branches.isEmpty) return const SizedBox.shrink();
    final current = ref.watch(currentBranchProvider)?.id;

    return FadeSlideIn(
      delay: Motion.stagger(2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(
            context.s.ourBranches,
            trailing: context.s.branchCount(branches.length),
          ),
          SizedBox(
            height: cardHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              itemCount: branches.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xl),
              itemBuilder: (_, i) => FadeSlideIn(
                delay: Motion.stagger(i),
                offset: const Offset(30, 0),
                child: _BranchCard(
                  branch: branches[i],
                  chosen: branches[i].id == current,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One branch: photo (or the brand pattern), a soft shade, and its name.
class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch, required this.chosen});

  final Branch branch;

  /// The branch preparing the cart's order.
  final bool chosen;

  @override
  Widget build(BuildContext context) {
    final cover = ApiConfig.resolveImage(branch.coverUrl);
    return Pressable(
      scale: 0.97,
      onTap: () => openBranch(context, branch),
      child: Container(
        width: BranchCarousel.cardWidth,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: chosen
              ? Border.all(color: AppColors.green, width: 2.5)
              : null,
          boxShadow: [
            BoxShadow(
              color: AppColors.forest.withValues(alpha: 0.14),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(chosen ? 23.5 : 26),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Flies into the header of the branch's page.
              Hero(
                tag: 'branch-cover-${branch.id}',
                child: cover == null
                    ? BranchCoverPattern(seed: branch.id.hashCode)
                    : Image.network(
                        cover,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            BranchCoverPattern(seed: branch.id.hashCode),
                      ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.35, 1],
                    colors: [Color(0x00000000), Color(0xB3000000)],
                  ),
                ),
              ),
              Positioned(
                top: AppSpace.md,
                left: AppSpace.md,
                child: Glass(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: AppSpace.xs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: branch.isOpen
                              ? const Color(0xFFB9E08A)
                              : AppColors.terracotta,
                        ),
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Text(
                        branch.isOpen ? context.s.open : context.s.closed,
                        style: sans(
                          fontSize: AppFont.small,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: AppSpace.lg,
                right: AppSpace.lg,
                bottom: AppSpace.lg,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BranchLogo(branch: branch, size: 34, ring: true),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      branch.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: display(AppFont.titleMd, color: Colors.white),
                    ),
                    if (chosen)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          context.s.yourPickup,
                          style: sans(
                            fontSize: AppFont.small,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Under the branches: what sells best (at the cart's branch, or across the
/// chain), as drink cards. While too little has sold, the server fills the row
/// with its own picks of the day; those carry no "Top" badge.
class TopSellersRow extends ConsumerWidget {
  const TopSellersRow({super.key});

  static const _cardWidth = 164.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(topSellersProvider).value;
    if (rows == null || rows.isEmpty) return const SizedBox.shrink();
    final anyTop = rows.any((r) => r.top);

    return FadeSlideIn(
      delay: Motion.stagger(3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(
            anyTop ? context.s.topSellers : context.s.pickedForYou,
            icon: anyTop ? AppIcons.chartLine : AppIcons.gift,
          ),
          SizedBox(
            height: _cardWidth + DrinkCard.infoHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xl),
              itemBuilder: (_, i) => FadeSlideIn(
                delay: Motion.stagger(i),
                offset: const Offset(30, 0),
                child: Stack(
                  children: [
                    DrinkCard(
                      item: rows[i].item,
                      width: _cardWidth,
                      heroPrefix: 'pick',
                    ),
                    if (rows[i].top)
                      Positioned(
                        top: AppSpace.md,
                        left: AppSpace.md,
                        child: _TopBadge(rank: i + 1),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "#1 Top" on a best seller's photo.
class _TopBadge extends StatelessWidget {
  const _TopBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.xs,
    ),
    decoration: BoxDecoration(
      color: AppColors.terracotta,
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(
          color: AppColors.terracotta.withValues(alpha: 0.35),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Text(
      '#$rank ${context.s.topBadge}',
      style: sans(
        fontSize: AppFont.small,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
  );
}

/// A row heading: the title, with an icon before or a note after it.
class _Title extends StatelessWidget {
  const _Title(this.text, {this.trailing, this.icon});

  final String text;
  final String? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.x4l,
      AppSpace.page,
      AppSpace.lg,
    ),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: AppIcon.md, color: AppColors.green),
          const SizedBox(width: AppSpace.sm),
        ],
        Expanded(child: Text(text, style: display(AppFont.h3))),
        if (trailing != null)
          Text(
            trailing!,
            style: sans(
              fontSize: AppFont.body,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
      ],
    ),
  );
}

/// Frosted glass: blurs what is behind it, with a faint white wash and edge.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 999,
    this.padding,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.24),
              Colors.white.withValues(alpha: 0.10),
            ],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
        ),
        child: child,
      ),
    ),
  );
}
