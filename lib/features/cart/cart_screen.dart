import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../data/models/cart.dart';
import '../../state/app_state.dart';
import '../../state/cart_state.dart';
import '../../state/orders_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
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
      if (mounted) showMessage(context, errorText(e));
    }
  }

  Future<void> _place() async {
    // A guest names the pickup (2 to 80 characters); a signed-in customer's profile does it.
    final guest = ref.read(sessionProvider).isGuest;
    final name = _name.text.trim();
    if (guest && (name.length < 2 || name.length > 80)) {
      setState(() => _nameError = 'Your name needs 2 to 80 characters.');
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
        ApiCode.cartChanged =>
          'Your cart changed, so we did not place the order. Check it and confirm again.',
        ApiCode.branchClosed =>
          'That branch is closed right now. Pick another store or try later.',
        ApiCode.branchUnavailable =>
          'That branch is no longer available. Pick another store.',
        ApiCode.branchRequired => 'Choose a pickup branch first.',
        ApiCode.cartEmpty => 'Your cart is empty.',
        ApiCode.nameRequired => 'Add your name so the barista can call it.',
        _ when e.isRateLimited && e.retryAfterSec != null =>
          'You have ordered a lot lately. Try again in ${e.retryAfterSec}s.',
        _ => errorText(e),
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
      child: cart.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) =>
            ErrorRetry(error: e, onRetry: () => ref.invalidate(cartProvider)),
        data: (c) =>
            c.isEmpty && c.removed.isEmpty ? const _EmptyCart() : _content(c),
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
        Text('Your order', style: display(32)),
        const SizedBox(height: 18),
        Container(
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
                      chosen ? 'Prepared at ${branch.name}' : 'Prepared at',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      closed
                          ? 'Closed right now'
                          : (chosen
                                ? 'Open until ${branch.closesAt}'
                                : 'Choose a branch'),
                      style: TextStyle(
                        color: closed ? AppColors.terracotta : AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => showBranchSheet(context),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.cream,
                  foregroundColor: AppColors.forest,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                child: Text(
                  chosen ? 'Change' : 'Choose',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final r in cart.removed) _RemovedNotice(line: r),
        for (final l in cart.lines) ...[
          _LineCard(line: l, onQty: (q) => _setQty(l.menuItemId, q)),
          const SizedBox(height: 12),
        ],
        if (cart.lines.isNotEmpty) ...[
          if (guest) ...[
            const SizedBox(height: 8),
            Text('NAME FOR THE ORDER', style: overline()),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              onChanged: (_) => setState(() => _nameError = null),
              decoration: InputDecoration(
                hintText: 'Jamshid',
                counterText: '',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 16),
            Text('PHONE (OPTIONAL)', style: overline()),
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
          Text('NOTE FOR THE BARISTA', style: overline()),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Oat milk please',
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
                _TotalRow('Items', '${cart.itemCount}'),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: AppColors.line),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                    Text(money(cart.total), style: display(26)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PillButton(
            label: 'Place order · ${money(cart.total)}',
            onPressed: cart.canOrder ? _place : null,
            loading: _placing,
          ),
        ],
      ],
    );
  }
}

class _EmptyCart extends ConsumerWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, kNavClearance),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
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
          const SizedBox(height: 24),
          Text('Nothing here yet', style: display(26)),
          const SizedBox(height: 8),
          const Text(
            'Add a drink from the menu and it will wait for you here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 15),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: 200,
            child: PillButton(
              label: 'Browse drinks',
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(24),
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
                '${money(line.price)} each',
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
        Text(
          money(line.lineTotal),
          style: const TextStyle(
            color: AppColors.forest,
            fontWeight: FontWeight.w800,
            fontSize: 16,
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
            '${line.name} is not available right now, so it is not in your total.',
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
