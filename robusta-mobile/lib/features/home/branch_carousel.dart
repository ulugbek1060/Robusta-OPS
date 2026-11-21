import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_config.dart';
import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/motion.dart';
import '../branches/branch_screen.dart';
import 'home_screen.dart';

/// Every branch as a photo card in a sideways row: the photo fills the card,
/// with the branch's logo, name, address and whether it's open laid over it.
/// Tapping one opens its page. Hidden while the chain has a single branch — a
/// row of one says nothing.
class BranchCarousel extends ConsumerWidget {
  const BranchCarousel({super.key});

  static const cardWidth = 264.0;
  static const cardHeight = 188.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branches = ref.watch(branchesProvider).value ?? const <Branch>[];
    if (branches.length < 2) return const SizedBox.shrink();

    return Column(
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
            itemCount: branches.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpace.xl),
            itemBuilder: (_, i) => _BranchCard(branch: branches[i]),
          ),
        ),
      ],
    );
  }
}

/// One branch: its photo (or the brand pattern) filling the card, a dark
/// fade at the bottom carrying its logo, name and address, and an open/closed
/// pill in the corner.
class _BranchCard extends StatelessWidget {
  const _BranchCard({required this.branch});

  final Branch branch;

  @override
  Widget build(BuildContext context) {
    final cover = ApiConfig.resolveImage(branch.coverUrl);
    final pattern = BranchCoverPattern(seed: branch.id.hashCode);
    final address = branch.address.trim();
    return Pressable(
      scale: 0.97,
      onTap: () => openBranch(context, branch),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: BranchCarousel.cardWidth,
          height: BranchCarousel.cardHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              cover == null
                  ? pattern
                  : Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => pattern,
                    ),
              // Keeps the white text readable on any photo.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0.25, 1],
                    colors: [Color(0x00000000), Color(0xCC000000)],
                  ),
                ),
              ),
              Positioned(
                top: AppSpace.lg,
                left: AppSpace.lg,
                child: _OpenPill(open: branch.isOpen),
              ),
              Positioned(
                left: AppSpace.x3l,
                right: AppSpace.x3l,
                bottom: AppSpace.x2l,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    BranchLogo(branch: branch, size: 40, ring: true),
                    const SizedBox(width: AppSpace.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            branch.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: display(
                              AppFont.titleLg,
                              color: AppColors.onGreen,
                            ),
                          ),
                          if (address.isNotEmpty) ...[
                            const SizedBox(height: AppSpace.xxs),
                            Row(
                              children: [
                                Icon(
                                  AppIcons.location,
                                  size: AppIcon.xs,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                                const SizedBox(width: AppSpace.xxs),
                                Expanded(
                                  child: Text(
                                    address,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: sans(
                                      fontSize: AppFont.body,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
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

/// "● Open" / "● Closed" on a frosted chip over the photo.
class _OpenPill extends StatelessWidget {
  const _OpenPill({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.md,
      vertical: AppSpace.xxs,
    ),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: open ? AppColors.greenSoft : AppColors.terracotta,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Text(
          open ? context.s.open : context.s.closed,
          style: sans(
            fontSize: AppFont.small,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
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
