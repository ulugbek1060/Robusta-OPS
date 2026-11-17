import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/app_lang.dart';
import '../../core/i18n/strings.dart';
import '../../core/support_info.dart';
import '../../state/app_state.dart';
import '../../state/language_state.dart';
import '../../state/theme_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/settings.dart';
import '../../core/app_icons.dart';

/// How the customer pays by default. The API takes no payment yet, so this
/// is a device preference; payment systems is the only method for now.
enum PaymentMethod { paymentSystems }

class PaymentMethodController extends Notifier<PaymentMethod> {
  static const _key = 'payment_method';

  @override
  PaymentMethod build() {
    final saved = ref.read(prefsProvider).getString(_key);
    return PaymentMethod.values.where((m) => m.name == saved).firstOrNull ??
        PaymentMethod.paymentSystems;
  }

  void set(PaymentMethod m) {
    state = m;
    ref.read(prefsProvider).setString(_key, m.name);
  }
}

final paymentMethodProvider =
    NotifierProvider<PaymentMethodController, PaymentMethod>(
      PaymentMethodController.new,
    );

/// The shared frame of the profile's sheets: white, rounded, a drag handle
/// (from the theme), and the content sliding up into place.
Future<T?> _showSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            0,
            AppSpace.page,
            AppSpace.page,
          ),
          child: FadeSlideIn(
            offset: const Offset(0, 16),
            duration: Motion.medium,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [builder(ctx)],
            ),
          ),
        ),
      ),
    );

// ---- Language ----------------------------------------------------------------

/// docs/ui/lang_bottom_sheet.jpg. Takes effect on the next request
/// (`Accept-Language`) and re-sends this device's push token with the new
/// `lang`; nothing on screen needs reloading.
Future<void> showLanguageSheet(BuildContext context, WidgetRef ref) async {
  final current = ref.read(languageProvider);
  final picked = await _showSheet<AppLang>(
    context,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(context.s.language),
        const SizedBox(height: AppSpace.x3l),
        SettingsGroup(
          children: [
            for (final lang in AppLang.values)
              SettingsRow(
                title: lang.nativeName,
                trailing: ChoiceMark(selected: lang == current),
                onTap: () => Navigator.pop(ctx, lang),
              ),
          ],
        ),
      ],
    ),
  );
  if (picked != null && picked != current) {
    ref.read(languageProvider.notifier).set(picked);
  }
}

// ---- Appearance --------------------------------------------------------------

/// The theme mode's name in the current language.
String themeModeLabel(BuildContext context, ThemeMode mode) => switch (mode) {
  ThemeMode.system => context.s.themeSystem,
  ThemeMode.light => context.s.themeLight,
  ThemeMode.dark => context.s.themeDark,
};

/// Light, dark, or following the phone; applies at once.
Future<void> showThemeSheet(BuildContext context, WidgetRef ref) async {
  final current = ref.read(themeModeProvider);
  final picked = await _showSheet<ThemeMode>(
    context,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(context.s.appearance),
        const SizedBox(height: AppSpace.x3l),
        SettingsGroup(
          children: [
            for (final mode in const [
              ThemeMode.system,
              ThemeMode.light,
              ThemeMode.dark,
            ])
              SettingsRow(
                title: themeModeLabel(ctx, mode),
                trailing: ChoiceMark(selected: mode == current),
                onTap: () => Navigator.pop(ctx, mode),
              ),
          ],
        ),
      ],
    ),
  );
  if (picked != null && picked != current) {
    ref.read(themeModeProvider.notifier).set(picked);
  }
}

// ---- Payment -----------------------------------------------------------------

/// docs/ui/payment_bottom_sheet.jpg.
Future<void> showPaymentSheet(BuildContext context) =>
    _showSheet<void>(context, (ctx) => const _PaymentSheet());

class _PaymentSheet extends ConsumerWidget {
  const _PaymentSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final method = ref.watch(paymentMethodProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SheetHeader(context.s.paymentMethods, closable: true),
        const SizedBox(height: AppSpace.xl),
        Text(
          context.s.paymentHint,
          style: sans(fontSize: AppFont.bodyMd, color: AppColors.muted),
        ),
        const SizedBox(height: AppSpace.xl),
        _PaymentOption(
          selected: method == PaymentMethod.paymentSystems,
          title: context.s.viaPaymentSystems,
          subtitle: context.s.paymentSystemsBody,
          onTap: () => ref
              .read(paymentMethodProvider.notifier)
              .set(PaymentMethod.paymentSystems),
        ),
        const SizedBox(height: AppSpace.md),
        Center(
          child: TextButton.icon(
            onPressed: () => _closeAndSay(context, context.s.cardsSoon),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.green,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.page,
                vertical: AppSpace.xl,
              ),
            ),
            icon: const Icon(AppIcons.add, size: AppIcon.lg),
            label: Text(
              context.s.addNewCard,
              style: sans(
                fontSize: AppFont.titleMd,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    scale: 0.98,
    onTap: onTap,
    child: AnimatedContainer(
      duration: Motion.medium,
      curve: Motion.curve,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x3l,
        AppSpace.x2l,
        AppSpace.x3l,
        AppSpace.x2l,
      ),
      decoration: BoxDecoration(
        color: selected ? AppColors.sage : AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: selected ? AppColors.green : AppColors.line,
          width: selected ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              AppIcons.payment,
              color: Colors.white,
              size: AppIcon.md,
            ),
          ),
          const SizedBox(width: AppSpace.x2l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: sans(
                    fontSize: AppFont.titleLg,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpace.hair),
                Text(
                  subtitle,
                  style: sans(fontSize: AppFont.bodyMd, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.lg),
          ChoiceMark(selected: selected, radio: true),
        ],
      ),
    ),
  );
}

// ---- Help --------------------------------------------------------------------

/// docs/ui/support_bottom_sheet.jpg. Links come from [SupportInfo].
Future<void> showSupportSheet(BuildContext context) => _showSheet<void>(
  context,
  (ctx) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SheetHeader(ctx.s.help),
      const SizedBox(height: AppSpace.x3l),
      SettingsGroup(
        children: [
          SettingsRow(
            icon: AppIcons.faq,
            title: ctx.s.faq,
            onTap: () => _open(ctx, SupportInfo.faqUrl),
          ),
          SettingsRow(
            icon: AppIcons.appProblem,
            title: ctx.s.appProblem,
            onTap: () => _open(ctx, SupportInfo.appProblemUrl),
          ),
          SettingsRow(
            icon: AppIcons.mail,
            title: ctx.s.reportProblem,
            subtitle: SupportInfo.email,
            onTap: () => _open(
              ctx,
              SupportInfo.email == null ? null : 'mailto:${SupportInfo.email}',
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpace.xl),
      SettingsGroup(
        children: [
          SettingsRow(
            icon: AppIcons.terms,
            title: ctx.s.terms,
            onTap: () => _open(ctx, SupportInfo.termsUrl),
          ),
          SettingsRow(
            icon: AppIcons.privacy,
            title: ctx.s.privacyPolicy,
            onTap: () => _open(ctx, SupportInfo.privacyUrl),
          ),
          SettingsRow(
            icon: AppIcons.map,
            title: ctx.s.mapTerms,
            onTap: () => _open(ctx, SupportInfo.mapTermsUrl),
          ),
        ],
      ),
    ],
  ),
);

/// Snackbars sit behind a modal sheet, so the sheet makes way first.
void _closeAndSay(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.of(context);
  Navigator.of(context).pop();
  showSnack(messenger, text);
}

/// Opens [url] outside the app from inside a sheet, or says why not.
Future<void> _open(BuildContext context, String? url) async {
  final s = context.s;
  if (url == null) return _closeAndSay(context, s.notAvailableYet);
  if (!await _launch(url) && context.mounted) {
    _closeAndSay(context, s.couldNotOpen);
  }
}

/// Opens [url] outside the app (browser, mail, Telegram), or says why not.
Future<void> openLink(BuildContext context, String? url) async {
  final s = context.s;
  if (url == null) return showMessage(context, s.notAvailableYet);
  if (!await _launch(url) && context.mounted) {
    showMessage(context, s.couldNotOpen);
  }
}

Future<bool> _launch(String url) => launchUrl(
  Uri.parse(url),
  mode: LaunchMode.externalApplication,
).catchError((_) => false);
