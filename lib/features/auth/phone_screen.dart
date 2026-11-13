import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';
import 'otp_screen.dart';
import '../../theme/app_theme.dart';

/// Step 7 of the flow (optional, any time): ask for a phone number and send the code.
/// Signing in and registering are the same thing: the first verified number creates the account.
/// Pushed on top of the app, so a guest can back out; their cart and orders come along on success.
class PhoneScreen extends ConsumerStatefulWidget {
  const PhoneScreen({super.key});

  @override
  ConsumerState<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends ConsumerState<PhoneScreen> {
  final _phone = TextEditingController();
  bool _loading = false;
  String? _error;

  /// The server accepts any format; this only stops obviously short input.
  bool get _valid => _phone.text.replaceAll(RegExp(r'\D'), '').length >= 9;

  Future<void> _send() async {
    if (!_valid) {
      setState(() => _error = context.s.phoneInvalid);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final phone = _phone.text.trim();
    try {
      final result = await ref.read(authRepositoryProvider).requestOtp(phone);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OtpScreen(phone: phone, initial: result),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, context.s));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: context.s.signInOrSignUp,
      subtitle: context.s.phoneIntro,
      children: [
        FieldLabel(context.s.phone),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          textInputAction: TextInputAction.done,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
          ],
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _send(),
          decoration: const InputDecoration(hintText: '+998 90 123 45 67'),
        ),
        ErrorLine(_error),
        const SizedBox(height: AppSpace.x5l),
        PillButton(
          label: context.s.sendCode,
          onPressed: _send,
          loading: _loading,
        ),
      ],
    );
  }
}
