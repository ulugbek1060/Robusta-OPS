import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'motion.dart';

/// A rounded grey card of rows with inset dividers, as in
/// docs/ui/profile_page.jpg and the profile's bottom sheets.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(26),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              indent: 76,
              endIndent: 18,
              color: AppColors.line,
            ),
          children[i],
        ],
      ],
    ),
  );
}

/// One row: an icon in a white circle, a bold title over a grey subtitle,
/// and a chevron (or any [trailing], such as a switch or a check).
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData? icon;
  final String title;
  final String? subtitle;

  /// Defaults to a chevron when the row can be tapped.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Padding(
        padding: EdgeInsets.fromLTRB(icon == null ? 22 : 14, 12, 14, 12),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: AppColors.ink),
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: sans(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sans(fontSize: 14, color: AppColors.muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ??
                (onTap == null
                    ? const SizedBox.shrink()
                    : const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.muted,
                        size: 26,
                      )),
          ],
        ),
      ),
    ),
  );
}

/// The round mark beside a choice: a filled green check when [selected],
/// an empty ring otherwise. It pops when it turns on.
class ChoiceMark extends StatelessWidget {
  const ChoiceMark({super.key, required this.selected, this.radio = false});

  final bool selected;

  /// A radio dot (payment) instead of a check (language).
  final bool radio;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.medium,
    curve: Motion.curve,
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: selected && !radio ? AppColors.green : Colors.transparent,
      border: Border.all(
        color: selected ? AppColors.green : AppColors.line,
        width: selected && radio ? 2.5 : 1.5,
      ),
    ),
    child: AnimatedScale(
      scale: selected ? 1 : 0,
      duration: Motion.medium,
      curve: Curves.easeOutBack,
      child: radio
          ? Center(
              child: Container(
                width: 13,
                height: 13,
                decoration: const BoxDecoration(
                  color: AppColors.green,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : const Icon(Icons.check_rounded, size: 18, color: Colors.white),
    ),
  );
}

/// The bold heading at the top of a profile bottom sheet, with an optional
/// round close button on the right (payment methods).
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key, this.closable = false});

  final String title;
  final bool closable;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: sans(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      if (closable)
        Material(
          color: AppColors.card,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.of(context).pop(),
            child: const SizedBox(
              width: 48,
              height: 48,
              child: Icon(Icons.close_rounded, color: AppColors.ink),
            ),
          ),
        ),
    ],
  );
}
