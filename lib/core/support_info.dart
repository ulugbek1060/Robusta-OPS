/// Where the Help sheet's rows lead. Fill these in; a row whose value is
/// `null` stays visible but says it is not available yet.
abstract final class SupportInfo {
  /// Shown under "Report a problem", and opened as a new email.
  static const String? email = null; // e.g. 'support@robusta.uz'

  /// Frequently asked questions page.
  static const String? faqUrl = null;

  /// "Something's wrong in the app": a chat or form, e.g. a Telegram link.
  static const String? appProblemUrl = null;

  /// Terms of use page.
  static const String? termsUrl = null;

  /// Privacy policy page.
  static const String? privacyUrl = null;

  /// Yandex Maps terms of use. Linking them in the app is a condition of
  /// MapKit's free tier (docs/mobile-map-section.md).
  static const String mapTermsUrl = 'https://yandex.ru/legal/maps_termsofuse/';
}
