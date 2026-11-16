import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/motion.dart';

import 'tokens.dart';

export 'tokens.dart';

/// Palette: white is the primary surface, green the accent.
/// Names are kept from the earlier palette so every screen picks the new
/// colours up: `cream` is the page (white), `card` a soft green-grey surface.
abstract final class AppColors {
  static const cream = Color(0xFFFFFFFF);
  static const card = Color(0xFFF5F7F0);
  static const forest = Color(0xFF2C3E1B);
  static const green = Color(0xFF4D692F);

  /// The light end of the brand green's gradient (app icon, splash badge).
  static const greenLight = Color(0xFF6B8B44);
  static const sage = Color(0xFFECF1E2);
  static const terracotta = Color(0xFFE0603F);
  static const ink = Color(0xFF1D2216);
  static const muted = Color(0xFF737A69);
  static const line = Color(0xFFE5EADC);
  static const tan = Color(0xFFE9EEDF);
  static const bean = Color(0xFFA8825D);

  /// Rotating light-green washes behind a drink photo on the home screen's
  /// hero and grid cards, cycled by position.
  static const cardTints = [
    Color(0xFFEBF0DF), // soft olive
    Color(0xFFF3F5EE), // cloud
    Color(0xFFE3EAD3), // fresh leaf
    Color(0xFFEEF2E6), // pale sage
  ];
}

/// Onest, the app's one typeface: Latin and Cyrillic drawn as one family,
/// so Uzbek, Russian and English text all look the same.
TextStyle sans({
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  Color? color,
}) => GoogleFonts.onest(
  fontSize: fontSize,
  fontWeight: fontWeight,
  letterSpacing: letterSpacing,
  color: color,
);

/// Onest, extra bold and slightly tightened: headings, prices and the
/// wordmark.
TextStyle display(
  double size, {
  Color color = AppColors.forest,
  double? height,
}) => GoogleFonts.onest(
  fontSize: size,
  fontWeight: FontWeight.w800,
  color: color,
  height: height ?? 1.15,
  letterSpacing: -0.02 * size,
);

/// Small caps label above form fields and sections ("EMAIL", "SIZE").
TextStyle overline({Color color = AppColors.muted}) => sans(
  fontSize: AppFont.small,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.1,
  color: color,
);

TextTheme _textTheme() => GoogleFonts.onestTextTheme();

ThemeData buildTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.green,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.green,
        onPrimary: Colors.white,
        surface: AppColors.cream,
        onSurface: AppColors.ink,
        secondary: AppColors.green,
        onSecondary: Colors.white,
        surfaceTint: Colors.transparent,
        error: const Color(0xFFC6402A),
      );

  final text = _textTheme().apply(
    bodyColor: AppColors.ink,
    displayColor: AppColors.ink,
  );

  const pill = StadiumBorder();

  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(999),
    borderSide: BorderSide(color: c, width: w),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.cream,
    textTheme: text,
    splashFactory: InkSparkle.splashFactory,
    pageTransitionsTheme: appPageTransitions,
    // Icons that set no size of their own.
    iconTheme: const IconThemeData(size: AppIcon.lg),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.forest,
      centerTitle: false,
      titleTextStyle: display(AppFont.h2),
      systemOverlayStyle: SystemUiOverlayStyle.dark,
    ),
    // Buttons, chips and the nav bar: the same defaults as robusta-mobile-admin.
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
        foregroundColor: AppColors.forest,
        side: const BorderSide(color: AppColors.line),
        textStyle: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: pill,
        foregroundColor: AppColors.green,
        textStyle: sans(fontSize: AppFont.bodyLg, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: pill,
      side: const BorderSide(color: AppColors.line),
      backgroundColor: AppColors.cream,
      selectedColor: AppColors.sage,
      labelStyle: sans(fontSize: AppFont.bodyMd, color: AppColors.ink),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.cream,
      indicatorColor: AppColors.sage,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.all(
        sans(fontSize: AppFont.small, fontWeight: FontWeight.w600),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.green,
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x4l,
        vertical: AppSpace.x3l,
      ),
      hintStyle: text.bodyLarge?.copyWith(
        color: AppColors.muted.withValues(alpha: 0.7),
      ),
      border: field(AppColors.line),
      enabledBorder: field(AppColors.line),
      focusedBorder: field(AppColors.green, 1.5),
      errorBorder: field(scheme.error),
      focusedErrorBorder: field(scheme.error, 1.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.forest,
      contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.cream),
      actionTextColor: Color(0xFFC5D9A0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(
        AppSpace.x2l,
        0,
        AppSpace.x2l,
        96,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: display(AppFont.h3),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.line,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
  );
}
