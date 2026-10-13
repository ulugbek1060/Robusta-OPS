import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n/app_lang.dart';
import 'app_state.dart';

/// The language the user picked, remembered on the device. Until they pick one it
/// follows the phone when that is Uzbek or Russian, and is English otherwise.
///
/// The API client reads it for `Accept-Language` on every request, and the push
/// controller sends it again with this device's token when it changes.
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
