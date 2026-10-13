import 'package:flutter/widgets.dart';

import '../../data/models/menu.dart';
import '../../data/models/order.dart';

/// The three languages the API speaks (docs/mobile-language.md). The app sends the
/// chosen one as `Accept-Language` and as `lang` on `PUT /push/token`; the server
/// translates its `error` texts, the OTP SMS and order pushes. Everything else the
/// app labels itself, with the words below.
enum AppLang {
  uz('uz', "O'zbekcha"),
  ru('ru', 'Русский'),
  en('en', 'English');

  const AppLang(this.code, this.nativeName);

  /// The value for `Accept-Language` and `lang`.
  final String code;

  /// How the language names itself, for the picker.
  final String nativeName;

  static AppLang? parse(String? code) =>
      values.where((l) => l.code == code).firstOrNull;

  /// The phone's language if it is Uzbek or Russian, English otherwise.
  static AppLang fromLocale(Locale locale) => switch (locale.languageCode) {
    'uz' => uz,
    'ru' => ru,
    _ => en,
  };

  /// The language in effect below [LanguageScope], English without one.
  static AppLang of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.lang ?? en;
}

extension LangContext on BuildContext {
  AppLang get lang => AppLang.of(this);
}

/// Puts the chosen language in the tree, so a switch re-renders every label.
class LanguageScope extends InheritedWidget {
  const LanguageScope({super.key, required this.lang, required super.child});

  final AppLang lang;

  @override
  bool updateShouldNotify(LanguageScope old) => lang != old.lang;
}

/// Prices are whole sum: `25 000 so'm`, `25 000 сум`.
String money(num v, AppLang lang) {
  final digits = v.round().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return '$grouped ${lang == AppLang.ru ? 'сум' : "so'm"}';
}

/// The web panels' words for the fixed `category` values, so the app and the staff
/// screens say the same thing.
extension MenuCategoryLabel on MenuCategory {
  String labelIn(AppLang lang) => switch (lang) {
    AppLang.en => label,
    AppLang.uz => switch (this) {
      MenuCategory.coffee => 'Qahva',
      MenuCategory.tea => 'Choy',
      MenuCategory.pastry => 'Pishiriqlar',
      MenuCategory.food => 'Taomlar',
      MenuCategory.other => 'Boshqa',
    },
    AppLang.ru => switch (this) {
      MenuCategory.coffee => 'Кофе',
      MenuCategory.tea => 'Чай',
      MenuCategory.pastry => 'Выпечка',
      MenuCategory.food => 'Еда',
      MenuCategory.other => 'Другое',
    },
  };
}

/// `roast` is `Light`, `Medium` or `Dark`; anything else is shown as it came.
String roastLabel(String roast, AppLang lang) => switch ((lang, roast)) {
  (AppLang.uz, 'Light') => 'Och',
  (AppLang.uz, 'Medium') => "O'rtacha",
  (AppLang.uz, 'Dark') => "To'q",
  (AppLang.ru, 'Light') => 'Светлая',
  (AppLang.ru, 'Medium') => 'Средняя',
  (AppLang.ru, 'Dark') => 'Тёмная',
  _ => roast,
};

/// The status chip's words. English keeps the app's customer-facing wording; Uzbek
/// and Russian use the web panels' labels.
String orderStatusLabel(Order order, AppLang lang) => switch (lang) {
  AppLang.en => switch (order.status) {
    OrderStatus.pending => 'Waiting for café',
    OrderStatus.cancelled when order.notAccepted => 'Not accepted',
    OrderStatus.newOrder => 'Preparing',
    OrderStatus.ready => 'Ready',
    OrderStatus.completed => 'Completed',
    OrderStatus.cancelled => 'Cancelled',
  },
  AppLang.uz => switch (order.status) {
    OrderStatus.pending => 'Kutilmoqda',
    OrderStatus.cancelled when order.notAccepted => 'Qabul qilinmadi',
    OrderStatus.newOrder => 'Yangi',
    OrderStatus.ready => 'Tayyor',
    OrderStatus.completed => 'Berildi',
    OrderStatus.cancelled => 'Bekor qilindi',
  },
  AppLang.ru => switch (order.status) {
    OrderStatus.pending => 'Ожидает',
    OrderStatus.cancelled when order.notAccepted => 'Не принят',
    OrderStatus.newOrder => 'Новый',
    OrderStatus.ready => 'Готов',
    OrderStatus.completed => 'Выдан',
    OrderStatus.cancelled => 'Отменён',
  },
};
