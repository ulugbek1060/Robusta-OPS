import 'package:flutter/widgets.dart';

/// Every icon the app shows, named for what it means rather than for the
/// pack it comes from: change the pack here and nowhere else.
///
/// The pack is Phosphor (https://phosphoricons.com), drawn from the fonts the
/// `phosphor_flutter` package ships. Its own Dart classes extend `IconData`,
/// which Flutter has since made final, so they no longer compile; the icons
/// are declared here instead, with the package's code points.
///
/// Weights: `regular` outlines for idle states, `fill` for selected or
/// status icons, `bold` for small glyphs on buttons (+, −, ✓, ✕, →).
/// More icons: phosphoricons.com, then the code point from the package's
/// `lib/src/phosphor_icons_<weight>.dart`.
abstract final class AppIcons {
  // ---- Navigation and tabs ---------------------------------------------------

  /// Home tab.
  static const IconData home = IconData(
    0xe2c2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );
  static const IconData homeActive = IconData(
    0xe2c2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Cart tab, quick-add hint.
  static const IconData cart = IconData(
    0xe418,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );
  static const IconData cartActive = IconData(
    0xe418,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Saved tab, favourite off.
  static const IconData saved = IconData(
    0xe2a8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// favourite on.
  static const IconData savedActive = IconData(
    0xe2a8,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Profile tab.
  static const IconData profile = IconData(
    0xe4c2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );
  static const IconData profileActive = IconData(
    0xe4c2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Back, in round buttons.
  static const IconData back = IconData(
    0xe138,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Back, in app bars.
  static const IconData backArrow = IconData(
    0xe058,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Row chevrons.
  static const IconData forward = IconData(
    0xe13a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Swipe knob, onboarding.
  static const IconData next = IconData(
    0xe06c,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_flutter',
  );

  // ---- Coffee shop -----------------------------------------------------------

  /// Home header button.
  static const IconData coffee = IconData(
    0xe1c2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );
  static const IconData coffeeOutline = IconData(
    0xe1c2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Order being made.
  static const IconData preparing = IconData(
    0xe1c2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );
  static const IconData bean = IconData(
    0xe1c0,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Pickup store.
  static const IconData branch = IconData(
    0xe470,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Branch tile.
  static const IconData branchActive = IconData(
    0xe470,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Address.
  static const IconData location = IconData(
    0xe316,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Prep time.
  static const IconData prepTime = IconData(
    0xe492,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Waiting for the café.
  static const IconData waiting = IconData(
    0xe2b8,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Caffeine.
  static const IconData caffeine = IconData(
    0xe2de,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Calories.
  static const IconData calories = IconData(
    0xe242,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Ready / success.
  static const IconData ready = IconData(
    0xe184,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  // ---- Actions ---------------------------------------------------------------

  /// + buttons.
  static const IconData add = IconData(
    0xe3d4,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_flutter',
  );

  /// Stepper minus.
  static const IconData remove = IconData(
    0xe32a,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_flutter',
  );

  /// Ticks.
  static const IconData check = IconData(
    0xe182,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_flutter',
  );

  /// Close.
  static const IconData close = IconData(
    0xe4f6,
    fontFamily: 'PhosphorBold',
    fontPackage: 'phosphor_flutter',
  );

  /// Bin.
  static const IconData delete = IconData(
    0xe4a6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Note for the barista.
  static const IconData note = IconData(
    0xe34c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Usual off.
  static const IconData bookmark = IconData(
    0xe0ea,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Usual on.
  static const IconData bookmarkActive = IconData(
    0xe0ea,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Search.
  static const IconData search = IconData(
    0xe30c,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Filters.
  static const IconData filter = IconData(
    0xe434,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Date picker.
  static const IconData calendar = IconData(
    0xe10a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  // ---- Account and settings --------------------------------------------------

  /// Notifications.
  static const IconData notifications = IconData(
    0xe0ce,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Payment method.
  static const IconData payment = IconData(
    0xe68a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Language.
  static const IconData language = IconData(
    0xe4a2,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Order history.
  static const IconData orders = IconData(
    0xe3ec,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Help.
  static const IconData help = IconData(
    0xe3e8,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// FAQ.
  static const IconData faq = IconData(
    0xe2ce,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Something is wrong in the app.
  static const IconData appProblem = IconData(
    0xe5d4,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Email.
  static const IconData mail = IconData(
    0xe218,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Terms.
  static const IconData terms = IconData(
    0xe23a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Privacy.
  static const IconData privacy = IconData(
    0xe308,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  /// Sign out.
  static const IconData signOut = IconData(
    0xe42a,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );

  // ---- Status ----------------------------------------------------------------

  /// Info message.
  static const IconData info = IconData(
    0xe2ce,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Success message.
  static const IconData success = IconData(
    0xe184,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Error message.
  static const IconData warning = IconData(
    0xe4e2,
    fontFamily: 'PhosphorFill',
    fontPackage: 'phosphor_flutter',
  );

  /// Network error.
  static const IconData offline = IconData(
    0xe1b6,
    fontFamily: 'PhosphorRegular',
    fontPackage: 'phosphor_flutter',
  );
}
