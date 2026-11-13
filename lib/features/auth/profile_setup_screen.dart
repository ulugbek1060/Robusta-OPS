import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../data/models/profile.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';
import '../../core/app_icons.dart';

/// Shown after sign-up while `profileComplete` is false ("Make it yours"), and the edit-profile screen when [editing].
/// `PUT /me/profile` replaces every field, so editing starts from the saved values.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.editing = false});

  final bool editing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  late final TextEditingController _name;
  String? _birthDate;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = ref.read(sessionProvider).profile;
    _name = TextEditingController(text: p?.fullName ?? '');
    _birthDate = p?.birthDate;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial =
        DateTime.tryParse(_birthDate ?? '') ??
        DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now.subtract(const Duration(days: 1)),
    );
    if (picked != null) {
      setState(() => _birthDate = picked.toIso8601String().substring(0, 10));
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final birthDate = _birthDate;
    String? problem;
    if (name.length < 2 || name.length > 80) {
      problem = context.s.nameLength;
    } else if (birthDate == null) {
      problem = context.s.addBirthDate;
    }
    if (problem != null) return setState(() => _error = problem);

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .saveProfile(ProfileInput(fullName: name, birthDate: birthDate!));
      if (mounted && widget.editing) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e, context.s));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: widget.editing,
      title: widget.editing ? context.s.yourDetails : context.s.makeItYours,
      subtitle: widget.editing
          ? context.s.keepProfileUpToDate
          : context.s.oneAccount,
      children: [
        FieldLabel(context.s.name),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          decoration: InputDecoration(hintText: context.s.nameExample),
        ),
        const SizedBox(height: AppSpace.x3l),
        FieldLabel(context.s.dateOfBirth),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(999),
          child: InputDecorator(
            decoration: const InputDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _birthDate ?? 'YYYY-MM-DD',
                    style: TextStyle(
                      fontSize: AppFont.title,
                      color: _birthDate == null
                          ? AppColors.muted.withValues(alpha: 0.7)
                          : AppColors.ink,
                    ),
                  ),
                ),
                const Icon(
                  IconlyLight.calendar,
                  size: AppIcon.sm,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
        ErrorLine(_error),
        const SizedBox(height: AppSpace.x6l),
        PillButton(
          label: widget.editing ? context.s.save : context.s.continueLabel,
          onPressed: _save,
          loading: _busy,
        ),
        if (!widget.editing)
          Center(
            child: TextButton(
              onPressed: () => ref.read(sessionProvider.notifier).signOut(),
              child: Text(context.s.useDifferentNumber),
            ),
          ),
      ],
    );
  }
}
