import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_icons.dart';
import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../core/support_info.dart';
import '../../state/app_state.dart';
import '../../state/language_state.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../auth/sign_up_nudge.dart';
import '../profile/profile_sheets.dart' show openLink;
import 'onboarding_video.dart';

/// The first screen: one page over the looping roaster video, no slides.
///
/// The brand and a language picker sit on top; the headline, a line of copy
/// and the two ways in sit at the bottom: sign in with a phone number, or
/// look around as a guest without an account. The video is dark, so the
/// screen is drawn light-on-dark whatever the app theme.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  /// The colour the bottom of the screen fades into.
  static const _night = Color(0xFF0D110A);

  /// Signs in with a phone number. The onboarding is marked done only once
  /// that worked, so backing out of the phone screen lands here again.
  Future<void> _phone(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    await openSignUp(context);
    if (container.read(sessionProvider).status != SessionStatus.guest) {
      container.read(onboardedProvider.notifier).complete();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final (lead, accent) = s.onboardingTitle;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _night,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Warm dark backdrop for while the video loads (or never plays).
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF3A2718), Color(0xFF1C160F), _night],
                ),
              ),
            ),
            const OnboardingVideo(),
            // Shade at the top for the logo, and a deep fade at the bottom
            // so the words and buttons read on any frame.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.2, 0.42, 0.7, 1],
                  colors: [
                    Color(0x99000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xD90D110A),
                    _night,
                  ],
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.x6l,
                  AppSpace.lg,
                  AppSpace.x6l,
                  bottom + AppSpace.x2l,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FadeSlideIn(offset: Offset(0, -12), child: _TopBar()),
                    const Spacer(),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 150),
                      child: _Tag(s.onboardingTag),
                    ),
                    const SizedBox(height: AppSpace.x3l),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 250),
                      child: Semantics(
                        header: true,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: '$lead\n'),
                              TextSpan(
                                text: accent,
                                style: TextStyle(
                                  color: AppPalette.dark.greenSoft,
                                ),
                              ),
                            ],
                          ),
                          style: display(40, color: Colors.white, height: 1.05),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.x3l),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 350),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Text(
                          s.onboardingBody,
                          style: TextStyle(
                            fontSize: AppFont.titleMd,
                            height: 1.5,
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.x8l),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 450),
                      offset: const Offset(0, 36),
                      child: _PhoneButton(onTap: () => _phone(context)),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 530),
                      offset: const Offset(0, 36),
                      child: _GuestButton(
                        onTap: ref.read(onboardedProvider.notifier).complete,
                      ),
                    ),
                    const SizedBox(height: AppSpace.x3l),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 650),
                      offset: Offset.zero,
                      child: const _Terms(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A frosted pill over the video.
class _Glass extends StatelessWidget {
  const _Glass({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(999),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: child,
      ),
    ),
  );
}

class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    return Row(
      children: [
        BrandLogo.badge(size: 38),
        const SizedBox(width: AppSpace.md),
        Text('Robusta', style: display(AppFont.h2, color: Colors.white)),
        const Spacer(),
        PopupMenuButton<AppLang>(
          tooltip: '',
          position: PopupMenuPosition.under,
          offset: const Offset(0, 8),
          color: const Color(0xFF1E231A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onSelected: ref.read(languageProvider.notifier).set,
          itemBuilder: (_) => [
            for (final l in AppLang.values)
              PopupMenuItem(
                value: l,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.nativeName,
                        style: sans(
                          fontSize: AppFont.title,
                          fontWeight: l == lang
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (l == lang)
                      Icon(
                        AppIcons.check,
                        size: 18,
                        color: AppPalette.dark.greenSoft,
                      ),
                  ],
                ),
              ),
          ],
          child: _Glass(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x2l,
                AppSpace.md,
                AppSpace.x3l,
                AppSpace.md,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(AppIcons.language, size: 18, color: Colors.white),
                  const SizedBox(width: AppSpace.sm),
                  Text(
                    lang.code.toUpperCase(),
                    style: sans(
                      fontSize: AppFont.title,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A small frosted label above the headline, with a glowing dot.
class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final green = AppPalette.dark.greenSoft;
    return _Glass(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.xl,
          vertical: AppSpace.sm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: green,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: green.withValues(alpha: 0.8), blurRadius: 8),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Text(
              text,
              style: sans(
                fontSize: AppFont.bodyMd,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The main way in: a light-green pill with the phone mark on the left.
class _PhoneButton extends StatelessWidget {
  const _PhoneButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF1D2216);
    final fill = AppPalette.dark.greenSoft;
    return Semantics(
      button: true,
      child: Pressable(
        scale: 0.97,
        onTap: onTap,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: fill.withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  color: ink,
                  shape: BoxShape.circle,
                ),
                child: Icon(AppIcons.phone, color: fill, size: 22),
              ),
              const SizedBox(width: AppSpace.x2l),
              Expanded(
                child: Text(
                  context.s.continueWithPhone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sans(
                    fontSize: AppFont.titleLg,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ),
              const Icon(AppIcons.next, color: ink, size: 22),
              const SizedBox(width: AppSpace.x2l),
            ],
          ),
        ),
      ),
    );
  }
}

/// The other way in: browse and order as a guest, no account.
class _GuestButton extends StatelessWidget {
  const _GuestButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Pressable(
      scale: 0.97,
      onTap: onTap,
      child: _Glass(
        child: SizedBox(
          height: 54,
          width: double.infinity,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.x3l),
              child: Text(
                context.s.continueAsGuest,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sans(
                  fontSize: AppFont.title,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Terms extends StatelessWidget {
  const _Terms();

  @override
  Widget build(BuildContext context) {
    final (pre, terms, mid, privacy, post) = context.s.continueTerms;
    final strong = TextStyle(
      color: Colors.white.withValues(alpha: 0.85),
      fontWeight: FontWeight.w600,
    );
    return SizedBox(
      width: double.infinity,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: pre),
            TextSpan(
              text: terms,
              style: strong,
              recognizer: TapGestureRecognizer()
                ..onTap = () => openLink(
                  context,
                  SupportInfo.termsUrlFor(context.lang.code),
                ),
            ),
            TextSpan(text: mid),
            TextSpan(
              text: privacy,
              style: strong,
              recognizer: TapGestureRecognizer()
                ..onTap = () => openLink(
                  context,
                  SupportInfo.privacyUrlFor(context.lang.code),
                ),
            ),
            TextSpan(text: post),
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: AppFont.body,
          height: 1.5,
          color: Colors.white.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
