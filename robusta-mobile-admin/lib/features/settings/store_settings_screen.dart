import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/branch_data.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// The branch's own settings: the same document the owner edits from the
/// branch list.
class StoreSettingsScreen extends ConsumerStatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  ConsumerState<StoreSettingsScreen> createState() =>
      _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends ConsumerState<StoreSettingsScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _opens = TextEditingController();
  final _closes = TextEditingController();
  String _savedPhone = '';
  bool _isOpen = true;
  bool _filled = false;
  bool _busy = false;

  static final _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  @override
  void dispose() {
    for (final c in [_name, _address, _phone, _opens, _closes]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Branch b) {
    _name.text = b.name;
    _address.text = b.address;
    _savedPhone = _phone.text = phoneFieldText(b.phone);
    _opens.text = b.opensAt;
    _closes.text = b.closesAt;
    _isOpen = b.isOpen;
    _filled = true;
  }

  Future<void> _pickTime(TextEditingController c) async {
    final parts = c.text.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 8,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      c.text =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _save() async {
    final s = S.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(storeProvider.notifier)
          .save(
            name: _name.text.trim(),
            address: _address.text.trim(),
            phone: phoneValue(_phone.text),
            opensAt: _opens.text.trim(),
            closesAt: _closes.text.trim(),
            isOpen: _isOpen,
          );
      if (mounted) showSnack(context, s.settingsSaved);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e, s), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final store = ref.watch(storeProvider);
    if (!_filled && store.value != null) _fill(store.value!);

    String? required(String? v) =>
        (v ?? '').trim().isEmpty ? s.nameRequired : null;
    String? time(String? v) =>
        _time.hasMatch((v ?? '').trim()) ? null : s.timeFormat;

    // Optional, but not half-typed. One saved in an odd shape may stay.
    String? phone(String? v) =>
        v == _savedPhone || phoneValue(v ?? '').isEmpty || isPhoneComplete(v!)
        ? null
        : s.phoneIncomplete;

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: !_filled
          ? (store.hasError
                ? ErrorRetry(
                    error: store.error!,
                    onRetry: () => ref.invalidate(storeProvider),
                  )
                : const Center(child: CircularProgressIndicator()))
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.sm,
                  AppSpace.page,
                  AppSpace.x7l,
                ),
                children: [
                  Panel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x3l,
                      vertical: AppSpace.xs,
                    ),
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.storeIsOpen,
                        style: sans(
                          fontSize: AppFont.title,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        s.storeIsOpenHint,
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                      value: _isOpen,
                      onChanged: (v) => setState(() => _isOpen = v),
                    ),
                  ),
                  const SizedBox(height: AppSpace.x3l),
                  TextFormField(
                    controller: _name,
                    validator: required,
                    decoration: InputDecoration(labelText: s.storeName),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  TextFormField(
                    controller: _address,
                    validator: required,
                    decoration: InputDecoration(labelText: s.address),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    inputFormatters: const [PhoneInputFormatter()],
                    validator: phone,
                    decoration: InputDecoration(labelText: s.phone),
                  ),
                  const SizedBox(height: AppSpace.xl),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _opens,
                          readOnly: true,
                          validator: time,
                          onTap: () => _pickTime(_opens),
                          decoration: InputDecoration(labelText: s.opens),
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: TextFormField(
                          controller: _closes,
                          readOnly: true,
                          validator: time,
                          onTap: () => _pickTime(_closes),
                          decoration: InputDecoration(labelText: s.closes),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x5l),
                  SizedBox(
                    height: AppSize.button,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? s.saving : s.save),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
