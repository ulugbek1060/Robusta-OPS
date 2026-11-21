import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/api/api_exception.dart';
import '../../data/models/profile.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.phone, required this.initial});

  final String phone;
  final OtpRequestResult initial;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  Timer? _ticker;
  int _resendIn = 0;
  bool _busy = false;
  String? _error;
  bool _devPrefilled = false;
  bool _prefilling = false;

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.initial.resendAfterSeconds);
    _prefillDevCode(widget.initial.devCode);
  }

  /// Dev server only (`devCode` is absent in production). Debug builds only: this fills the
  /// field but never taps Verify itself, so the real screen flow — the user pressing Verify —
  /// is still what gets tested. `_prefilling` stops the fill from tripping the manual-entry
  /// auto-verify in [onChanged] below. Never logged or persisted.
  void _prefillDevCode(String? devCode) {
    if (!kDebugMode || devCode == null) return;
    _prefilling = true;
    _code.text = devCode;
    _prefilling = false;
    setState(() => _devPrefilled = true);
  }

  void _startCountdown(int seconds) {
    _ticker?.cancel();
    setState(() => _resendIn = seconds);
    if (seconds <= 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .verifyOtp(widget.phone, code);
      if (!mounted) return;
      // Route on profileComplete, not isNewUser: someone may have quit before filling it in.
      ref.read(sessionProvider.notifier).signedInWith(session);
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      _code.clear();
      setState(() {
        _error = switch (e.code) {
          ApiCode.otpIncorrect => context.s.codeWrong(e.attemptsLeft),
          ApiCode.otpExpired => context.s.codeExpired,
          _ => errorText(e, context.s),
        };
      });
      if (e.code == ApiCode.otpExpired) _startCountdown(0);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _devPrefilled = false;
    });
    try {
      final r = await ref.read(authRepositoryProvider).requestOtp(widget.phone);
      _startCountdown(r.resendAfterSeconds);
      _code.clear();
      _prefillDevCode(r.devCode);
      if (mounted) showMessage(context, context.s.newCodeSent);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isRateLimited) _startCountdown(e.retryAfterSec ?? 60);
      setState(() => _error = errorText(e, context.s));
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      title: context.s.checkTexts,
      subtitle: context.s.codeSentTo(widget.phone),
      children: [
        FieldLabel(context.s.code),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: display(
            30,
            color: AppColors.forest,
          ).copyWith(letterSpacing: 10),
          onChanged: (v) {
            if (_prefilling) return;
            setState(() {
              _error = null;
              _devPrefilled = false;
            });
            if (v.length == 6) _verify();
          },
          decoration: const InputDecoration(
            counterText: '',
            hintText: '••••••',
          ),
        ),
        if (_devPrefilled)
          Padding(
            padding: EdgeInsets.only(top: AppSpace.xxs),
            child: Center(
              child: Text(
                context.s.devCode,
                style: TextStyle(
                  fontSize: AppFont.small,
                  color: AppColors.forest,
                ),
              ),
            ),
          ),
        ErrorLine(_error),
        const SizedBox(height: AppSpace.x5l),
        PillButton(
          label: context.s.verify,
          onPressed: _code.text.length == 6 ? _verify : null,
          loading: _busy,
        ),
        const SizedBox(height: AppSpace.x2l),
        Center(
          child: TextButton(
            onPressed: _resendIn > 0 ? null : _resend,
            child: Text(
              _resendIn > 0
                  ? context.s.resendIn(_resendIn)
                  : context.s.resendCode,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}
