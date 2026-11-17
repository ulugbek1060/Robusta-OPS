import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';
import '../shop/shelf_screen.dart';

import '../../core/i18n/strings.dart';
import '../../state/branch_data.dart';
import '../../state/providers.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../analytics/analytics_screen.dart';
import '../loyalty/loyalty_screen.dart';
import 'language_picker.dart';
import 'store_settings_screen.dart';

/// The branch card, then everything that is not a daily tab.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S.of(context);
    final staff = ref.watch(sessionProvider.select((x) => x.staff));
    final store = ref.watch(storeProvider).value ?? staff?.branch;
    final lang = ref.watch(languageProvider);
    final alertsOn = ref.watch(alertsOnProvider);
    final themeMode = ref.watch(themeModeProvider);

    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));

    Widget row(
      IconData icon,
      String title, {
      String? trailing,
      VoidCallback? onTap,
      Color? color,
    }) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      minTileHeight: AppSize.row,
      leading: CircleAvatar(
        radius: AppSize.rowIcon / 2,
        backgroundColor: context.colors.card,
        child: Icon(
          icon,
          size: AppIcon.md,
          color: color ?? context.colors.forest,
        ),
      ),
      title: Text(
        title,
        style: sans(
          fontSize: AppFont.title,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
      trailing: trailing == null
          ? Icon(
              AppIcons.caretRight,
              size: AppIcon.sm,
              color: context.colors.muted,
            )
          : Text(
              trailing,
              style: sans(
                fontSize: AppFont.bodyMd,
                color: context.colors.muted,
              ),
            ),
      onTap: onTap,
    );

    return Scaffold(
      appBar: AppBar(titleSpacing: AppSpace.page, title: Text(s.navMore)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.x3l,
            ),
            child: Panel(
              child: Row(
                children: [
                  const BrandBadge(size: 48),
                  const SizedBox(width: AppSpace.x2l),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.branch.toUpperCase(), style: overline(context)),
                        Text(
                          store?.name ?? '',
                          style: display(AppFont.titleLg),
                        ),
                        if (store != null)
                          Text(
                            '${store.isOpen ? s.isOpen : s.isClosed} · ${s.closesAt(store.closesAt)}',
                            style: sans(
                              fontSize: AppFont.body,
                              color: context.colors.muted,
                            ),
                          ),
                        if (staff != null)
                          Text(
                            s.signedInAs(staff.name),
                            style: sans(
                              fontSize: AppFont.body,
                              color: context.colors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // The shop's shelf goods (docs/products.md).
          row(
            AppIcons.package,
            s.shelf,
            onTap: () => open(const ShelfScreen()),
          ),
          row(
            AppIcons.chartLine,
            s.analytics,
            onTap: () => open(const AnalyticsScreen()),
          ),
          row(
            AppIcons.gift,
            s.loyalty,
            onTap: () => open(const LoyaltyScreen()),
          ),
          row(
            AppIcons.storefront,
            s.settings,
            onTap: () => open(const StoreSettingsScreen()),
          ),
          const Divider(indent: AppSpace.page, endIndent: AppSpace.page),
          row(
            AppIcons.translate,
            s.language,
            trailing: lang.nativeName,
            onTap: () => pickLanguage(context, ref),
          ),
          row(
            switch (themeMode) {
              ThemeMode.system => AppIcons.deviceMobile,
              ThemeMode.light => AppIcons.sun,
              ThemeMode.dark => AppIcons.moon,
            },
            s.theme,
            trailing: themeLabel(themeMode, s),
            onTap: () => pickTheme(context, ref),
          ),
          row(
            alertsOn ? AppIcons.bellRinging : AppIcons.bellSlash,
            alertsOn ? s.soundOn : s.soundOff,
            trailing: '',
            onTap: () => ref.read(alertsOnProvider.notifier).toggle(),
          ),
          const Divider(indent: AppSpace.page, endIndent: AppSpace.page),
          row(
            AppIcons.signOut,
            s.logout,
            color: context.colors.danger,
            trailing: '',
            onTap: () async {
              if (await confirm(
                context,
                title: s.logoutAsk,
                yes: s.logout,
                danger: true,
              )) {
                await ref.read(sessionProvider.notifier).logout();
              }
            },
          ),
        ],
      ),
    );
  }
}
