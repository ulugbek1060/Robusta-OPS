import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'phone_screen.dart';

/// Opens the optional sign-up: phone number, then code. The guest's cart and orders move into the account.
Future<void> openSignUp(BuildContext context) => Navigator.of(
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
    padding: const EdgeInsets.all(AppSpace.page),
    decoration: BoxDecoration(
      color: AppColors.sage,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(AppFont.h3)),
        const SizedBox(height: AppSpace.xs),
        Text(
          body,
          style: TextStyle(
            color: AppColors.muted,
            fontSize: AppFont.bodyLg,
            height: 1.4,
          ),
        ),
        const SizedBox(height: AppSpace.x2l),
        PillButton(
          label: action ?? context.s.signUp,
          onPressed: () => openSignUp(context),
        ),
      ],
    ),
  );
}
