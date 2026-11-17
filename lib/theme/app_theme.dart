import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/motion.dart';

import 'tokens.dart';

export 'tokens.dart';

/// One set of the app's colours. [AppColors] reads from the active one.
class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.cream,
    required this.surface,
    required this.card,
    required this.forest,
    required this.green,
    required this.greenLight,
    required this.greenSoft,
    required this.sage,
    required this.terracotta,
    required this.ink,
    required this.muted,
    required this.line,
    required this.tan,
    required this.bean,
    required this.cardTints,
  });

  final Brightness brightness;
  final Color cream;
  final Color surface;
  final Color card;
  final Color forest;
  final Color green;
  final Color greenLight;
  final Color greenSoft;
  final Color sage;
  final Color terracotta;
  final Color ink;
  final Color muted;
  final Color line;
  final Color tan;
  final Color bean;
  final List<Color> cardTints;

  static const light = AppPalette(
    brightness: Brightness.light,
    cream: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFF5F7F0),
    forest: Color(0xFF2C3E1B),
    green: Color(0xFF4D692F),
    greenLight: Color(0xFF6B8B44),
    greenSoft: Color(0xFFC5D9A0),
    sage: Color(0xFFECF1E2),
    terracotta: Color(0xFFE0603F),
    ink: Color(0xFF1D2216),
    muted: Color(0xFF737A69),
    line: Color(0xFFE5EADC),
    tan: Color(0xFFE9EEDF),
    bean: Color(0xFFA8825D),
    cardTints: [
      Color(0xFFEBF0DF), // soft olive
      Color(0xFFF3F5EE), // cloud
      Color(0xFFE3EAD3), // fresh leaf
      Color(0xFFEEF2E6), // pale sage
    ],
  );

  /// Deep green-black pages, raised surfaces a step lighter; text and
  /// headings turn pale, the accent green brightens a little to keep its
  /// contrast on the dark page.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    cream: Color(0xFF11140E),
    surface: Color(0xFF1A1E16),
    card: Color(0xFF1E231A),
    forest: Color(0xFFE4ECD6),
    green: Color(0xFF668A3E),
    greenLight: Color(0xFF86AA58),
    greenSoft: Color(0xFFC5D9A0),
    sage: Color(0xFF27311E),
    terracotta: Color(0xFFE8714F),
    ink: Color(0xFFE9EDE3),
    muted: Color(0xFF9BA391),
    line: Color(0xFF2D3426),
    tan: Color(0xFF262C1F),
    bean: Color(0xFFBF9A74),
    cardTints: [
      Color(0xFF1F261A),
      Color(0xFF1B1F17),
      Color(0xFF222B1B),
      Color(0xFF1D231A),
    ],
  );
}

/// Palette: white is the primary surface in light mode, green the accent.
/// `cream` is the page, `surface` raised panels (sheets, cards, pills),
/// `card` a soft green-grey surface.
///
/// The values follow [current], which [RobustaApp] sets from the chosen
/// theme mode before the tree builds; [PaletteRebuild] then rebuilds every
/// widget so even `const` subtrees pick the new colours up.
abstract final class AppColors {
  static AppPalette current = AppPalette.light;

  static bool get isDark => current.brightness == Brightness.dark;

  static Color get cream => current.cream;
  static Color get surface => current.surface;
  static Color get card => current.card;
  static Color get forest => current.forest;
  static Color get green => current.green;

  /// The light end of the brand green's gradient (app icon, splash badge).
  static Color get greenLight => current.greenLight;

  /// Pale green for text and accents on a green or dark-green fill.
  static Color get greenSoft => current.greenSoft;
  static Color get sage => current.sage;
  static Color get terracotta => current.terracotta;
  static Color get ink => current.ink;
  static Color get muted => current.muted;
  static Color get line => current.line;
  static Color get tan => current.tan;
  static Color get bean => current.bean;

  /// Drop shadows: the deep brand green on white, plain black on dark
  /// (where `forest` turns pale).
  static Color get shadow =>
      isDark ? const Color(0xFF000000) : AppPalette.light.forest;

  /// Text and icons on a green fill: white in both modes.
  static const onGreen = Color(0xFFFFFFFF);

  /// Rotating light-green washes behind a drink photo on the home screen's
  /// hero and grid cards, cycled by position.
  static List<Color> get cardTints => current.cardTints;
}

/// A soft pill's colours: [fg] on its pastel [bg] in light mode. On the
/// dark page a pastel would glare, so the pill becomes a translucent wash
/// of [fg] with the text brightened.
(Color, Color) softPair((Color, Color) pair) {
  final (fg, bg) = pair;
  if (!AppColors.isDark) return pair;
  return (
    Color.lerp(fg, const Color(0xFFFFFFFF), 0.35)!,
    fg.withValues(alpha: 0.2),
  );
}

/// Rebuilds every element below it when [brightness] changes, keeping all
/// state: widgets read [AppColors] directly, so const subtrees would
/// otherwise keep the old colours.
class PaletteRebuild extends StatefulWidget {
  const PaletteRebuild({
    super.key,
    required this.brightness,
    required this.child,
  });

  final Brightness brightness;
  final Widget child;

  @override
  State<PaletteRebuild> createState() => _PaletteRebuildState();
}

class _PaletteRebuildState extends State<PaletteRebuild> {
  @override
  void didUpdateWidget(PaletteRebuild old) {
    super.didUpdateWidget(old);
    if (old.brightness != widget.brightness) {
      void rebuild(Element e) {
        e.markNeedsBuild();
        e.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
TextStyle display(double size, {Color? color, double? height}) =>
    GoogleFonts.onest(
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color ?? AppColors.forest,
      height: height ?? 1.15,
      letterSpacing: -0.02 * size,
    );

/// Small caps label above form fields and sections ("EMAIL", "SIZE").
TextStyle overline({Color? color}) => sans(
  fontSize: AppFont.small,
  fontWeight: FontWeight.w600,
  letterSpacing: 1.1,
  color: color ?? AppColors.muted,
);

TextTheme _textTheme() => GoogleFonts.onestTextTheme();

/// The theme for [AppColors.current]; set the palette first.
ThemeData buildTheme() {
  final dark = AppColors.isDark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppPalette.light.green,
        brightness: AppColors.current.brightness,
      ).copyWith(
        primary: AppColors.green,
        onPrimary: Colors.white,
        surface: AppColors.cream,
        onSurface: AppColors.ink,
        onSurfaceVariant: AppColors.muted,
        surfaceContainerHighest: AppColors.card,
        outline: AppColors.line,
        outlineVariant: AppColors.line,
        secondary: AppColors.green,
        onSecondary: Colors.white,
        surfaceTint: Colors.transparent,
        error: dark ? const Color(0xFFEF7A63) : const Color(0xFFC6402A),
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
    brightness: AppColors.current.brightness,
    colorScheme: scheme,
    // Pages sit on AppBackdrop (widgets/app_backdrop.dart), drawn by the page
    // transitions, so scaffolds let it show through.
    scaffoldBackgroundColor: Colors.transparent,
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
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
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
        side: BorderSide(color: AppColors.line),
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
      side: BorderSide(color: AppColors.line),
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
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.green),
    switchTheme: SwitchThemeData(
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dividerTheme: DividerThemeData(color: AppColors.line),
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
      actionTextColor: dark ? AppColors.green : AppColors.greenSoft,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.fromLTRB(
        AppSpace.x2l,
        0,
        AppSpace.x2l,
        96,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      titleTextStyle: display(AppFont.h3),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.line,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
  );
}
