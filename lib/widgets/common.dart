import 'package:flutter/material.dart';

import '../core/i18n/strings.dart';
import '../core/api/api_config.dart';
import '../core/api/api_exception.dart';
import '../core/i18n/app_lang.dart';
import '../data/models/menu.dart';
import '../theme/app_theme.dart';
import 'motion.dart';
import 'logo/robusta_mark.dart';
import '../core/app_icons.dart';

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

/// What a message is about; it sets the snackbar's icon and colour.
enum SnackKind { info, success, error }

/// Shows [text] in the app's snackbar, replacing any one already showing.
void showMessage(
  BuildContext context,
  String text, {
  SnackKind kind = SnackKind.info,
  String? actionLabel,
  VoidCallback? onAction,
}) => showSnack(
  ScaffoldMessenger.of(context),
  text,
  kind: kind,
  actionLabel: actionLabel,
  onAction: onAction,
);

/// [showMessage] for when only the messenger is at hand (after an await, or
/// once the screen that asked has closed).
void showSnack(
  ScaffoldMessengerState messenger,
  String text, {
  SnackKind kind = SnackKind.info,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // The card draws itself; the bar is only a transparent carrier.
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        behavior: SnackBarBehavior.floating,
        persist: false,
        duration: Duration(seconds: actionLabel == null ? 3 : 4),
        content: _SnackCard(
          text: text,
          kind: kind,
          actionLabel: actionLabel,
          onAction: actionLabel == null
              ? null
              : () {
                  messenger.hideCurrentSnackBar();
                  onAction?.call();
                },
        ),
      ),
    );
}

/// The snackbar: a white card with a coloured status icon, the message, and
/// an optional green pill for its action. It rises in with a little bounce.
class _SnackCard extends StatelessWidget {
  const _SnackCard({
    required this.text,
    required this.kind,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final SnackKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (icon, tint, wash) = switch (kind) {
      SnackKind.success => (AppIcons.ready, AppColors.green, AppColors.sage),
      SnackKind.error => (
        AppIcons.warning,
        AppColors.terracotta,
        AppColors.terracotta.withValues(alpha: 0.12),
      ),
      SnackKind.info => (AppIcons.info, AppColors.forest, AppColors.card),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Motion.slow,
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.translate(
        offset: Offset(0, 16 * (1 - v)),
        child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.lg,
          actionLabel == null ? AppSpace.x2l : AppSpace.lg,
          AppSpace.lg,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow.withValues(alpha: 0.14),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: wash, shape: BoxShape.circle),
              child: Icon(icon, size: AppIcon.md, color: tint),
            ),
            const SizedBox(width: AppSpace.lg),
            Expanded(
              child: Text(
                text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: sans(
                  fontSize: AppFont.bodyMd,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(width: AppSpace.md),
              Material(
                color: AppColors.green,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onAction,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x2l,
                      vertical: AppSpace.md,
                    ),
                    child: Text(
                      actionLabel!,
                      style: sans(
                        fontSize: AppFont.body,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum PillStyle { filled, outline, cream }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.style = PillStyle.filled,
    this.height = AppSize.button,
    this.fontSize = AppFont.titleMd,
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
        BorderSide(color: AppColors.green, width: 1.5),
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
  badge('assets/images/logo-badge.png');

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

/// Menu photo, or a tinted tile with the Robusta cup mark while it loads or
/// when there is none.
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
    final url = ApiConfig.resolveImage(imageUrl);
    final fallback = _ThumbPlaceholder(
      tea: category == MenuCategory.tea,
      size: size,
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

/// A product with no photo (or one still loading): a soft tinted tile with
/// the Robusta cup mark, in green tones for tea.
class _ThumbPlaceholder extends StatelessWidget {
  const _ThumbPlaceholder({required this.tea, this.size});

  final bool tea;
  final double? size;

  static Color get _teaTint =>
      AppColors.isDark ? const Color(0xFF2A3520) : const Color(0xFFD7E4C4);
  static const _teaMark = Color(0xFF7E9A5E);

  /// The mark's size as a share of the tile, and its opacity.
  static const _markScale = 0.46;
  static const _markOpacity = 0.42;

  /// Used when the tile has no size and its box is unbounded.
  static const _defaultSide = 120.0;

  @override
  Widget build(BuildContext context) {
    final tint = tea ? _teaTint : AppColors.tan;
    final mark = tea ? _teaMark : AppColors.green;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [tint.withValues(alpha: 0.55), tint],
        ),
      ),
      child: LayoutBuilder(
        builder: (_, box) {
          final fit = box.biggest.shortestSide;
          final side = size ?? (fit.isFinite ? fit : _defaultSide);
          return Center(
            child: RobustaMark(
              size: side * _markScale,
              color: mark.withValues(alpha: _markOpacity),
            ),
          );
        },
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
        color: AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: f,
          child: Icon(
            i,
            size: AppIcon.sm,
            color: f == null ? AppColors.muted : AppColors.green,
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(AppIcons.remove, onMinus),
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
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: AppFont.bodyLg,
                  color: AppColors.forest,
                ),
              ),
            ),
          ),
          btn(AppIcons.add, onPlus),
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
        padding: const EdgeInsets.all(AppSpace.x7l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              error is ApiException && (error as ApiException).isNetwork
                  ? AppIcons.offline
                  : AppIcons.error,
              size: AppIcon.xxl,
              color: AppColors.muted,
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              errorText(error, context.s),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.muted,
                fontSize: AppFont.bodyLg,
              ),
            ),
            const SizedBox(height: AppSpace.x2l),
            SizedBox(
              width: 160,
              child: PillButton(
                label: context.s.tryAgain,
                onPressed: onRetry,
                style: PillStyle.outline,
                height: AppSize.buttonSm,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A round button on the page surface: header actions (back, bell,
/// favourite). White in light mode, a raised dark disc in dark mode.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color,
    this.size = 40,
    this.iconSize = 22,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.9,
    child: Material(
      color: AppColors.surface,
      shape: CircleBorder(side: BorderSide(color: AppColors.line)),
      shadowColor: AppColors.shadow.withValues(alpha: 0.2),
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
              color: color ?? AppColors.forest,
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
        Text(title, style: display(AppFont.display)),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(
            subtitle!,
            style: TextStyle(color: AppColors.muted, fontSize: AppFont.bodyLg),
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
