import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/api/api_exception.dart';
import '../../data/models/cart.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../branches/branch_sheet.dart';
import '../orders/order_detail_screen.dart';
import '../shell/main_shell.dart';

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
  bool _placing = false;
  String? _nameError;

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
      if (mounted) showMessage(context, errorText(e, context.s));
    }
  }

  Future<void> _place() async {
    // A guest names the pickup (2 to 80 characters); a signed-in customer's profile does it.
    final guest = ref.read(sessionProvider).isGuest;
    final name = _name.text.trim();
    if (guest && (name.length < 2 || name.length > 80)) {
      setState(() => _nameError = context.s.nameLength);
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
            note: _note.text,
            name: guest ? name : null,
            phone: guest ? _phone.text : null,
          );
      _note.clear();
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
      });
      if (e.code == ApiCode.branchRequired) showBranchSheet(context);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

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
    final branch = cart.branch;
    final chosen = branch != null;
    final closed = chosen && !branch.isOpen;
    final guest = ref.watch(sessionProvider.select((s) => s.isGuest));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, kNavClearance),
      children: [
        ScreenTitle(context.s.yourOrder),
        const SizedBox(height: 18),
        FadeSlideIn(
          delay: Motion.stagger(1),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.sage,
                  child: Icon(Icons.place_outlined, color: AppColors.green),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chosen
                            ? context.s.preparedAt(branch.name)
                            : context.s.preparedAtLabel,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        closed
                            ? context.s.closedNow
                            : (chosen
                                  ? context.s.openUntilShort(branch.closesAt)
                                  : context.s.chooseBranch),
                        style: TextStyle(
                          color: closed
                              ? AppColors.terracotta
                              : AppColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => showBranchSheet(context),
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.sage,
                    foregroundColor: AppColors.green,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: Text(
                    chosen ? context.s.change : context.s.choose,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final r in cart.removed) _RemovedNotice(line: r),
        for (final (i, l) in cart.lines.indexed)
          FadeSlideIn(
            key: ValueKey(l.menuItemId),
            delay: Motion.stagger(i + 2),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _LineCard(line: l, onQty: (q) => _setQty(l.menuItemId, q)),
            ),
          ),
        if (cart.lines.isNotEmpty) ...[
          if (guest) ...[
            const SizedBox(height: 8),
            Text(context.s.nameForOrder, style: overline()),
            const SizedBox(height: 8),
            TextField(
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
            const SizedBox(height: 16),
            Text(context.s.phoneOptional, style: overline()),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
              ],
              decoration: const InputDecoration(hintText: '+998 90 123 45 67'),
            ),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 8),
          Text(context.s.noteForBarista, style: overline()),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: context.s.noteHint,
              counterText: '',
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                _TotalRow(context.s.items, '${cart.itemCount}'),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppColors.line),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      context.s.total,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Sums run long ("125 000 so'm"): shrink rather than overflow.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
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
                            style: display(26, color: AppColors.green),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PillButton(
            label: context.s.placeOrder(money(cart.total, context.lang)),
            onPressed: cart.canOrder ? _place : null,
            loading: _placing,
          ),
        ],
      ],
    );
  }
}

class _EmptyCart extends ConsumerWidget {
  const _EmptyCart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, kNavClearance),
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
              decoration: const BoxDecoration(
                color: AppColors.sage,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 48,
                color: AppColors.green,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(context.s.cartEmptyTitle, style: display(26)),
          const SizedBox(height: 8),
          Text(
            context.s.cartEmptyBody,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 15),
          ),
          const SizedBox(height: 24),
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

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.onQty});

  final CartLine line;
  final ValueChanged<int> onQty;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.medium,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: AppColors.line),
      boxShadow: [
        BoxShadow(
          color: AppColors.forest.withValues(alpha: 0.05),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      children: [
        CoffeeThumb(imageUrl: line.imageUrl, size: 68, radius: 18),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              Text(
                context.s.each(money(line.price, context.lang)),
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 8),
              QtyStepper(
                compact: true,
                qty: line.qty,
                onMinus: () => onQty(line.qty - 1),
                onPlus: line.qty < 99 ? () => onQty(line.qty + 1) : null,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        // Keeps room for the name and stepper however long the sum is.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedSwitcher(
              duration: Motion.fast,
              child: Text(
                money(line.lineTotal, context.lang),
                key: ValueKey(line.lineTotal),
                style: const TextStyle(
                  color: AppColors.green,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
      ],
    ),
  );
}

class _RemovedNotice extends StatelessWidget {
  const _RemovedNotice({required this.line});

  final RemovedLine line;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.terracotta.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.4)),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: AppColors.terracotta,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.s.unavailable(line.name),
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    ),
  );
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
      Text(
        value,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
