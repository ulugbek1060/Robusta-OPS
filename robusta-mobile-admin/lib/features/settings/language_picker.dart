import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';

Future<void> pickLanguage(BuildContext context, WidgetRef ref) async {
  final current = ref.read(languageProvider);
  final picked = await showModalBottomSheet<AppLang>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in AppLang.values)
            ListTile(
              title: Text(l.nativeName, style: sans(fontSize: AppFont.title)),
              trailing: l == current
                  ? Icon(AppIcons.checkBold, color: context.colors.green)
                  : null,
              onTap: () => Navigator.pop(ctx, l),
            ),
          const SizedBox(height: AppSpace.md),
        ],
      ),
    ),
  );
  if (picked != null) ref.read(languageProvider.notifier).set(picked);
}

/// "UZ ▾" in an app bar.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    return TextButton.icon(
      onPressed: () => pickLanguage(context, ref),
      icon: const Icon(AppIcons.translate, size: AppIcon.sm),
      label: Text(lang.code.toUpperCase()),
    );
  }
}

String themeLabel(ThemeMode m, S s) => switch (m) {
  ThemeMode.system => s.themeSystem,
  ThemeMode.light => s.themeLight,
  ThemeMode.dark => s.themeDark,
};

Future<void> pickTheme(BuildContext context, WidgetRef ref) async {
  final s = S.of(context);
  final current = ref.read(themeModeProvider);
  final picked = await showModalBottomSheet<ThemeMode>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in ThemeMode.values)
            ListTile(
              leading: Icon(switch (m) {
                ThemeMode.system => AppIcons.deviceMobile,
                ThemeMode.light => AppIcons.sun,
                ThemeMode.dark => AppIcons.moon,
              }),
              title: Text(
                themeLabel(m, s),
                style: sans(fontSize: AppFont.title),
              ),
              trailing: m == current
                  ? Icon(AppIcons.checkBold, color: ctx.colors.green)
                  : null,
              onTap: () => Navigator.pop(ctx, m),
            ),
          const SizedBox(height: AppSpace.md),
        ],
      ),
    ),
  );
  if (picked != null) ref.read(themeModeProvider.notifier).set(picked);
}
