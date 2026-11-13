import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/motion.dart';

/// Palette: white is the primary surface, green the accent.
/// Names are kept from the earlier palette so every screen picks the new
/// colours up: `cream` is the page (white), `card` a soft green-grey surface.
abstract final class AppColors {
  static const cream = Color(0xFFFFFFFF);
  static const card = Color(0xFFF5F7F0);
  static const forest = Color(0xFF2C3E1B);
  static const green = Color(0xFF4D692F);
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

/// Fraunces and Figtree have no Cyrillic, so Russian text fell back to the
/// phone's own font — far heavier at these weights than the Latin it sits
/// next to. Each style falls back instead to a look-alike that has Cyrillic,
/// loaded at the same weight: Literata for Fraunces, Onest for Figtree.
TextStyle _withCyrillic(
  TextStyle style,
  TextStyle Function({FontWeight? fontWeight}) cyrillic,
) => style.copyWith(
  fontFamilyFallback: [
    ...?style.fontFamilyFallback,
    cyrillic(fontWeight: style.fontWeight).fontFamily!,
  ],
);

TextStyle _literata({FontWeight? fontWeight}) =>
    GoogleFonts.literata(fontWeight: fontWeight);

TextStyle _onest({FontWeight? fontWeight}) =>
    GoogleFonts.onest(fontWeight: fontWeight);

/// Figtree, the body face, with its Cyrillic fallback.
TextStyle sans({
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  Color? color,
}) => _withCyrillic(
  GoogleFonts.figtree(
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    color: color,
  ),
  _onest,
);

/// Fraunces, heavy: headings, prices and the wordmark.
TextStyle display(
  double size, {
  Color color = AppColors.forest,
  double? height,
}) => _withCyrillic(
  GoogleFonts.fraunces(
    fontSize: size,
    fontWeight: FontWeight.w900,
    color: color,
    height: height ?? 1.1,
    letterSpacing: -0.5,
  ),
  _literata,
);

/// Small caps label above form fields and sections ("EMAIL", "SIZE").
TextStyle overline({Color color = AppColors.muted}) => sans(
  fontSize: 12,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.1,
  color: color,
);

TextTheme _textTheme() {
  final t = GoogleFonts.figtreeTextTheme();
  TextStyle? f(TextStyle? s) => s == null ? null : _withCyrillic(s, _onest);
  return t.copyWith(
    displayLarge: f(t.displayLarge),
    displayMedium: f(t.displayMedium),
    displaySmall: f(t.displaySmall),
    headlineLarge: f(t.headlineLarge),
    headlineMedium: f(t.headlineMedium),
    headlineSmall: f(t.headlineSmall),
    titleLarge: f(t.titleLarge),
    titleMedium: f(t.titleMedium),
    titleSmall: f(t.titleSmall),
    bodyLarge: f(t.bodyLarge),
    bodyMedium: f(t.bodyMedium),
    bodySmall: f(t.bodySmall),
    labelLarge: f(t.labelLarge),
    labelMedium: f(t.labelMedium),
    labelSmall: f(t.labelSmall),
  );
}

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

  OutlineInputBorder pill(Color c, [double w = 1]) => OutlineInputBorder(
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
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.forest,
      systemOverlayStyle: SystemUiOverlayStyle.dark,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      hintStyle: text.bodyLarge?.copyWith(
        color: AppColors.muted.withValues(alpha: 0.7),
      ),
      border: pill(AppColors.line),
      enabledBorder: pill(AppColors.line),
      focusedBorder: pill(AppColors.green, 1.5),
      errorBorder: pill(scheme.error),
      focusedErrorBorder: pill(scheme.error, 1.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.forest,
      contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.cream),
      actionTextColor: Color(0xFFC5D9A0),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cream,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: display(22),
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
