import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api/api_client.dart';
import '../core/api/session_store.dart';
import '../core/i18n/strings.dart';
import '../data/admin_repository.dart';
import 'session.dart';

/// Overridden in `main()` once SharedPreferences has loaded.
final prefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError('prefsProvider must be overridden'),
);

final sessionStoreProvider = Provider<SessionStore>(
  (_) => SecureSessionStore(),
);

/// The language the worker picked, remembered on the device. Until then it
/// follows the phone when that is Uzbek or Russian, and is English otherwise.
class LanguageController extends Notifier<AppLang> {
  static const _key = 'language';

  @override
  AppLang build() =>
      AppLang.parse(ref.read(prefsProvider).getString(_key)) ??
      AppLang.fromLocale(PlatformDispatcher.instance.locale);

  void set(AppLang lang) {
    ref.read(prefsProvider).setString(_key, lang.code);
    state = lang;
  }
}

final languageProvider = NotifierProvider<LanguageController, AppLang>(
  LanguageController.new,
);

/// Light, dark, or the phone's own setting (the default), remembered on the
/// device.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() => ThemeMode.values.firstWhere(
    (m) => m.name == ref.read(prefsProvider).getString(_key),
    orElse: () => ThemeMode.system,
  );

  void set(ThemeMode mode) {
    ref.read(prefsProvider).setString(_key, mode.name);
    state = mode;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// Whether new and waiting orders ring and buzz. On by default: a missed app
/// order is cancelled after two minutes.
class AlertsController extends Notifier<bool> {
  static const _key = 'alerts_on';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? true;

  void toggle() {
    state = !state;
    ref.read(prefsProvider).setBool(_key, state);
  }
}

final alertsOnProvider = NotifierProvider<AlertsController, bool>(
  AlertsController.new,
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    session: ref.watch(sessionStoreProvider),
    language: () => ref.read(languageProvider).code,
    onUnauthorized: () => ref.read(sessionProvider.notifier).expired(),
  );
  client.networkMessage = () => S(ref.read(languageProvider)).networkError;
  return client;
});

final repoProvider = Provider(
  (ref) => AdminRepository(ref.watch(apiClientProvider)),
);
