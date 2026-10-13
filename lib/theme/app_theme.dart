import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette and type from the "Organic" Coffee app design.
abstract final class AppColors {
  static const cream = Color(0xFFF1EAD8);
  static const card = Color(0xFFF8F4EB);
  static const forest = Color(0xFF1F4A33);
  static const green = Color(0xFF2F6F4E);
  static const sage = Color(0xFFDFEBCB);
  static const terracotta = Color(0xFFC97B4A);
  static const ink = Color(0xFF26261F);
  static const muted = Color(0xFF7B7565);
  static const line = Color(0xFFE2D9C3);
  static const tan = Color(0xFFD9C6A5);
  static const bean = Color(0xFFBC8A5A);

  /// Rotating pastel washes behind a drink photo on the home screen's
  /// hero and grid cards, cycled by position.
  static const cardTints = [
    Color(0xFFDFEBCB), // sage
    Color(0xFFF0E2C9), // warm tan
    Color(0xFFE7DCC9), // taupe
    Color(0xFFE7E7D6), // soft moss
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
        secondary: AppColors.terracotta,
        error: const Color(0xFFB3402A),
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
    splashFactory: InkRipple.splashFactory,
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
      actionTextColor: AppColors.sage,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: display(22),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.cream,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
  );
}
