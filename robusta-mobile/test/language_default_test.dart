import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/i18n/app_lang.dart';
import 'package:robustamobile/state/app_state.dart';
import 'package:robustamobile/state/language_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(sp)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('Russian until the user picks a language', () async {
    final c = await _container({});
    expect(c.read(languageProvider), AppLang.ru);
  });

  test('A picked language is kept', () async {
    final c = await _container({'language': 'uz'});
    expect(c.read(languageProvider), AppLang.uz);
  });
}
