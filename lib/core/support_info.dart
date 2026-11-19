/// Where the Help sheet's rows lead.
abstract final class SupportInfo {
  /// Shown under "Report a problem", and opened as a new email.
  static const String email = 'robustauz@gmail.com';

  /// Terms of use page (robusta-web/client/src/pages/legal/terms.ts).
  static const String termsUrl = 'https://robusta.uz/terms-of-use';

  /// [termsUrl] opened in the app's language rather than the browser's.
  static String termsUrlFor(String langCode) => '$termsUrl?lang=$langCode';

  /// Privacy policy page (robusta-web/client/src/pages/legal/privacy.ts).
  static const String privacyUrl = 'https://robusta.uz/privacy-policy';

  /// [privacyUrl] opened in the app's language rather than the browser's.
  static String privacyUrlFor(String langCode) => '$privacyUrl?lang=$langCode';
}
