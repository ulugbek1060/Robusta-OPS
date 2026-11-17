import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../core/support_info.dart';
import '../../data/models/cart.dart';
import '../../state/app_state.dart';
import '../../state/branch_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/settings.dart';
import '../../widgets/swipe_button.dart';
import '../branches/branch_sheet.dart';
import 'pickup_picker.dart';
import '../orders/order_detail_screen.dart';
import '../profile/profile_sheets.dart';
import '../shell/main_shell.dart';
import '../../core/app_icons.dart';
import '../../data/models/line_choice.dart';
import '../../data/models/menu.dart';
import '../../state/choices_state.dart';

/// Lets tests find the place-order knob to swipe.
const placeOrderKnobKey = ValueKey('place-order-knob');

/// docs/ui/cart_page.jpg: the branch and the drinks in one card, then (for a
/// guest) who the order is for, and a fixed checkout panel at the foot —
/// payment, a note for the barista, the total and a swipe to place it.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  static const _nameKey = 'guest_name';
  static const _phoneKey = 'guest_phone';

  final _note = TextEditingController();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  final _nameField = GlobalKey();
  bool _placing = false;
  String? _nameError;

  /// "When will you pick it up?" — now, in 15 min, or an exact slot.
  PickupSelection _pickup = PickupSelection.now;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(prefsProvider);
    _name = TextEditingController(text: prefs.getString(_nameKey));
    _phone = TextEditingController(text: prefs.getString(_phoneKey));
  }

  Future<void> _setQty(String id, int qty) async {
    try {
      await ref.read(cartProvider.notifier).setQty(id, qty);
    } catch (e) {
      if (mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
    }
  }

  Future<void> _clear() async {
    final s = context.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.clearCartTitle),
        content: Text(
          s.clearCartBody,
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(
              s.clear,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(cartProvider.notifier).clear();
    } catch (e) {
      if (mounted) {
        showMessage(context, errorText(e, context.s), kind: SnackKind.error);
      }
    }
  }

  /// The order's note: each drink's choices (until the server keeps them per
  /// line, docs/mobile-item-options.md), then the note typed for the barista.
  String _orderNote() {
    final s = context.s;
    final menu = ref.read(menuProvider).value ?? const <MenuItem>[];
    final choices = ref.read(lineChoicesProvider);
    final parts = <String>[
      for (final l in ref.read(cartProvider).value?.lines ?? const <CartLine>[])
        if (!l.serverHasChoices) ?_choiceLine(l, menu, choices[l.key], s),
      if (_note.text.trim().isNotEmpty) _note.text.trim(),
    ];
    final note = parts.join('\n');
    return note.length > 300 ? note.substring(0, 300) : note;
  }

  static String? _choiceLine(
    CartLine line,
    List<MenuItem> menu,
    LineChoice? choice,
    S s,
  ) {
    final item = menu.where((m) => m.id == line.menuItemId).firstOrNull;
    if (choice == null || item == null) return null;
    // The size goes on the ticket by itself; only the rest needs the note.
    final summary = choiceSummary(
      item,
      choice,
      s,
      withSize: line.sizeId == null,
    );
    if (summary.isEmpty) return null;
    // "Latte (L): Sugar: Less" — the same drink can be on the ticket in two sizes.
    final name = line.sizeLabel == null
        ? line.name
        : '${line.name} (${line.sizeLabel})';
    return '$name: $summary';
  }

  Future<void> _place() async {
    // A guest names the pickup (2 to 80 characters); a signed-in customer's profile does it.
    final guest = ref.read(sessionProvider).isGuest;
    final name = _name.text.trim();
    if (guest && (name.length < 2 || name.length > 80)) {
      setState(() => _nameError = context.s.nameLength);
      // The field may be scrolled away under the checkout panel.
      final field = _nameField.currentContext;
      if (field != null) {
        Scrollable.ensureVisible(
          field,
          duration: Motion.medium,
          curve: Motion.curve,
          alignment: 0.3,
        );
      }
      return;
    }
    setState(() {
      _placing = true;
      _nameError = null;
    });
    try {
      final order = await ref
          .read(cartProvider.notifier)
          .placeOrder(
            note: _orderNote(),
            name: guest ? name : null,
            phone: guest ? _phone.text : null,
            pickup: _pickup.toJson(
              DateTime.now(),
              ref.read(cartProvider).value?.prepMinutes ?? 5,
            ),
          );
      _note.clear();
      _pickup = PickupSelection.now;
      if (guest) {
        // Remembered on this device only, so the next order is one tap.
        final prefs = ref.read(prefsProvider);
        prefs.setString(_nameKey, name);
        prefs.setString(_phoneKey, _phone.text.trim());
      }
      ref.invalidate(ordersProvider);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              OrderDetailScreen(orderId: order.id, justPlaced: true),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showMessage(context, switch (e.code) {
        ApiCode.cartChanged => context.s.cartChanged,
        ApiCode.branchClosed => context.s.branchClosed,
        ApiCode.branchUnavailable => context.s.branchGone,
        ApiCode.branchRequired => context.s.branchRequired,
        ApiCode.cartEmpty => context.s.cartEmpty,
        ApiCode.nameRequired => context.s.nameRequired,
        _ when e.isRateLimited && e.retryAfterSec != null =>
          context.s.orderRateLimited(e.retryAfterSec!),
        _ => errorText(e, context.s),
      }, kind: SnackKind.error);
      if (e.code == ApiCode.branchRequired) showBranchSheet(context);
      // That time is gone (or past closing): back to "Now" to choose again.
      if (e.code == ApiCode.pickupInvalid) {
        setState(() => _pickup = PickupSelection.now);
      }
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  /// The note is written in a sheet, opened from the panel's chip.
  Future<void> _editNote() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        0,
        AppSpace.page,
        AppSpace.page + MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SheetHeader(ctx.s.noteChip, closable: true),
            const SizedBox(height: AppSpace.x2l),
            TextField(
              controller: _note,
              autofocus: true,
              maxLength: 300,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: ctx.s.noteHint,
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: AppColors.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: AppColors.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: AppColors.green, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.x2l),
            PillButton(label: ctx.s.done, onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _note.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);

    return SafeArea(
      bottom: false,
      child: StateSwitcher(
        child: cart.when(
          loading: () => const Center(
            key: ValueKey('loading'),
            child: CircularProgressIndicator(),
          ),
          error: (e, _) => ErrorRetry(
            key: const ValueKey('error'),
            error: e,
            onRetry: () => ref.invalidate(cartProvider),
          ),
          data: (c) => c.isEmpty && c.removed.isEmpty
              ? const _EmptyCart(key: ValueKey('empty'))
              : KeyedSubtree(key: const ValueKey('cart'), child: _content(c)),
        ),
      ),
    );
  }

  Widget _content(Cart cart) {
    final guest = ref.watch(sessionProvider.select((s) => s.isGuest));

    return Column(
      children: [
        _CartHeader(onClear: cart.lines.isEmpty ? null : _clear),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.x5l,
            ),
            children: [
              for (final r in cart.removed) _RemovedNotice(line: r),
              FadeSlideIn(
                child: _OrderCard(cart: cart, onQty: _setQty),
              ),
              if (cart.lines.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x5l),
                FadeSlideIn(
                  delay: Motion.stagger(1),
                  child: PickupPicker(
                    selection: _pickup,
                    prepMinutes: cart.prepMinutes,
                    opensAt: cart.branch?.opensAt,
                    closesAt: cart.branch?.closesAt,
                    onChanged: (p) => setState(() => _pickup = p),
                  ),
                ),
              ],
              if (guest && cart.lines.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x5l),
                FadeSlideIn(
                  delay: Motion.stagger(2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.s.nameForOrder, style: overline()),
                      const SizedBox(height: AppSpace.sm),
                      TextField(
                        key: _nameField,
                        controller: _name,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (_) => setState(() => _nameError = null),
                        decoration: InputDecoration(
                          hintText: context.s.nameHint,
                          counterText: '',
                          errorText: _nameError,
                        ),
                      ),
                      const SizedBox(height: AppSpace.x2l),
                      Text(context.s.phoneOptional, style: overline()),
                      const SizedBox(height: AppSpace.sm),
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9+\s()-]'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          hintText: '+998 90 123 45 67',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (cart.lines.isNotEmpty)
          _CheckoutPanel(
            cart: cart,
            note: _note,
            placing: _placing,
            onNote: _editNote,
            onPlace: _place,
          ),
      ],
    );
  }
}

/// Back to the menu, the title, and a red bin that empties the cart.
class _CartHeader extends ConsumerWidget {
  const _CartHeader({required this.onClear});

  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.page,
      AppSpace.lg,
      AppSpace.page,
      AppSpace.lg,
    ),
    child: Row(
      children: [
        _CircleButton(
          icon: AppIcons.back,
          background: AppColors.card,
          color: AppColors.ink,
          onTap: () => ref.read(tabIndexProvider.notifier).go(0),
        ),
        const SizedBox(width: AppSpace.x2l),
        Expanded(
          child: FadeSlideIn(
            offset: const Offset(0, 10),
            child: Text(
              context.s.yourOrder,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sans(
                fontSize: AppFont.h1,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
        AnimatedScale(
          scale: onClear == null ? 0 : 1,
          duration: Motion.medium,
          curve: Curves.easeOutBack,
          child: _CircleButton(
            icon: AppIcons.delete,
            background: AppColors.terracotta.withValues(alpha: 0.12),
            color: AppColors.terracotta,
            onTap: onClear ?? () {},
          ),
        ),
      ],
    ),
  );
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.background,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.9,
    child: Material(
      color: background,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: AppSize.roundButton,
          height: AppSize.roundButton,
          child: Icon(icon, color: color, size: AppIcon.xl),
        ),
      ),
    ),
  );
}

/// The grey card: where it is made, each drink, and "+ Add more".
class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.cart, required this.onQty});

  final Cart cart;
  final Future<void> Function(String id, int qty) onQty;

  /// "M · Sugar: Less · "No ice"" under a drink: from the server once it
  /// keeps choices, from the device until then.
  static String _detail(
    CartLine line,
    List<MenuItem> menu,
    Map<String, LineChoice> choices,
    S s,
  ) {
    // A shelf product: its pack and grind (docs/products.md).
    if (line.isProduct) {
      return [
        ?line.variantLabel,
        if (line.grindId != null && line.grindId != 'whole')
          s.grindName(line.grindId!),
      ].join(' · ');
    }
    if (line.serverHasChoices) {
      return [
        ?line.sizeLabel,
        ...line.optionNames,
        if (line.note.isNotEmpty) '"${line.note}"',
      ].join(' · ');
    }
    final item = menu.where((m) => m.id == line.menuItemId).firstOrNull;
    final choice = choices[line.key];
    if (item == null || choice == null) return line.sizeLabel ?? '';
    return choiceSummary(item, choice, s, sizeLabel: line.sizeLabel);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuProvider).value ?? const <MenuItem>[];
    final choices = ref.watch(lineChoicesProvider);
    final branch = cart.branch;
    final closed = branch != null && !branch.isOpen;
    final s = context.s;

    final Widget branchRow = InkWell(
      onTap: () => showBranchSheet(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.xl,
          AppSpace.md,
          AppSpace.xl,
        ),
        child: Row(
          children: [
            Container(
              width: AppSize.thumb,
              height: AppSize.thumb,
              decoration: BoxDecoration(
                color: AppColors.green,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                AppIcons.branchActive,
                color: Colors.white,
                size: AppIcon.xl,
              ),
            ),
            const SizedBox(width: AppSpace.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    branch == null
                        ? s.preparedAtLabel
                        : s.preparedAt(branch.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sans(
                      fontSize: AppFont.titleMd,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpace.hair),
                  Row(
                    children: [
                      Icon(
                        closed ? AppIcons.prepTime : AppIcons.location,
                        size: AppIcon.xs,
                        color: closed ? AppColors.terracotta : AppColors.muted,
                      ),
                      const SizedBox(width: AppSpace.xxs),
                      Expanded(
                        child: Text(
                          branch == null
                              ? s.chooseBranch
                              : closed
                              ? s.closedNow
                              : (branch.address.isNotEmpty
                                    ? branch.address
                                    : s.openUntilShort(branch.closesAt)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sans(
                            fontSize: AppFont.bodyMd,
                            color: closed
                                ? AppColors.terracotta
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(AppIcons.forward, color: AppColors.muted, size: AppIcon.lg),
          ],
        ),
      ),
    );

    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: Motion.medium,
        curve: Motion.curve,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            branchRow,
            for (final (i, l) in cart.lines.indexed) ...[
              const _Divider(),
              FadeSlideIn(
                key: ValueKey(l.key),
                delay: Motion.stagger(i + 1),
                offset: const Offset(0, 14),
                child: _LineRow(
                  line: l,
                  detail: _detail(l, menu, choices, context.s),
                  onQty: (q) => onQty(l.key, q),
                ),
              ),
            ],
            const _Divider(),
            TextButton.icon(
              onPressed: () => ref.read(tabIndexProvider.notifier).go(0),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.green,
                minimumSize: const Size.fromHeight(56),
                shape: const RoundedRectangleBorder(),
              ),
              icon: const Icon(AppIcons.add, size: AppIcon.lg),
              label: Text(
                s.addMore,
                style: sans(
                  fontSize: AppFont.titleMd,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: 18,
    endIndent: 18,
    color: AppColors.line,
  );
}

/// One drink: photo, name, line total, and a stepper whose minus turns into
/// a bin at one.
class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.onQty, this.detail = ''});

  final CartLine line;

  /// The drink's choices in words, or empty.
  final String detail;
  final ValueChanged<int> onQty;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.xl,
      AppSpace.lg,
      AppSpace.lg,
      AppSpace.lg,
    ),
    child: Row(
      children: [
        Container(
          width: AppSize.thumb,
          height: AppSize.thumb,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: CoffeeThumb(
            imageUrl: line.imageUrl,
            radius: 16,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: AppSpace.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(
                  fontSize: AppFont.titleMd,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              if (detail.isNotEmpty)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sans(fontSize: AppFont.body, color: AppColors.green),
                ),
              const SizedBox(height: AppSpace.hair),
              AnimatedSwitcher(
                duration: Motion.fast,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: Text.rich(
                  key: ValueKey(line.lineTotal),
                  TextSpan(
                    children: [
                      TextSpan(
                        text: money(line.lineTotal, context.lang),
                        style: sans(
                          fontSize: AppFont.bodyLg,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      if (line.qty > 1)
                        TextSpan(
                          text:
                              ' · ${context.s.each(money(line.price, context.lang))}',
                          style: sans(
                            fontSize: AppFont.bodyMd,
                            color: AppColors.muted,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        _LineStepper(
          qty: line.qty,
          onMinus: () => onQty(line.qty - 1),
          onPlus: line.qty < (line.isProduct ? maxProductQty : 99)
              ? () => onQty(line.qty + 1)
              : null,
        ),
      ],
    ),
  );
}

class _LineStepper extends StatelessWidget {
  const _LineStepper({
    required this.qty,
    required this.onMinus,
    required this.onPlus,
  });

  final int qty;
  final VoidCallback onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final bin = qty <= 1;
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: IconButton(
              padding: EdgeInsets.zero,
              onPressed: onMinus,
              icon: AnimatedSwitcher(
                duration: Motion.fast,
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  bin ? AppIcons.delete : AppIcons.remove,
                  key: ValueKey(bin),
                  color: bin ? AppColors.terracotta : AppColors.ink,
                  size: AppIcon.md,
                ),
              ),
            ),
          ),
          SizedBox(
            width: 28,
            child: AnimatedSwitcher(
              duration: Motion.fast,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(a),
                  child: c,
                ),
              ),
              child: Text(
                '$qty',
                key: ValueKey(qty),
                textAlign: TextAlign.center,
                style: sans(
                  fontSize: AppFont.titleMd,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
          Pressable(
            scale: 0.88,
            child: Material(
              color: onPlus == null ? AppColors.line : AppColors.green,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPlus,
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(AppIcons.add, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The fixed foot: payment and note chips, the total, the swipe, the terms.
/// It sits above the floating nav bar, which covers its bottom padding.
class _CheckoutPanel extends ConsumerWidget {
  const _CheckoutPanel({
    required this.cart,
    required this.note,
    required this.placing,
    required this.onNote,
    required this.onPlace,
  });

  final Cart cart;
  final TextEditingController note;
  final bool placing;
  final VoidCallback onNote;
  final VoidCallback onPlace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final navSpace =
        AppSize.navBar + 8 + MediaQuery.paddingOf(context).bottom + 8;
    final (pre, terms, mid, privacy, post) = s.swipeTerms;
    final link = sans(
      fontSize: AppFont.body,
      fontWeight: FontWeight.w600,
      color: AppColors.green,
    );

    return FadeSlideIn(
      offset: const Offset(0, 60),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.xl,
          AppSpace.page,
          navSpace,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.line)),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  _PanelChip(
                    icon: AppIcons.payment,
                    label: s.paymentSystem,
                    active: true,
                    onTap: () => showPaymentSheet(context),
                  ),
                  const SizedBox(width: AppSpace.md),
                  ValueListenableBuilder(
                    valueListenable: note,
                    builder: (_, value, _) => _PanelChip(
                      icon: AppIcons.note,
                      label: s.noteChip,
                      active: value.text.trim().isNotEmpty,
                      onTap: onNote,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  s.itemCount(cart.itemCount),
                  style: sans(fontSize: AppFont.bodyLg, color: AppColors.muted),
                ),
                const Spacer(),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: AnimatedSwitcher(
                      duration: Motion.medium,
                      transitionBuilder: (c, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, 0.3),
                            end: Offset.zero,
                          ).animate(a),
                          child: c,
                        ),
                      ),
                      child: Text(
                        money(cart.total, context.lang),
                        key: ValueKey(cart.total),
                        style: sans(
                          fontSize: AppFont.h1,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            SwipeButton(
              label: s.placeOrderShort,
              knobKey: placeOrderKnobKey,
              enabled: cart.canOrder,
              loading: placing,
              onConfirmed: onPlace,
            ),
            const SizedBox(height: AppSpace.md),
            Center(
              child: Text.rich(
                TextSpan(
                  style: sans(fontSize: AppFont.body, color: AppColors.muted),
                  children: [
                    TextSpan(text: pre),
                    TextSpan(
                      text: terms,
                      style: link,
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => openLink(context, SupportInfo.termsUrl),
                    ),
                    TextSpan(text: mid),
                    TextSpan(
                      text: privacy,
                      style: link,
                      recognizer: TapGestureRecognizer()
                        ..onTap = () =>
                            openLink(context, SupportInfo.privacyUrl),
                    ),
                    TextSpan(text: post),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Payment ✓" / "Note for barista": light green and ticked when set.
class _PanelChip extends StatelessWidget {
  const _PanelChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.95,
    onTap: onTap,
    child: AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.curve,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x3l,
        vertical: AppSpace.xl,
      ),
      decoration: BoxDecoration(
        color: active ? AppColors.sage : AppColors.card,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: AppIcon.md,
            color: active ? AppColors.green : AppColors.ink,
          ),
          const SizedBox(width: AppSpace.sm),
          Text(
            label,
            style: sans(
              fontSize: AppFont.bodyLg,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.green : AppColors.ink,
            ),
          ),
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.curve,
            child: active
                ? Padding(
                    padding: EdgeInsets.only(left: AppSpace.xs),
                    child: Icon(
                      AppIcons.check,
                      size: AppIcon.sm,
                      color: AppColors.green,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}

class _EmptyCart extends ConsumerWidget {
  const _EmptyCart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x7l,
        0,
        AppSpace.x7l,
        kNavClearance,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Motion.slow,
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 120,
              height: 120,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.sage,
                shape: BoxShape.circle,
              ),
              child: Icon(
                AppIcons.cart,
                size: AppIcon.xxl,
                color: AppColors.green,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.x5l),
          Text(context.s.cartEmptyTitle, style: display(AppFont.h1)),
          const SizedBox(height: AppSpace.sm),
          Text(
            context.s.cartEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: AppFont.bodyLg),
          ),
          const SizedBox(height: AppSpace.x5l),
          SizedBox(
            width: 200,
            child: PillButton(
              label: context.s.browseDrinks,
              onPressed: () => ref.read(tabIndexProvider.notifier).go(0),
            ),
          ),
        ],
      ),
    ),
  );
}

class _RemovedNotice extends ConsumerWidget {
  const _RemovedNotice({required this.line});

  final RemovedLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    margin: const EdgeInsets.only(bottom: AppSpace.lg),
    padding: const EdgeInsets.all(AppSpace.xl),
    decoration: BoxDecoration(
      color: AppColors.terracotta.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.4)),
    ),
    child: Row(
      children: [
        Icon(AppIcons.info, color: AppColors.terracotta, size: AppIcon.md),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Text(switch (line.reason) {
            RemovedReason.notAtBranch => context.s.notAtBranch(
              line.name,
              ref.watch(currentBranchProvider)?.name ?? '',
            ),
            RemovedReason.outOfStock => context.s.outOfStock(line.name),
            _ => context.s.unavailable(line.name),
          }, style: const TextStyle(fontSize: AppFont.bodyMd)),
        ),
        // Such a line holds the order back, so it can be taken out here.
        TextButton(
          onPressed: () => ref.read(cartProvider.notifier).dropRemoved(),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.terracotta,
            visualDensity: VisualDensity.compact,
          ),
          child: Text(context.s.removeUnavailable),
        ),
      ],
    ),
  );
}
