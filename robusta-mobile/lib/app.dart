import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/app_lang.dart';
import 'features/auth/profile_setup_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/main_shell.dart';
import 'features/splash/splash_screen.dart';
import 'state/app_state.dart';
import 'state/language_state.dart';
import 'state/push_state.dart';
import 'state/session.dart';
import 'state/theme_state.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

class RobustaApp extends ConsumerWidget {
  const RobustaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    final brightness = switch (ref.watch(themeModeProvider)) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    // Widgets read AppColors directly, so the palette is set before anything
    // below builds; PaletteRebuild then repaints even const subtrees.
    AppColors.current = brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final theme = buildTheme();
    return MaterialApp(
      title: 'Robusta',
      debugShowCheckedModeBanner: false,
      theme: theme,
      // No animated cross-fade: AppColors switches in one frame, so the
      // theme does too.
      themeAnimationDuration: Duration.zero,
      // Flutter's own texts (date picker, text selection menu) follow the same
      // language; it ships Uzbek and Russian for them.
      locale: Locale(lang.code),
      supportedLocales: [for (final l in AppLang.values) Locale(l.code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Above the navigator, so every route — dialogs and sheets too — sees a switch.
      builder: (_, child) => PaletteRebuild(
        brightness: brightness,
        // Status bar icons for screens without an app bar.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: LanguageScope(lang: lang, child: child!),
        ),
      ),
      home: const AppGate(),
    );
  }
}

/// Chooses the screen from the session: the "Recommended app flow" in docs/mobile-api.md.
class AppGate extends ConsumerStatefulWidget {
  const AppGate({super.key});

  @override
  ConsumerState<AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<AppGate> {
  Object? _error;

  /// The launch animation plays once, start to finish, even when the session
  /// is ready sooner; after that a reboot (sign-out) shows the plain logo.
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_boot);
    // Independent of the session: guests get "order ready" pushes too, and the
    // controller waits for a bearer token by itself. Nothing here can block or
    // fail the bootstrap above.
    ref.read(pushProvider.notifier).start();
  }

  Future<void> _boot() async {
    setState(() => _error = null);
    try {
      await ref.read(sessionProvider.notifier).bootstrap();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Signing out, or a 401 mid-session, must also close any screen pushed on top of the gate,
    // and fall back to a fresh guest token: the token is gone, so the status is `unknown` again.
    ref.listen(sessionProvider.select((s) => s.status), (prev, next) {
      if (next == SessionStatus.unknown || next == SessionStatus.needsProfile) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
      if (next == SessionStatus.unknown) _boot();
    });

    final status = ref.watch(sessionProvider.select((s) => s.status));
    final onboarded = ref.watch(onboardedProvider);

    final Widget screen = switch (status) {
      SessionStatus.unknown when !_splashDone || _error == null =>
        _splashDone
            // The splash's last frame, so a reboot reads as one screen.
            ? const SplashScreen.still()
            : SplashScreen(
                onFinished: () => setState(() => _splashDone = true),
              ),
      SessionStatus.unknown => Scaffold(
        body: ErrorRetry(error: _error!, onRetry: _boot),
      ),
      _ when !_splashDone => SplashScreen(
        onFinished: () => setState(() => _splashDone = true),
      ),
      SessionStatus.guest =>
        onboarded ? const MainShell() : const OnboardingScreen(),
      SessionStatus.needsProfile => const ProfileSetupScreen(),
      SessionStatus.signedIn => const MainShell(),
    };

    // The splash hands over with a fade and a gentle zoom.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 1.04, end: 1.0).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(screen is SplashScreen ? 'splash' : status),
        child: screen,
      ),
    );
  }
}
