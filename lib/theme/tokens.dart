/// The app's size standard: every font size, icon size, gap and component
/// size comes from here, so the whole app can be tuned in one place.
///
/// The scale is deliberately compact (about 10% under Material's defaults):
/// a cafe menu reads better with more on screen.
library;

/// Font sizes, smallest to largest.
abstract final class AppFont {
  /// Badges, tiny labels.
  static const double caption = 10;

  /// Overlines, counters, fine print.
  static const double small = 11;

  /// Secondary text: subtitles, meta lines.
  static const double body = 12;

  /// Default body text.
  static const double bodyMd = 13;

  /// Emphasised body text, chips, list labels.
  static const double bodyLg = 13.5;

  /// Row titles, card titles.
  static const double title = 14.5;

  /// Prominent labels, buttons.
  static const double titleMd = 15.5;

  /// Large labels, item names.
  static const double titleLg = 16.5;

  /// Section headings.
  static const double h3 = 19;

  /// Sub-page headings, prices.
  static const double h2 = 21;

  /// Page headings.
  static const double h1 = 24;

  /// Large page titles.
  static const double display = 28;

  /// Onboarding titles.
  static const double hero = 33;

  /// Oversized numerals in illustrations.
  static const double jumbo = 56;
}

/// Icon sizes, tuned for the Phosphor pack (its glyphs sit a little inside
/// their box, so they run a touch larger than Material's).
abstract final class AppIcon {
  /// Inline with small text: prep time on cards, status in rows.
  static const double xs = 15;

  /// Chips, pills, small buttons.
  static const double sm = 17;

  /// Rows, list icons, chevrons.
  static const double md = 21;

  /// Default: header buttons, bottom nav, the cart's controls.
  static const double lg = 23;

  /// Prominent glyphs: the "+" on drink cards.
  static const double xl = 27;

  /// Empty states and error screens.
  static const double xxl = 46;
}

/// Spacing: padding, margins and gaps.
abstract final class AppSpace {
  static const double hair = 2;
  static const double xxs = 4;
  static const double xs = 5;
  static const double sm = 7;
  static const double md = 9;
  static const double lg = 10;
  static const double xl = 12;
  static const double x2l = 14;
  static const double x3l = 16;

  /// The page's side gutter.
  static const double page = 18;
  static const double x4l = 19;
  static const double x5l = 21;
  static const double x6l = 24;
  static const double x7l = 28;
  static const double x8l = 34;
}

/// Heights and diameters of recurring components.
abstract final class AppSize {
  /// Full-width pill buttons.
  static const double button = 50;

  /// Smaller pill buttons (cards, dialogs).
  static const double buttonSm = 40;

  /// The cart's swipe-to-order track.
  static const double swipe = 58;

  /// Round icon buttons in headers.
  static const double roundButton = 46;

  /// The round "+" on drink cards.
  static const double addButton = 46;

  /// The floating bottom nav bar.
  static const double navBar = 62;

  /// The pinned category chip bar on home.
  static const double chipBar = 60;

  /// Icon circles in settings rows.
  static const double rowIcon = 40;

  /// Minimum height of a settings row.
  static const double row = 64;

  /// Thumbnails in lists (cart lines, branch tile).
  static const double thumb = 54;

  /// The logo on the splash screen.
  static const double splashLogo = 176;
}
