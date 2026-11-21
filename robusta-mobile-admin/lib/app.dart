import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/i18n/strings.dart';
import 'features/auth/login_screen.dart';
import 'features/shell/admin_shell.dart';
import 'state/providers.dart';
import 'state/session.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    return MaterialApp(
      title: 'Robusta Admin',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      locale: Locale(lang.code),
      supportedLocales: [for (final l in AppLang.values) Locale(l.code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Above the navigator, so dialogs and sheets see a language switch too.
      builder: (_, child) => LanguageScope(lang: lang, child: child!),
      home: const AppGate(),
    );
  }
}

/// Sign-in screen or the branch panel, from the session.
class AppGate extends ConsumerStatefulWidget {
  const AppGate({super.key});

  @override
  ConsumerState<AppGate> createState() => _AppGateState();
}

class _AppGateState extends ConsumerState<AppGate> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_boot);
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
    // Signing out (or a 401 mid-shift) also closes anything pushed on top.
    ref.listen(sessionProvider.select((s) => s.status), (_, next) {
      if (next == SessionStatus.signedOut) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });

    final status = ref.watch(sessionProvider.select((s) => s.status));
    final Widget screen = switch (status) {
      SessionStatus.checking when _error != null => Scaffold(
        body: ErrorRetry(error: _error!, onRetry: _boot),
      ),
      SessionStatus.checking => const Scaffold(
        body: Center(child: BrandBadge(size: 72)),
      ),
      SessionStatus.signedOut => const LoginScreen(),
      SessionStatus.signedIn => const AdminShell(),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(key: ValueKey(status), child: screen),
    );
  }
}
