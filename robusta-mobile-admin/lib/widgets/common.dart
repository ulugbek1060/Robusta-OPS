import 'package:flutter/material.dart';
import '../core/app_icons.dart';

import '../core/api/api_exception.dart';
import '../core/i18n/strings.dart';
import '../data/models.dart';
import '../theme/app_theme.dart';

/// What to show for a failed call: the server's (already translated) message,
/// or a generic one for anything unexpected.
String errorText(Object e, S s) =>
    e is ApiException ? e.message : s.somethingWrong;

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? context.colors.danger : null,
        duration: const Duration(seconds: 3),
      ),
    );
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? body,
  required String yes,
  String? no,
  bool danger = false,
}) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(no ?? s.back),
        ),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(backgroundColor: context.colors.danger)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final offline = error is ApiException && (error as ApiException).isNetwork;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.x7l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              offline ? AppIcons.wifiSlash : AppIcons.warningCircle,
              size: AppIcon.xxl,
              color: context.colors.muted,
            ),
            const SizedBox(height: AppSpace.xl),
            Text(
              errorText(error, s),
              textAlign: TextAlign.center,
              style: sans(
                fontSize: AppFont.bodyLg,
                color: context.colors.muted,
              ),
            ),
            const SizedBox(height: AppSpace.x3l),
            FilledButton(onPressed: onRetry, child: Text(s.tryAgain)),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.x8l),
    child: Column(
      children: [
        Icon(icon, size: AppIcon.xl, color: context.colors.muted),
        const SizedBox(height: AppSpace.md),
        Text(
          text,
          textAlign: TextAlign.center,
          style: sans(fontSize: AppFont.bodyMd, color: context.colors.muted),
        ),
      ],
    ),
  );
}

/// A soft green-grey panel: the web panel's white cards, on a white page.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.x3l),
    this.color,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;

  /// The theme's card colour unless given.
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.colors.card,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// How a [Tag] is coloured. Named by role, so each tone has a light and a
/// dark version through the theme.
enum TagTone {
  /// Forest on sage: the default.
  accent,

  /// Outlined on the page: channels, a New ticket.
  outline,

  /// On the accent green: a Ready ticket.
  solid,

  /// Quiet: completed tickets, small print.
  muted,

  /// Amber: pending app orders, the Gold tier.
  amber,

  /// Red wash: cancelled.
  danger,

  /// Solid red: a countdown about to run out.
  urgent,
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tone = TagTone.accent});

  final String text;
  final TagTone tone;

  factory Tag.status(OrderStatus status, S s) => Tag(
    s.status(status),
    tone: switch (status) {
      OrderStatus.pending => TagTone.amber,
      OrderStatus.newOrder => TagTone.outline,
      OrderStatus.ready => TagTone.solid,
      OrderStatus.completed => TagTone.muted,
      OrderStatus.cancelled => TagTone.danger,
    },
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg) = switch (tone) {
      TagTone.accent => (c.forest, c.sage),
      TagTone.outline => (c.forest, c.page),
      TagTone.solid => (c.onGreen, c.green),
      TagTone.muted => (c.muted, c.card),
      TagTone.amber => (c.amber, c.amberWash),
      TagTone.danger => (c.danger, c.dangerWash),
      TagTone.urgent => (c.onDanger, c.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: tone == TagTone.outline ? Border.all(color: c.line) : null,
      ),
      child: Text(
        text,
        style: sans(
          fontSize: AppFont.small,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

/// One figure in a KPI strip.
class KpiTile extends StatelessWidget {
  const KpiTile({
    super.key,
    required this.label,
    required this.value,
    this.sub,
  });

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.x2l,
      vertical: AppSpace.xl,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: sans(fontSize: AppFont.body, color: context.colors.muted),
        ),
        const SizedBox(height: AppSpace.xxs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: display(AppFont.h2)),
        ),
        if (sub != null && sub!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.hair),
          Text(
            sub!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: sans(fontSize: AppFont.small, color: context.colors.muted),
          ),
        ],
      ],
    ),
  );
}

/// Two KPI tiles per row.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.tiles});

  final List<KpiTile> tiles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < tiles.length; i += 2) ...[
        if (i > 0) const SizedBox(height: AppSpace.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tiles[i]),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox(),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(AppIcons.magnifyingGlass, size: AppIcon.md),
    ),
  );
}

/// The round "R" badge, as on the customer app.
class BrandBadge extends StatelessWidget {
  const BrandBadge({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size / 4),
    child: Image.asset(
      'assets/images/logo-badge.png',
      width: size,
      height: size,
    ),
  );
}

/// Minutes since [t], never negative.
int minutesSince(DateTime t) =>
    DateTime.now().difference(t).inMinutes.clamp(0, 1 << 30);

bool isToday(DateTime t) {
  final n = DateTime.now();
  final l = t.toLocal();
  return l.year == n.year && l.month == n.month && l.day == n.day;
}
