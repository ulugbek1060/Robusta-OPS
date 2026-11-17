import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_config.dart';
import '../../core/app_icons.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/menu.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/logo_refresh.dart';
import '../../widgets/motion.dart';
import '../home/home_screen.dart';
import 'branch_sheet.dart';

/// Opens [branch]'s page: its background photo, logo, bio and hours, then
/// what it sells at its own prices.
void openBranch(BuildContext context, Branch branch) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => BranchScreen(branch: branch)));

class BranchScreen extends ConsumerWidget {
  const BranchScreen({super.key, required this.branch});

  /// Shown at once; replaced by the fresh copy from `GET /branches/:id`.
  final Branch branch;

  static const _coverHeight = 220.0;
  static const _logo = 84.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(branchProvider(branch.id)).value ?? branch;
    final menu = ref.watch(branchMenuProvider(b.id));
    final cover = ApiConfig.resolveImage(b.coverUrl);
    final topPad = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: LogoRefresh(
        onRefresh: () async {
          ref.invalidate(branchProvider(b.id));
          ref.invalidate(branchMenuProvider(b.id));
          await ref.read(branchMenuProvider(b.id).future);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The background photo, or the brand's green when there is none.
                  SizedBox(
                    height: _coverHeight + topPad,
                    width: double.infinity,
                    child: cover == null
                        ? BranchCoverPattern(seed: b.id.hashCode)
                        : Image.network(
                            cover,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                BranchCoverPattern(seed: b.id.hashCode),
                          ),
                  ),
                  Positioned(
                    top: topPad + AppSpace.sm,
                    left: AppSpace.page,
                    child: RoundIconButton(
                      icon: AppIcons.back,
                      onTap: () => Navigator.of(context).pop(),
                      size: 42,
                    ),
                  ),
                  // Open or closed, on a solid pill over the photo.
                  Positioned(
                    top: topPad + AppSpace.md,
                    right: AppSpace.page,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg,
                        vertical: AppSpace.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.shadow.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: b.isOpen
                                  ? AppColors.green
                                  : AppColors.terracotta,
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Text(
                            b.isOpen
                                ? context.s.openUntilShort(b.closesAt)
                                : context.s.closedNow,
                            style: sans(
                              fontSize: AppFont.small,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: AppSpace.page,
                    bottom: -_logo / 2,
                    child: BranchLogo(branch: b, size: _logo, ring: true),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                _logo / 2 + AppSpace.lg,
                AppSpace.page,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _About(branch: b)),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.page,
                AppSpace.x3l,
                AppSpace.page,
                AppSpace.lg,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  context.s.branchMenuTitle,
                  style: display(AppFont.h2),
                ),
              ),
            ),
            menu.when(
              loading: () => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(AppSpace.x7l),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (e, _) => SliverToBoxAdapter(
                child: ErrorRetry(
                  error: e,
                  onRetry: () => ref.invalidate(branchMenuProvider(b.id)),
                ),
              ),
              data: (items) => items.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.x3l),
                        child: Text(
                          context.s.branchMenuEmpty,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.page,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: DrinkGrid(
                          items: items,
                          heroPrefix: 'branch-${b.id}',
                        ),
                      ),
                    ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
      bottomNavigationBar: _OrderHere(branch: b),
    );
  }
}

/// The brand's green with soft light circles, for a branch without a photo.
/// Each branch's circles sit a little differently, so cards don't look alike.
class BranchCoverPattern extends StatelessWidget {
  const BranchCoverPattern({super.key, required this.seed});

  final int seed;

  @override
  Widget build(BuildContext context) {
    final r = math.Random(seed);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7A9A4E), AppColors.green, AppPalette.light.forest],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            for (var i = 0; i < 3; i++)
              Positioned(
                left: box.maxWidth * (r.nextDouble() * 1.1 - 0.3),
                top: box.maxHeight * (r.nextDouble() * 0.6 - 0.2),
                child: Container(
                  width: 140.0 + r.nextInt(120),
                  height: 140.0 + r.nextInt(120),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(
                      alpha: 0.06 + r.nextDouble() * 0.06,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Name, open now or not, hours, address with a map link, and the bio.
class _About extends StatelessWidget {
  const _About({required this.branch});

  final Branch branch;

  @override
  Widget build(BuildContext context) {
    final b = branch;
    final s = context.s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(b.name, style: display(AppFont.h1)),
        const SizedBox(height: AppSpace.sm),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: b.isOpen ? AppColors.green : AppColors.terracotta,
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                b.isOpen ? s.openUntil(b.closesAt) : s.closedOpensAt(b.opensAt),
                style: TextStyle(
                  color: AppColors.muted,
                  fontSize: AppFont.bodyMd,
                ),
              ),
            ),
          ],
        ),
        if (b.address.isNotEmpty) ...[
          const SizedBox(height: AppSpace.md),
          Pressable(
            scale: 0.98,
            onTap: b.lat != null && b.lng != null
                ? () => launchUrl(
                    Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${b.lat},${b.lng}',
                    ),
                    mode: LaunchMode.externalApplication,
                  ).catchError((_) => false)
                : null,
            child: Row(
              children: [
                Icon(
                  AppIcons.location,
                  size: AppIcon.sm,
                  color: AppColors.green,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    b.address,
                    style: const TextStyle(fontSize: AppFont.bodyMd),
                  ),
                ),
                if (b.lat != null && b.lng != null)
                  Icon(AppIcons.forward, color: AppColors.muted),
              ],
            ),
          ),
        ],
        if (b.bio.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xl),
          Text(
            b.bio,
            style: const TextStyle(fontSize: AppFont.bodyMd, height: 1.45),
          ),
        ],
      ],
    );
  }
}

/// Makes this branch the one preparing the cart's order. Shown while the cart
/// has items and goes to another branch (or none yet).
class _OrderHere extends ConsumerWidget {
  const _OrderHere({required this.branch});

  final Branch branch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider).value;
    final current = ref.watch(currentBranchProvider);
    final s = context.s;
    if (cart == null) return const SizedBox.shrink();

    final Widget child;
    if (current?.id == branch.id) {
      child = Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(AppIcons.checkCircle, color: AppColors.green),
          const SizedBox(width: AppSpace.sm),
          Flexible(
            child: Text(
              s.orderingFromHere,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    } else if (cart.lines.isEmpty && cart.removed.isEmpty) {
      child = Text(
        s.addToPickBranch,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted),
      );
    } else {
      child = PillButton(
        label: s.orderFromHere,
        onPressed: () async {
          if (await confirmOrderHere(context, branch) && context.mounted) {
            await pickBranch(context, ref, branch);
          }
        },
      );
    }

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.md,
        AppSpace.page,
        AppSpace.lg,
      ),
      child: child,
    );
  }
}

/// Asks before moving the cart to [branch]: the switch can reprice lines
/// or set some aside, so it is spelled out first. True when confirmed.
Future<bool> confirmOrderHere(BuildContext context, Branch branch) async {
  final s = context.s;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.page,
        ),
        child: FadeSlideIn(
          offset: const Offset(0, 16),
          duration: Motion.medium,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BranchLogo(branch: branch, size: 52),
                  const SizedBox(width: AppSpace.x2l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          branch.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: display(AppFont.titleLg),
                        ),
                        if (branch.address.trim().isNotEmpty) ...[
                          const SizedBox(height: AppSpace.hair),
                          Text(
                            branch.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: sans(
                              fontSize: AppFont.body,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x5l),
              Text(s.orderHereTitle(branch.name), style: display(AppFont.h2)),
              const SizedBox(height: AppSpace.sm),
              Text(
                s.orderHereBody,
                style: sans(
                  fontSize: AppFont.bodyMd,
                  color: AppColors.muted,
                ).copyWith(height: 1.45),
              ),
              const SizedBox(height: AppSpace.x6l),
              PillButton(
                label: s.confirmOrderHere,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: AppSpace.md),
              PillButton(
                label: s.cancel,
                style: PillStyle.outline,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}

/// The branch's round logo, or its first letter on the brand green.
class BranchLogo extends StatelessWidget {
  const BranchLogo({
    super.key,
    required this.branch,
    this.size = 44,
    this.ring = false,
  });

  final Branch branch;
  final double size;

  /// A white ring, for a logo laid over a photo.
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final url = ApiConfig.resolveImage(branch.logoUrl);
    final letter = Center(
      child: Text(
        branch.name.trim().isEmpty
            ? '·'
            : branch.name.trim().characters.first.toUpperCase(),
        style: display(size * 0.42, color: Colors.white),
      ),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.green,
        border: ring ? Border.all(color: Colors.white, width: 3) : null,
        boxShadow: ring
            ? [
                BoxShadow(
                  color: AppColors.shadow.withValues(alpha: 0.15),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? letter
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => letter,
            ),
    );
  }
}
