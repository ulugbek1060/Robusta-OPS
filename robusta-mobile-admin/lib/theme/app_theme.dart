import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

export 'tokens.dart';

/// The app's colours, in a light and a dark version. Screens read them with
/// `context.colors`, so a theme switch recolours everything.
///
/// The light one is the customer app's palette (robusta-mobile), so the two
/// apps read as one brand: white pages, green accent. The dark one keeps the
/// same roles on deep green-black, with the accents lifted for contrast.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.card,
    required this.forest,
    required this.green,
    required this.onGreen,
    required this.sage,
    required this.terracotta,
    required this.danger,
    required this.onDanger,
    required this.ink,
    required this.muted,
    required this.line,
    required this.amber,
    required this.amberWash,
    required this.dangerWash,
    required this.snack,
    required this.onSnack,
  });

  /// The page behind everything.
  final Color page;

  /// Panels and fields: a step off the page.
  final Color card;

  /// Headings and strong icons.
  final Color forest;

  /// The accent: buttons, switches, the Ready lane.
  final Color green;

  /// Text and icons on [green].
  final Color onGreen;

  /// Soft accent wash: selected chips, tags, avatars.
  final Color sage;
  final Color terracotta;
  final Color danger;
  final Color onDanger;

  /// Body text.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Dividers and outlines.
  final Color line;

  /// Pending orders: text, and the wash behind it.
  final Color amber;
  final Color amberWash;
  final Color dangerWash;

  /// Snack bars stand out from the page in both themes.
  final Color snack;
  final Color onSnack;

  static const light = AppColors(
    page: Color(0xFFFFFFFF),
    card: Color(0xFFF5F7F0),
    forest: Color(0xFF2C3E1B),
    green: Color(0xFF4D692F),
    onGreen: Color(0xFFFFFFFF),
    sage: Color(0xFFECF1E2),
    terracotta: Color(0xFFE0603F),
    danger: Color(0xFFC6402A),
    onDanger: Color(0xFFFFFFFF),
    ink: Color(0xFF1D2216),
    muted: Color(0xFF737A69),
    line: Color(0xFFE5EADC),
    amber: Color(0xFFB7791F),
    amberWash: Color(0xFFFBF1DE),
    dangerWash: Color(0xFFFBE7E2),
    snack: Color(0xFF2C3E1B),
    onSnack: Color(0xFFFFFFFF),
  );

  static const dark = AppColors(
    page: Color(0xFF111410),
    card: Color(0xFF1B2018),
    forest: Color(0xFFD4E3BC),
    green: Color(0xFF8AB05E),
    onGreen: Color(0xFF10170A),
    sage: Color(0xFF263020),
    terracotta: Color(0xFFF08A68),
    danger: Color(0xFFEF7B65),
    onDanger: Color(0xFF1E0B07),
    ink: Color(0xFFE6EADF),
    muted: Color(0xFF9CA394),
    line: Color(0xFF2C3428),
    amber: Color(0xFFE8B05A),
    amberWash: Color(0xFF33281A),
    dangerWash: Color(0xFF3A1E18),
    snack: Color(0xFFDDE7CF),
    onSnack: Color(0xFF111410),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      page: l(page, other.page),
      card: l(card, other.card),
      forest: l(forest, other.forest),
      green: l(green, other.green),
      onGreen: l(onGreen, other.onGreen),
      sage: l(sage, other.sage),
      terracotta: l(terracotta, other.terracotta),
      danger: l(danger, other.danger),
      onDanger: l(onDanger, other.onDanger),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      line: l(line, other.line),
      amber: l(amber, other.amber),
      amberWash: l(amberWash, other.amberWash),
      dangerWash: l(dangerWash, other.dangerWash),
      snack: l(snack, other.snack),
      onSnack: l(onSnack, other.onSnack),
    );
  }
}

extension AppColorsContext on BuildContext {
  /// The palette of the theme in effect (light or dark).
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

TextStyle sans({
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  Color? color,
  double? height,
}) => GoogleFonts.onest(
  fontSize: fontSize,
  fontWeight: fontWeight,
  letterSpacing: letterSpacing,
  color: color,
  height: height,
);

/// Headings, prices, ticket numbers. Without a [color] it takes the text
/// colour around it, so it follows the theme.
TextStyle display(double size, {Color? color}) => GoogleFonts.onest(
  fontSize: size,
  fontWeight: FontWeight.w800,
  color: color,
  height: 1.15,
  letterSpacing: -0.02 * size,
);

/// Small caps label above sections ("ITEMS", "CONTACT").
TextStyle overline(BuildContext context, {Color? color}) => sans(
  fontSize: AppFont.small,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.1,
  color: color ?? context.colors.muted,
);

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;
  final scheme =
      ColorScheme.fromSeed(seedColor: c.green, brightness: brightness).copyWith(
        primary: c.green,
        onPrimary: c.onGreen,
        surface: c.page,
        onSurface: c.ink,
        secondary: c.green,
        onSecondary: c.onGreen,
        surfaceTint: Colors.transparent,
        error: c.danger,
      );

  final text = GoogleFonts.onestTextTheme().apply(
    bodyColor: c.ink,
    displayColor: c.ink,
  );

  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: c, width: w),
  );

  final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(999));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    extensions: [c],
    colorScheme: scheme,
    scaffoldBackgroundColor: c.page,
    textTheme: text,
    iconTheme: const IconThemeData(size: AppIcon.lg),
    appBarTheme: AppBarTheme(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      foregroundColor: c.forest,
      centerTitle: false,
      titleTextStyle: display(AppFont.h2, color: c.forest),
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.green),
    dividerTheme: DividerThemeData(color: c.line, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.card,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x3l,
        vertical: AppSpace.x2l,
      ),
      hintStyle: text.bodyLarge?.copyWith(
        color: c.muted.withValues(alpha: 0.7),
      ),
      border: field(c.line),
      enabledBorder: field(c.line),
      focusedBorder: field(c.green, 1.5),
      errorBorder: field(scheme.error),
      focusedErrorBorder: field(scheme.error, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, AppSize.buttonSm),
        shape: pill,
        textStyle: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, AppSize.buttonSm),
        shape: pill,
        foregroundColor: c.forest,
        side: BorderSide(color: c.line),
        textStyle: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: pill,
        foregroundColor: c.green,
        textStyle: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: BorderSide(color: c.line),
      backgroundColor: c.page,
      selectedColor: c.sage,
      labelStyle: sans(fontSize: AppFont.bodyMd, color: c.ink),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.page,
      indicatorColor: c.sage,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(
        sans(fontSize: AppFont.small, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.snack,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.onSnack),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: display(AppFont.h3, color: c.forest),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.page,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: c.line,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}
