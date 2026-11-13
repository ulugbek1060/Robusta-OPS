import 'package:flutter/material.dart';

import '../core/i18n/strings.dart';
import '../core/api/api_config.dart';
import '../core/api/api_exception.dart';
import '../core/i18n/app_lang.dart';
import '../data/models/menu.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Text shown for a failed call: the server's message, or a rate-limit hint.
String errorText(Object e, S s) {
  if (e is ApiException) {
    if (e.isRateLimited && e.retryAfterSec != null) {
      return s.tooManyAttempts(e.retryAfterSec!);
    }
    // Already in the app's language: the server reads `Accept-Language`, and the
    // client writes its own network message from the same setting.
    return e.message;
  }
  return s.genericError;
}

void showMessage(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ),
  );
}

enum PillStyle { filled, outline, cream }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.style = PillStyle.filled,
    this.height = 56,
    this.fontSize = 17,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final PillStyle style;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = switch (style) {
      PillStyle.filled => (AppColors.green, Colors.white, BorderSide.none),
      PillStyle.cream => (Colors.white, AppColors.green, BorderSide.none),
      PillStyle.outline => (
        Colors.transparent,
        AppColors.green,
        const BorderSide(color: AppColors.green, width: 1.5),
      ),
    };
    final enabled = onPressed != null && !loading;
    return Pressable(
      scale: enabled ? 0.97 : 1,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: FilledButton(
          onPressed: enabled ? onPressed : null,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: style == PillStyle.outline
                ? Colors.transparent
                : AppColors.green.withValues(alpha: 0.35),
            disabledForegroundColor: fg.withValues(alpha: 0.6),
            elevation: 0,
            shadowColor: Colors.transparent,
            side: side,
            shape: const StadiumBorder(),
            textStyle: sans(fontSize: fontSize, fontWeight: FontWeight.w700),
          ),
          child: AnimatedSwitcher(
            duration: Motion.fast,
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: a, child: c),
            ),
            child: loading
                ? SizedBox(
                    key: const ValueKey('loading'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: fg,
                    ),
                  )
                : Text(label, key: ValueKey(label)),
          ),
        ),
      ),
    );
  }
}

/// The Robusta logo, from the small copies in assets/images/.
enum BrandLogo {
  /// Round green badge with the mark, "ROBUSTA" and "CUP OF COFFEE".
  full('assets/images/logo.png'),

  /// Round green badge with the mark only.
  badge('assets/images/logo-badge.png'),

  /// The mark alone, in white: for green backgrounds, or tinted with a colour.
  mark('assets/images/logo-icon-white.png');

  const BrandLogo(this.asset);

  final String asset;

  Widget call({required double size, Color? color, String? label}) =>
      Image.asset(
        asset,
        width: size,
        height: size,
        color: color,
        semanticLabel: label ?? 'Robusta',
        gaplessPlayback: true,
      );
}

/// The design's coffee bean: a cream ring around a warm gradient disc.
class BeanDot extends StatelessWidget {
  const BeanDot({super.key, this.size = 40, this.tone = AppColors.bean});

  final double size;
  final Color tone;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.06),
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.4, -0.4),
          colors: [Color.lerp(tone, Colors.white, 0.35)!, tone],
        ),
      ),
    ),
  );
}

/// Menu photo, or the design's tinted tile with a bean when there is none.
class CoffeeThumb extends StatelessWidget {
  const CoffeeThumb({
    super.key,
    required this.imageUrl,
    this.category,
    this.size,
    this.radius = 18,
    this.fit = BoxFit.contain,
  });

  final String? imageUrl;
  final MenuCategory? category;
  final double? size;
  final double radius;

  /// `contain` for the menu's square cut-outs; `cover` fills a tile edge to
  /// edge, which also suits ordinary photos.
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final green = category == MenuCategory.tea;
    final tint = green ? const Color(0xFFD7E4C4) : AppColors.tan;
    final tone = green ? const Color(0xFF9DB57F) : AppColors.bean;
    final url = ApiConfig.resolveImage(imageUrl);

    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint.withValues(alpha: 0.55), tint],
        ),
      ),
      child: Center(
        child: BeanDot(size: (size ?? 120) * 0.42, tone: tone),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: url == null
            ? fallback
            // Menu photos are square cut-outs on a transparent background, so
            // the whole drink is shown; `cover` would crop it to the box.
            : Image.network(
                url,
                fit: fit,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (_, child, p) => p == null ? child : fallback,
              ),
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.qty,
    required this.onMinus,
    required this.onPlus,
    this.compact = false,
  });

  final int qty;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final d = compact ? 30.0 : 36.0;
    Widget btn(IconData i, VoidCallback? f) => SizedBox(
      width: d,
      height: d,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: f,
          child: Icon(
            i,
            size: 18,
            color: f == null ? AppColors.muted : AppColors.green,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove, onMinus),
          SizedBox(
            width: compact ? 30 : 38,
            child: AnimatedSwitcher(
              duration: Motion.fast,
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(a),
                  child: c,
                ),
              ),
              child: Text(
                '$qty',
                key: ValueKey(qty),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: AppColors.forest,
                ),
              ),
            ),
          ),
          btn(Icons.add, onPlus),
        ],
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FadeSlideIn(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 40,
              color: AppColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              errorText(error, context.s),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 15),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 160,
              child: PillButton(
                label: context.s.tryAgain,
                onPressed: onRetry,
                style: PillStyle.outline,
                height: 46,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// White-on-tint circle button used on the detail hero (back, favourite).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = AppColors.forest,
    this.size = 44,
    this.iconSize = 22,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.9,
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
      shadowColor: AppColors.forest.withValues(alpha: 0.2),
      elevation: 1.5,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: AnimatedSwitcher(
            duration: Motion.fast,
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(
              icon,
              key: ValueKey(icon),
              size: iconSize,
              color: color,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The design's title style for screen headers.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => FadeSlideIn(
    offset: const Offset(0, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(32)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: const TextStyle(color: AppColors.muted, fontSize: 15),
          ),
        ],
      ],
    ),
  );
}

String menuSubtitle(MenuItem i, AppLang lang) {
  final parts = [
    if (i.origin?.isNotEmpty ?? false) i.origin!,
    if (i.roast?.isNotEmpty ?? false) roastLabel(i.roast!, lang),
  ];
  if (parts.isNotEmpty) return parts.join(' · ');
  if (i.description.isNotEmpty) return i.description;
  return i.category?.labelIn(lang) ?? '';
}
