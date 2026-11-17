import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../data/models/cart.dart';
import '../../data/models/product.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/shop_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import 'shop_widgets.dart';

/// One shelf product (docs/products.md): photos, the coffee's story, the pack
/// and grind to choose, and how many. Opens with the card's copy and refreshes
/// it from the server.
class ProductScreen extends ConsumerStatefulWidget {
  const ProductScreen({super.key, required this.productId, this.initial});

  final String productId;
  final ShopProduct? initial;

  @override
  ConsumerState<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends ConsumerState<ProductScreen> {
  String? _variantId;
  String? _grindId;
  int _qty = 1;
  int _photo = 0;
  bool _busy = false;

  ShopVariant? _variant(ShopProduct p) =>
      p.variants.where((v) => v.id == _variantId).firstOrNull ??
      p.defaultVariant;

  GrindOption? _grind(ShopProduct p) =>
      p.grindOptions.where((g) => g.id == _grindId).firstOrNull ??
      p.defaultGrind;

  Future<void> _add(ShopProduct p) async {
    final variant = _variant(p);
    if (variant == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final s = context.s;
    final tabs = ref.read(tabIndexProvider.notifier);
    final grind = _grind(p);
    final qty = _qty;
    setState(() => _busy = true);
    try {
      await ref
          .read(cartProvider.notifier)
          .addProduct(p, variant, grind: grind, qty: qty);
      // The branch's shelf may have had fewer: the cart says how many went in.
      final cart = ref.read(cartProvider).value;
      final limited = cart != null && cart.qtyOfVariant(p.id, variant.id) < qty;
      if (mounted) setState(() => _qty = 1);
      showSnack(
        messenger,
        limited
            ? s.qtyLimited
            : s.addedQty(qty, '${p.name} · ${variant.label}'),
        kind: limited ? SnackKind.info : SnackKind.success,
        actionLabel: s.viewCart,
        onAction: () {
          if (mounted) nav.popUntil((r) => r.isFirst);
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
    final fresh = ref.watch(shopProductProvider(widget.productId));
    final product = fresh.value ?? widget.initial;
    if (product == null) {
      return Scaffold(
        backgroundColor: AppColors.cream,
        body: Center(
          child: fresh.hasError
              ? ErrorRetry(
                  error: fresh.error!,
                  onRetry: () =>
                      ref.invalidate(shopProductProvider(widget.productId)),
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final s = context.s;
    final lang = context.lang;
    final variant = _variant(product);
    final grind = _grind(product);
    final inCart = variant == null
        ? 0
        : ref.watch(
            cartProvider.select(
              (c) => c.value?.qtyOfVariant(product.id, variant.id) ?? 0,
            ),
          );
    final room = maxProductQty - inCart;
    final canAdd = variant != null && !variant.soldOut && room > 0;
    final photos = product.imageUrls.isEmpty
        ? [product.imageUrl]
        : product.imageUrls;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: PageView.builder(
                    itemCount: photos.length,
                    onPageChanged: (i) => setState(() => _photo = i),
                    itemBuilder: (_, i) => CoffeeThumb(
                      imageUrl: photos[i],
                      radius: 0,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + AppSpace.lg,
                  left: AppSpace.page,
                  child: RoundIconButton(
                    icon: AppIcons.back,
                    onTap: () => Navigator.of(context).pop(),
                    size: 42,
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    bottom: AppSpace.xl,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < photos.length; i++)
                          AnimatedContainer(
                            duration: Motion.fast,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == _photo ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == _photo
                                  ? AppColors.green
                                  : Colors.white.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.x6l,
              AppSpace.page,
              AppSpace.x8l,
            ),
            sliver: SliverList.list(
              children: [
                if (product.category != null)
                  Text(
                    product.category!.labelIn(lang).toUpperCase(),
                    style: overline(color: AppColors.green),
                  ),
                const SizedBox(height: AppSpace.xxs),
                Text(product.name, style: display(AppFont.display)),
                if (product.origin.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    product.origin,
                    style: sans(
                      fontSize: AppFont.bodyLg,
                      color: AppColors.muted,
                    ),
                  ),
                ],
                if (product.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xl),
                  Text(
                    product.description,
                    style: sans(
                      fontSize: AppFont.bodyLg,
                      color: AppColors.ink,
                    ).copyWith(height: 1.4),
                  ),
                ],
                _Facts(product: product),
                if (product.tasteNotes.isNotEmpty) ...[
                  _Heading(s.tasteNotes),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (final n in product.tasteNotes)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.x2l,
                            vertical: AppSpace.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.sage,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            n,
                            style: sans(
                              fontSize: AppFont.bodyMd,
                              fontWeight: FontWeight.w600,
                              color: AppColors.forest,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                _Heading(s.pack),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    for (final v in product.variants)
                      ChoicePill(
                        label: v.label,
                        trailing: money(v.price, lang),
                        selected: v.id == variant?.id,
                        disabled: v.soldOut,
                        onTap: () => setState(() {
                          _variantId = v.id;
                          _qty = 1;
                        }),
                      ),
                  ],
                ),
                if (variant != null &&
                    (variant.soldOut || variant.lowStock)) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    variant.soldOut ? s.soldOutHere : s.lowStock,
                    style: sans(
                      fontSize: AppFont.body,
                      fontWeight: FontWeight.w600,
                      color: variant.soldOut
                          ? AppColors.terracotta
                          : AppColors.bean,
                    ),
                  ),
                ],
                if (ref.watch(currentBranchProvider) == null) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    s.pickBranchForStock,
                    style: sans(fontSize: AppFont.body, color: AppColors.muted),
                  ),
                ],
                if (product.grindOptions.isNotEmpty) ...[
                  _Heading(s.grind),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (final g in product.grindOptions)
                        ChoicePill(
                          label: s.grindName(g.id),
                          selected: g.id == grind?.id,
                          onTap: () => setState(() => _grindId = g.id),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpace.x6l),
                TextButton.icon(
                  onPressed: () => _showBranches(context, product),
                  style: TextButton.styleFrom(foregroundColor: AppColors.green),
                  icon: const Icon(AppIcons.branch, size: AppIcon.md),
                  label: Text(
                    s.whereInStock,
                    style: sans(
                      fontSize: AppFont.title,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xl,
          AppSpace.page,
          AppSpace.xl + MediaQuery.paddingOf(context).bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: [
            QtyStepper(
              qty: _qty,
              onMinus: _qty > 1 ? () => setState(() => _qty--) : null,
              onPlus: canAdd && _qty < room
                  ? () => setState(() => _qty++)
                  : null,
            ),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: PillButton(
                label: variant == null || variant.soldOut
                    ? s.soldOutHere
                    : room <= 0
                    ? s.maxPerProduct(maxProductQty)
                    : s.addToOrder(money(variant.price * _qty, lang)),
                onPressed: canAdd ? () => _add(product) : null,
                loading: _busy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBranches(BuildContext context, ShopProduct product) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.surface,
        showDragHandle: true,
        builder: (sheet) => _BranchesSheet(product: product),
      );
}

/// The roast, process, arabica share and SCA score, when the owner filled them in.
class _Facts extends StatelessWidget {
  const _Facts({required this.product});

  final ShopProduct product;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final facts = <(String, String)>[
      if (product.roast.isNotEmpty) (s.roast, s.roastLevel(product.roast)),
      if (product.process.isNotEmpty)
        (s.process, s.processName(product.process)),
      if (product.arabicaPercent != null)
        (s.arabica, '${product.arabicaPercent}%'),
      if (product.scaScore != null) (s.scaScore, '${product.scaScore}'),
    ];
    if (facts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.x4l),
      child: Row(
        children: [
          for (final (i, f) in facts.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md,
                  vertical: AppSpace.lg,
                ),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text(
                      f.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.title,
                        fontWeight: FontWeight.w800,
                        color: AppColors.forest,
                      ),
                    ),
                    const SizedBox(height: AppSpace.hair),
                    Text(
                      f.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sans(
                        fontSize: AppFont.small,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.x6l, bottom: AppSpace.lg),
    child: Text(text, style: display(AppFont.h3)),
  );
}

/// "Which branch has it?": the branches with it on the shelf now. Choosing
/// one makes it the cart's branch (the cart must have items for that).
class _BranchesSheet extends ConsumerWidget {
  const _BranchesSheet({required this.product});

  final ShopProduct product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final rows = ref.watch(productBranchesProvider(product.id));
    final cartHasItems = !(ref.watch(cartProvider).value?.isEmpty ?? true);
    final current = ref.watch(currentBranchProvider)?.id;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.page,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.whereInStock, style: display(AppFont.h3)),
            const SizedBox(height: AppSpace.lg),
            rows.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpace.x6l),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ErrorRetry(
                error: e,
                onRetry: () =>
                    ref.invalidate(productBranchesProvider(product.id)),
              ),
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpace.x6l,
                      ),
                      child: Text(
                        s.noBranchHasIt,
                        style: sans(color: AppColors.muted),
                      ),
                    )
                  : Column(
                      children: [
                        for (final b in list)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              AppIcons.branch,
                              color: AppColors.green,
                            ),
                            title: Text(
                              b.name,
                              style: sans(
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            subtitle: Text(
                              [
                                b.variants.map((v) => v.label).join(' · '),
                                if (b.address.isNotEmpty) b.address,
                              ].join('\n'),
                              style: sans(
                                fontSize: AppFont.body,
                                color: AppColors.muted,
                              ),
                            ),
                            trailing: b.branchId == current
                                ? Icon(
                                    AppIcons.checkCircle,
                                    color: AppColors.green,
                                  )
                                : cartHasItems
                                ? TextButton(
                                    onPressed: () async {
                                      final nav = Navigator.of(context);
                                      try {
                                        await ref
                                            .read(cartProvider.notifier)
                                            .setBranch(b.branchId);
                                        nav.pop();
                                      } catch (e) {
                                        if (context.mounted) {
                                          showMessage(
                                            context,
                                            errorText(e, s),
                                            kind: SnackKind.error,
                                          );
                                        }
                                      }
                                    },
                                    child: Text(s.pickThisBranch),
                                  )
                                : null,
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
