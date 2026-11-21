import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../settings/language_picker.dart';

/// Staff sign-in: the worker's phone number and password open their own
/// branch, and only theirs (`POST /staff-auth/login`).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phone = TextEditingController(text: '+998 ');
  final _password = TextEditingController();
  late bool _remember;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider.notifier);
    _remember = session.rememberMe;
    final phone = session.rememberedPhone;
    if (_remember && phone != null && phone.isNotEmpty) _phone.text = '+$phone';
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = S.of(context);
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (phone.length < 7 || _password.text.isEmpty) {
      setState(() => _error = s.fillBoth);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .login(phone, _password.text, remember: _remember);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final expired = ref.watch(sessionProvider.select((x) => x.expired));
    final message = _error ?? (expired ? s.sessionExpired : null);

    return Scaffold(
      appBar: AppBar(
        actions: const [
          LanguageButton(),
          SizedBox(width: AppSpace.md),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.x6l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const BrandBadge(size: 44),
                        const SizedBox(width: AppSpace.xl),
                        Text('Robusta', style: display(AppFont.h1)),
                        const SizedBox(width: AppSpace.md),
                        Text(s.ops.toUpperCase(), style: overline(context)),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x8l),
                    Text(s.signInTitle, style: display(AppFont.display)),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      s.signInLead,
                      style: sans(
                        fontSize: AppFont.bodyLg,
                        color: context.colors.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpace.x6l),
                    TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d+ ()-]')),
                      ],
                      decoration: InputDecoration(
                        labelText: s.phone,
                        prefixIcon: const Icon(
                          AppIcons.phone,
                          size: AppIcon.md,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                    TextField(
                      controller: _password,
                      obscureText: _obscure,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: s.password,
                        prefixIcon: const Icon(AppIcons.lock, size: AppIcon.md),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure ? AppIcons.eye : AppIcons.eyeSlash,
                            size: AppIcon.md,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    CheckboxListTile(
                      value: _remember,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _remember = v ?? true),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      title: Text(
                        s.rememberMe,
                        style: sans(
                          fontSize: AppFont.bodyLg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        s.rememberMeHint,
                        style: sans(
                          fontSize: AppFont.body,
                          color: context.colors.muted,
                        ),
                      ),
                    ),
                    if (message != null) ...[
                      const SizedBox(height: AppSpace.xl),
                      Text(
                        message,
                        style: sans(
                          fontSize: AppFont.bodyMd,
                          color: context.colors.danger,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.x3l),
                    SizedBox(
                      width: double.infinity,
                      height: AppSize.button,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy ? s.signingIn : s.signIn),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
