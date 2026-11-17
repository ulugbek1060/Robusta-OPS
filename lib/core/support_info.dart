/// Where the Help sheet's rows lead. Fill these in; a row whose value is
/// `null` stays visible but says it is not available yet.
abstract final class SupportInfo {
  /// Shown under "Report a problem", and opened as a new email.
  static const String email = 'robustauz@gmail.com';

  /// Frequently asked questions page.
  static const String? faqUrl = null;

  /// "Something's wrong in the app": a chat or form, e.g. a Telegram link.
  static const String? appProblemUrl = null;

  /// Terms of use page (robusta-web/client/src/pages/legal/terms.ts).
  static const String termsUrl = 'https://robusta.uz/terms-of-use';

  /// [termsUrl] opened in the app's language rather than the browser's.
  static String termsUrlFor(String langCode) => '$termsUrl?lang=$langCode';

  /// Privacy policy page (robusta-web/client/src/pages/legal/privacy.ts).
  static const String privacyUrl = 'https://robusta.uz/privacy-policy';

  /// [privacyUrl] opened in the app's language rather than the browser's.
  static String privacyUrlFor(String langCode) => '$privacyUrl?lang=$langCode';

  /// Yandex Maps terms of use. Linking them in the app is a condition of
  /// MapKit's free tier (docs/mobile-map-section.md).
  static const String mapTermsUrl = 'https://yandex.ru/legal/maps_termsofuse/';
}
