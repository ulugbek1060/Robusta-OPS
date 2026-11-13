import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../core/app_icons.dart';

/// Shared frame for the sign-in screens: bean logo, big title, subtitle, then the form.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(
            AppSpace.x5l,
            AppSpace.x2l,
            AppSpace.x5l,
            AppSpace.x7l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  BrandLogo.badge(size: 52),
                  const Spacer(),
                  if (showBack)
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        IconlyLight.arrow_left,
                        color: AppColors.forest,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.x6l),
              Text(title, style: display(AppFont.hero)),
              const SizedBox(height: AppSpace.sm),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: AppFont.title,
                  color: AppColors.muted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpace.x6l),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppSpace.xxs, bottom: AppSpace.sm),
    child: Text(text.toUpperCase(), style: overline()),
  );
}

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: AppSpace.lg, left: AppSpace.xxs),
          child: Text(
            message!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: AppFont.bodyMd,
            ),
          ),
        );
}
