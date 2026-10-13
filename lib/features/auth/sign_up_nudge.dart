import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'phone_screen.dart';

/// Opens the optional sign-up: phone number, then code. The guest's cart and orders move into the account.
void openSignUp(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const PhoneScreen()));

/// A card that offers a guest an account, without standing in the way of the order.
class SignUpNudge extends StatelessWidget {
  const SignUpNudge({
    super.key,
    required this.title,
    required this.body,
    this.action,
  });

  final String title;
  final String body;

  /// The button's label; "Sign up" in the app's language when left out.
  final String? action;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.sage,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(22)),
        const SizedBox(height: 6),
        Text(
          body,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 15,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 16),
        PillButton(
          label: action ?? context.s.signUp,
          onPressed: () => openSignUp(context),
        ),
      ],
    ),
  );
}
