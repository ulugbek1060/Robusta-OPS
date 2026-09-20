import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/profile.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';

/// Step 3 of the flow ("Make it yours"), and the edit-profile screen when [editing].
/// `PUT /me/profile` replaces every field, so editing starts from the saved values.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key, this.editing = false});

  final bool editing;

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  late final TextEditingController _name;
  late final TextEditingController _email;
  String? _birthDate;
  Gender? _gender;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = ref.read(sessionProvider).profile;
    _name = TextEditingController(text: p?.fullName ?? '');
    _email = TextEditingController(text: p?.email ?? '');
    _birthDate = p?.birthDate;
    _gender = p?.gender;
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
    final email = _email.text.trim();
    String? problem;
    if (name.length < 2 || name.length > 80) {
      problem = 'Your name needs 2 to 80 characters.';
    } else if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      problem = 'That email does not look right.';
    }
    if (problem != null) return setState(() => _error = problem);

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .saveProfile(
            ProfileInput(
              fullName: name,
              birthDate: _birthDate,
              gender: _gender,
              email: email.isEmpty ? null : email,
              preferredBranchId: ref
                  .read(sessionProvider)
                  .profile
                  ?.preferredBranchId,
            ),
          );
      if (mounted && widget.editing) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: widget.editing,
      title: widget.editing ? 'Your details' : 'Make it yours',
      subtitle: widget.editing
          ? 'Keep your profile up to date.'
          : 'One account for orders, favorites and pickup times.',
      children: [
        const FieldLabel('Name'),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          decoration: const InputDecoration(hintText: 'Aziza Karimova'),
        ),
        const SizedBox(height: 18),
        const FieldLabel('Email (optional)'),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(hintText: 'you@example.com'),
        ),
        const SizedBox(height: 18),
        const FieldLabel('Birthday (optional)'),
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
                      fontSize: 16,
                      color: _birthDate == null
                          ? AppColors.muted.withValues(alpha: 0.7)
                          : AppColors.ink,
                    ),
                  ),
                ),
                if (_birthDate != null)
                  GestureDetector(
                    onTap: () => setState(() => _birthDate = null),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  )
                else
                  const Icon(
                    Icons.calendar_today_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const FieldLabel('Gender (optional)'),
        Wrap(
          spacing: 8,
          children: [
            for (final g in Gender.values)
              ChoiceChip(
                label: Text(g.name[0].toUpperCase() + g.name.substring(1)),
                selected: _gender == g,
                onSelected: (on) => setState(() => _gender = on ? g : null),
                showCheckmark: false,
                shape: const StadiumBorder(
                  side: BorderSide(color: AppColors.line),
                ),
                backgroundColor: AppColors.card,
                selectedColor: AppColors.forest,
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _gender == g ? AppColors.cream : AppColors.ink,
                ),
              ),
          ],
        ),
        ErrorLine(_error),
        const SizedBox(height: 28),
        PillButton(
          label: widget.editing ? 'Save' : 'Continue',
          onPressed: _save,
          loading: _busy,
        ),
        if (!widget.editing)
          Center(
            child: TextButton(
              onPressed: () => ref.read(sessionProvider.notifier).signOut(),
              child: const Text('Use a different number'),
            ),
          ),
      ],
    );
  }
}
