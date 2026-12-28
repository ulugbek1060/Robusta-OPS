import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../orders/order_sheet.dart';

/// One customer at this branch: contact, loyalty balance and their tickets.
/// Pops `true` when something changed, so the list reloads.
class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<CustomerDetailScreen> createState() =>
      _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  Customer? _customer;

  /// All of the customer's tickets, from the server; the list shows the latest 50.
  int? _orderCount;
  List<Order> _orders = const [];
  List<PointsMove>? _moves;
  Object? _error;
  bool _changed = false;
  bool _busy = false;

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _delta = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _delta.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final (c, orders) = await ref.read(repoProvider).customer(widget.id);
      if (!mounted) return;
      setState(() {
        _customer = c;
        _orderCount = c.orderCount;
        _orders = orders;
        _name.text = c.name;
        _phone.text = phoneFieldText(c.phone);
        _email.text = c.email;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
    _loadMoves();
  }

  /// The history is extra: if it fails the rest of the screen still works.
  Future<void> _loadMoves() async {
    try {
      final moves = await ref.read(repoProvider).pointsMoves(widget.id);
      if (mounted) setState(() => _moves = moves);
    } catch (_) {
      if (mounted) setState(() => _moves = const []);
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (_name.text.trim().isEmpty || phoneValue(_phone.text).isEmpty) {
      showSnack(context, s.nameRequired, error: true);
      return;
    }
    if (!isPhoneComplete(_phone.text) &&
        _phone.text != phoneFieldText(_customer?.phone)) {
      showSnack(context, s.phoneIncomplete, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final c = await ref
          .read(repoProvider)
          .updateCustomer(
            widget.id,
            name: _name.text.trim(),
            phone: phoneValue(_phone.text),
            email: _email.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        _customer = c;
        _changed = true;
      });
      FocusScope.of(context).unfocus();
      showSnack(context, s.updated(c.name));
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _adjust() async {
    final s = S.of(context);
    final delta = int.tryParse(_delta.text.trim());
    if (delta == null || delta == 0) {
      showSnack(context, s.pointsInvalid, error: true);
      return;
    }
    final note = _note.text.trim();
    if (note.isEmpty) {
      showSnack(context, s.pointsReasonRequired, error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final c = await ref
          .read(repoProvider)
          .adjustPoints(widget.id, delta, note);
      if (!mounted) return;
      setState(() {
        _customer = c;
        _changed = true;
        _delta.clear();
        _note.clear();
      });
      _loadMoves();
      FocusScope.of(context).unfocus();
      showSnack(context, s.pointsFlash(delta));
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = LanguageScope.of(context);
    final c = _customer;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(c?.name ?? '')),
        body: c == null
            ? (_error != null
                  ? ErrorRetry(error: _error!, onRetry: _load)
                  : const Center(child: CircularProgressIndicator()))
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.sm,
                  AppSpace.page,
                  AppSpace.x7l,
                ),
                children: [
                  Panel(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.points.toUpperCase(),
                                    style: overline(context),
                                  ),
                                  const SizedBox(height: AppSpace.xxs),
                                  Text(
                                    '${c.loyaltyPoints}',
                                    style: display(AppFont.display),
                                  ),
                                  Text(
                                    s.tier(Tier.of(c.loyaltyPoints)),
                                    style: sans(
                                      fontSize: AppFont.body,
                                      color: context.colors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: _delta,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      signed: true,
                                    ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^-?\d*'),
                                  ),
                                ],
                                decoration: InputDecoration(
                                  hintText: s.pointsDelta,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpace.sm),
                            FilledButton(
                              onPressed: _busy ? null : _adjust,
                              child: Text(s.apply),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        TextField(
                          controller: _note,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: s.pointsReason,
                            counterText: '',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.x5l),
                  Text(s.pointsHistory.toUpperCase(), style: overline(context)),
                  const SizedBox(height: AppSpace.sm),
                  if (_moves == null)
                    const Padding(
                      padding: EdgeInsets.all(AppSpace.lg),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_moves!.isEmpty)
                    Text(
                      s.pointsHistoryEmpty,
                      style: sans(
                        fontSize: AppFont.body,
                        color: context.colors.muted,
                      ),
                    ),
                  for (final m in _moves ?? const <PointsMove>[])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        s.pointsReasonLabel(m.reason),
                        style: sans(
                          fontSize: AppFont.bodyLg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        [
                          s.when(m.at),
                          if (m.orderId != null) s.orderN(m.orderId!),
                          if (m.note.isNotEmpty) m.note,
                          if (m.reason == 'manual') m.byName,
                        ].join(' · '),
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                      trailing: Text(
                        m.delta > 0 ? '+${m.delta}' : '${m.delta}',
                        style: display(
                          AppFont.title,
                          color: m.delta > 0
                              ? context.colors.forest
                              : context.colors.danger,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpace.x5l),
                  Text(s.contact.toUpperCase(), style: overline(context)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: s.name),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: const [PhoneInputFormatter()],
                    decoration: InputDecoration(labelText: s.phone),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: s.email,
                      hintText: s.noEmail,
                    ),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? s.saving : s.save),
                    ),
                  ),
                  const SizedBox(height: AppSpace.x5l),
                  Text(
                    '${s.orders.toUpperCase()} · ${_orderCount ?? _orders.length}',
                    style: overline(context),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  if (_orders.isEmpty)
                    EmptyState(icon: AppIcons.receipt, text: s.noOrders),
                  for (final o in _orders)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => showOrderSheet(context, o.id, fallback: o),
                      title: Text(
                        '#${o.id} · ${money(o.total, lang)}',
                        style: sans(
                          fontSize: AppFont.title,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${s.when(o.placedAt)}\n${o.itemsSummary}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                      trailing: Tag.status(o.status, s),
                    ),
                ],
              ),
      ),
    );
  }
}
