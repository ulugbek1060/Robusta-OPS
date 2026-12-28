import 'package:flutter/widgets.dart';

import '../../data/models.dart';

/// The three languages the API speaks. The app sends the chosen one as
/// `Accept-Language`, so the server's error texts come back in it too.
enum AppLang {
  uz('uz', "O'zbekcha"),
  ru('ru', 'Русский'),
  en('en', 'English');

  const AppLang(this.code, this.nativeName);

  final String code;
  final String nativeName;

  static AppLang? parse(String? code) =>
      values.where((l) => l.code == code).firstOrNull;

  /// The phone's language if it is Uzbek or Russian, English otherwise.
  static AppLang fromLocale(Locale locale) => switch (locale.languageCode) {
    'uz' => uz,
    'ru' => ru,
    _ => en,
  };
}

/// Puts the chosen language in the tree, so a switch re-renders every label.
class LanguageScope extends InheritedWidget {
  const LanguageScope({super.key, required this.lang, required super.child});

  final AppLang lang;

  static AppLang of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.lang ??
      AppLang.en;

  @override
  bool updateShouldNotify(LanguageScope old) => lang != old.lang;
}

/// Every word the app writes itself. Each entry lists English, Uzbek and
/// Russian side by side, so a missing translation is a compile error. The
/// wording matches the web staff panel (robusta-web/client/src/i18n).
class S {
  const S(this.lang);

  final AppLang lang;

  static S of(BuildContext context) => S(LanguageScope.of(context));

  String _t(String en, String uz, String ru) => switch (lang) {
    AppLang.en => en,
    AppLang.uz => uz,
    AppLang.ru => ru,
  };

  // ---- Common ----

  String get loading => _t('Loading…', 'Yuklanmoqda…', 'Загрузка…');
  String get cancel => _t('Cancel', 'Bekor qilish', 'Отмена');
  String get back => _t('Back', 'Orqaga', 'Назад');
  String get close => _t('Close', 'Yopish', 'Закрыть');
  String get save =>
      _t('Save changes', "O'zgarishlarni saqlash", 'Сохранить изменения');
  String get saving => _t('Saving…', 'Saqlanmoqda…', 'Сохранение…');
  String get tryAgain => _t('Try again', 'Qayta urinish', 'Повторить');
  String get total => _t('Total', 'Jami', 'Итого');
  String get search => _t('Search', 'Qidirish', 'Поиск');
  String get optional => _t('Optional', 'Ixtiyoriy', 'Необязательно');
  String get isOpen => _t('Open', 'Ochiq', 'Открыт');
  String get isClosed => _t('Closed', 'Yopiq', 'Закрыт');
  String get available => _t('Available', 'Mavjud', 'В наличии');
  String get unavailable => _t('Unavailable', 'Mavjud emas', 'Нет в наличии');
  String get notSoldHere => _t(
    'Not sold here',
    'Bu filialda sotilmaydi',
    'В этом филиале не продаётся',
  );
  String get language => _t('Language', 'Til', 'Язык');
  String get theme => _t('Theme', 'Mavzu', 'Тема');
  String get themeSystem =>
      _t('As on the phone', 'Telefondagidek', 'Как на телефоне');
  String get themeLight => _t('Light', "Yorug'", 'Светлая');
  String get themeDark => _t('Dark', "Qorong'i", 'Тёмная');
  String get logout => _t('Log out', 'Chiqish', 'Выйти');
  String get logoutAsk => _t(
    'Log out of this branch?',
    'Filialdan chiqilsinmi?',
    'Выйти из филиала?',
  );
  String get somethingWrong =>
      _t('Something went wrong', 'Nimadir xato ketdi', 'Что-то пошло не так');
  String get networkError => _t(
    'Could not reach the server. Check your connection.',
    "Serverga ulanib bo'lmadi. Internetni tekshiring.",
    'Не удалось связаться с сервером. Проверьте подключение.',
  );
  String get reconnecting => _t(
    'Live updates paused — reconnecting…',
    'Jonli yangilanish to‘xtadi — qayta ulanmoqda…',
    'Обновления приостановлены — переподключение…',
  );
  String get branchInactive => _t(
    'This branch is inactive: customers can’t see it in the app or place new orders. Ask the owner to activate it.',
    "Bu filial nofaol: mijozlar uni ilovada ko'rmaydi va yangi buyurtma bera olmaydi. Faollashtirish uchun egasiga murojaat qiling.",
    'Этот филиал неактивен: клиенты не видят его в приложении и не могут заказать. Попросите владельца активировать его.',
  );
  String pts(int n) => _t('$n pts', '$n ball', '$n б.');
  // ---- Pickup time (docs/pickup-time.md) ----
  String pickupNow(String t) => _t(
    'Now · ready by $t',
    'Hozir · $t gacha tayyor',
    'Сейчас · готово к $t',
  );
  String pickupAt(String t) =>
      _t('Pickup $t', 'Olib ketish $t', 'Получение $t');
  String pickupLeft(int n) =>
      _t('$n min left', '$n daq qoldi', 'осталось $n мин');
  String pickupLate(int n) =>
      _t('$n min late', '$n daq kechikdi', 'опоздание $n мин');
  String get pickupLabel => _t('Pickup', 'Olib ketish', 'Получение');
  String minAgo(int n) => _t('$n min ago', '$n daq oldin', '$n мин назад');
  String loadMore(int shown, int total) =>
      _t('$shown of $total', '$total dan $shown', '$shown из $total');

  // ---- Sign-in ----

  String get ops => _t('Ops', 'Smena', 'Смена');
  String get signInTitle => _t('Sign in', 'Kirish', 'Вход');
  String get signInLead => _t(
    'Enter your phone number and password to open your branch.',
    'Filialingizni ochish uchun telefon raqami va parolni kiriting.',
    'Введите номер телефона и пароль, чтобы открыть свой филиал.',
  );
  String get phone => _t('Phone', 'Telefon', 'Телефон');
  String get password => _t('Password', 'Parol', 'Пароль');
  String get signIn => _t('Sign in', 'Kirish', 'Войти');
  String get rememberMe =>
      _t('Remember me', 'Meni eslab qol', 'Запомнить меня');
  String get rememberMeHint => _t(
    'Stay signed in on this phone',
    'Shu telefonda tizimda qolish',
    'Не выходить на этом телефоне',
  );
  String get signingIn => _t('Signing in…', 'Kirilmoqda…', 'Вход…');
  String get fillBoth => _t(
    'Enter your phone number and password.',
    'Telefon raqami va parolni kiriting.',
    'Введите номер телефона и пароль.',
  );
  String get sessionExpired => _t(
    'Your session ended. Please sign in again.',
    'Sessiya tugadi. Qaytadan kiring.',
    'Сеанс завершён. Войдите снова.',
  );

  // ---- Navigation ----

  String get navLive => _t('Live', 'Joriy', 'Текущие');
  String get navHistory => _t('History', 'Tarix', 'История');
  String get navMenu => _t('Menu', 'Menyu', 'Меню');
  String get navCustomers => _t('Customers', 'Mijozlar', 'Клиенты');
  String get navMore => _t('More', 'Yana', 'Ещё');
  String get liveTitle =>
      _t('Live orders', 'Joriy buyurtmalar', 'Текущие заказы');
  String get historyTitle =>
      _t('Order history', 'Buyurtmalar tarixi', 'История заказов');
  String get analytics => _t('Analytics', 'Tahlil', 'Аналитика');
  String get loyalty => _t('Loyalty', 'Sodiqlik', 'Лояльность');
  String get settings =>
      _t('Store settings', 'Muassasa sozlamalari', 'Настройки заведения');
  String get branch => _t('Branch', 'Filial', 'Филиал');
  String closesAt(String time) => _t('closes $time', '$time gacha', 'до $time');
  String signedInAs(String name) =>
      _t('Signed in as $name', 'Xodim: $name', 'Сотрудник: $name');

  // ---- Status, channel, category ----

  String status(OrderStatus s) => switch (s) {
    OrderStatus.pending => _t('Pending', 'Kutilmoqda', 'Ожидает'),
    OrderStatus.newOrder => _t('New', 'Yangi', 'Новый'),
    OrderStatus.ready => _t('Ready', 'Tayyor', 'Готов'),
    OrderStatus.completed => _t('Completed', 'Berildi', 'Выдан'),
    OrderStatus.cancelled => _t('Cancelled', 'Bekor qilindi', 'Отменён'),
  };

  String channel(Channel c) => switch (c) {
    Channel.app => _t('App', 'Ilova', 'Приложение'),
    Channel.kiosk => _t('Kiosk', 'Kiosk', 'Киоск'),
    Channel.counter => _t('Counter', 'Kassa', 'Касса'),
  };

  String category(String c) => switch (c) {
    'Coffee' => _t('Coffee', 'Qahva', 'Кофе'),
    'Tea' => _t('Tea', 'Choy', 'Чай'),
    'Pastry' => _t('Pastry', 'Pishiriqlar', 'Выпечка'),
    'Food' => _t('Food', 'Taomlar', 'Еда'),
    'Other' => _t('Other', 'Boshqa', 'Другое'),
    _ => c,
  };

  String get allCategories => _t('All', 'Barchasi', 'Все');

  String cancelReason(String? r) => switch (r) {
    'declined' => _t('Declined', 'Rad etildi', 'Отклонён'),
    'timeout' => _t(
      'Not accepted in time',
      "O'z vaqtida qabul qilinmadi",
      'Не принят вовремя',
    ),
    'staff' => _t(
      'Cancelled by staff',
      'Xodim bekor qildi',
      'Отменён персоналом',
    ),
    _ => '',
  };

  // ---- Actions ----

  String get markReady => _t('Mark ready', 'Tayyor', 'Готово');
  String get complete => _t('Complete', 'Berish', 'Выдать');
  String get accept =>
      _t('Accept order', 'Buyurtmani qabul qilish', 'Принять заказ');
  String get cancelTicket =>
      _t('Cancel ticket', 'Chekni bekor qilish', 'Отменить чек');
  String cancelTicketAsk(String id) => _t(
    'Cancel ticket #$id?',
    '#$id chek bekor qilinsinmi?',
    'Отменить чек #$id?',
  );
  String get keep => _t('Keep', 'Qoldirish', 'Оставить');

  // ---- Live board ----

  String get newTickets =>
      _t('New tickets', 'Yangi buyurtmalar', 'Новые заказы');
  String avgWait(int n) =>
      _t('avg wait ${n}m', "o'rtacha kutish $n daq", 'ср. ожидание $n мин');
  String get readyOnPass =>
      _t('Ready on pass', 'Berishga tayyor', 'Готовы к выдаче');
  String oldest(int n) =>
      _t('oldest ${n}m', "eng uzog'i $n daq", 'дольше всех $n мин');
  String get ordersToday =>
      _t('Orders today', 'Bugungi buyurtmalar', 'Заказов сегодня');
  String get salesToday =>
      _t('Sales today', 'Bugungi savdo', 'Продажи сегодня');
  String get emptyNew =>
      _t('Nothing waiting.', "Kutayotgan buyurtma yo'q.", 'Ничего не ждёт.');
  String get emptyReady => _t(
    'Nothing on the pass.',
    "Beriladigan buyurtma yo'q.",
    'Нечего выдавать.',
  );
  String markedReady(String id) =>
      _t('#$id marked ready', '#$id tayyor', '#$id готов');
  String handedOver(String id) =>
      _t('#$id handed over', '#$id berildi', '#$id выдан');
  String cancelled(String id) =>
      _t('#$id cancelled', '#$id bekor qilindi', '#$id отменён');

  // ---- Pending app orders ----

  String waiting(int n) => _t(
    n == 1 ? '1 order waiting' : '$n orders waiting',
    '$n ta buyurtma kutmoqda',
    switch (_ruPlural(n)) {
      0 => '$n заказ ждёт',
      1 => '$n заказа ждут',
      _ => '$n заказов ждут',
    },
  );
  String get pendingHint => _t(
    'Accept or cancel each order. Orders not accepted in 2 minutes are cancelled and the customer is asked to try again.',
    "Har bir buyurtmani qabul qiling yoki bekor qiling. 2 daqiqada qabul qilinmagan buyurtmalar bekor qilinadi va mijozdan qayta urinish so'raladi.",
    'Примите или отмените каждый заказ. Заказы, не принятые за 2 минуты, отменяются, и клиента просят повторить.',
  );
  String left(String time) => _t('$time left', '$time qoldi', 'осталось $time');
  String get decline => _t('Decline', 'Rad etish', 'Отклонить');
  String get declineConfirm => _t(
    'Decline this order? The customer will be told.',
    'Buyurtma rad etilsinmi? Mijozga xabar beriladi.',
    'Отклонить заказ? Клиент получит уведомление.',
  );
  String get acceptAll =>
      _t('Accept all', 'Barchasini qabul qilish', 'Принять все');
  String acceptAsk(int n) => _t(
    'Accept $n orders?',
    '$n ta buyurtma qabul qilinsinmi?',
    'Принять заказы ($n)?',
  );
  String accepted(String id) =>
      _t('#$id accepted', '#$id qabul qilindi', '#$id принят');
  String declined(String id) =>
      _t('#$id declined', '#$id rad etildi', '#$id отклонён');
  String expired(String id) => _t(
    '#$id expired — not accepted in 2 minutes',
    "#$id muddati o'tdi — 2 daqiqada qabul qilinmadi",
    '#$id просрочен — не принят за 2 минуты',
  );
  String tally(int ok, int expired, int failed) => [
    _t('$ok accepted', '$ok ta qabul qilindi', 'принято: $ok'),
    if (expired > 0)
      _t(
        '$expired expired',
        "$expired ta muddati o'tdi",
        'просрочено: $expired',
      ),
    if (failed > 0) _t('$failed failed', '$failed ta xato', 'ошибок: $failed'),
  ].join(', ');
  String get soundOn => _t('Alerts on', 'Signal yoqilgan', 'Сигнал включён');
  String get soundOff =>
      _t('Alerts muted', "Signal o'chirilgan", 'Сигнал выключен');

  // ---- Counter order ----

  String get counterOrder =>
      _t('Counter order', 'Kassada buyurtma', 'Заказ на кассе');
  String get walkIn => _t('Walk-in', 'Mehmon', 'Гость');
  String get addOne => _t(
    'Add at least one item.',
    "Kamida bitta mahsulot qo'shing.",
    'Добавьте хотя бы одну позицию.',
  );
  String placed(String id) => _t(
    'Ticket #$id placed',
    '#$id chek rasmiylashtirildi',
    'Чек #$id оформлен',
  );
  String get noItems => _t(
    'No available items on the menu.',
    "Menyuda mavjud mahsulot yo'q.",
    'В меню нет доступных позиций.',
  );
  String get channelLabel => _t('Channel', 'Kanal', 'Канал');
  String get customerName => _t(
    'Customer name (optional)',
    'Mijoz ismi (ixtiyoriy)',
    'Имя клиента (необязательно)',
  );
  String get phoneForLoyalty => _t(
    'Phone (for loyalty)',
    'Telefon (ballar uchun)',
    'Телефон (для баллов)',
  );
  String get note => _t('Note', 'Izoh', 'Комментарий');
  String get notePlaceholder => _t(
    'Oat milk, extra hot, etc.',
    'Suli suti, issiqroq va h.k.',
    'Овсяное молоко, погорячее и т. п.',
  );
  String get place =>
      _t('Place ticket', 'Chekni rasmiylashtirish', 'Оформить чек');
  String get placing => _t('Placing…', 'Rasmiylashtirilmoqda…', 'Оформление…');
  String get details => _t('Details', "Ma'lumotlar", 'Детали');

  // ---- Order detail / history ----

  String get ticket => _t('Ticket', 'Chek', 'Чек');
  String get customer => _t('Customer', 'Mijoz', 'Клиент');
  String get noPhone =>
      _t('No phone on file', "Telefon ko'rsatilmagan", 'Телефон не указан');
  String get items => _t('Items', 'Mahsulotlar', 'Позиции');
  String placedAt(String at) =>
      _t('Placed $at', 'Rasmiylashtirildi: $at', 'Оформлен $at');
  String readyAt(String at) => _t('Ready $at', 'Tayyor: $at', 'Готов $at');
  String completedAt(String at) =>
      _t('Completed $at', 'Berildi: $at', 'Выдан $at');
  String statusChanged(String id, OrderStatus s) => '#$id → ${status(s)}';
  String get historySearch => _t(
    'Ticket, name or phone',
    'Chek, ism yoki telefon',
    'Чек, имя или телефон',
  );
  String get allStatuses => _t('All', 'Barchasi', 'Все');
  String get historyEmpty => _t(
    'No tickets match that search.',
    "Bu so'rov bo'yicha chek topilmadi.",
    'Нет чеков по этому запросу.',
  );
  String matching(int n) => _t('$n tickets', '$n ta chek', 'Чеков: $n');

  // ---- Menu ----

  String get menuSearch =>
      _t('Search menu', "Menyu bo'yicha qidirish", 'Поиск по меню');
  String get menuEmpty => _t(
    'No menu items match that search.',
    "Bu so'rov bo'yicha mahsulot topilmadi.",
    'Нет позиций по этому запросу.',
  );
  String get menuHint => _t(
    'Chain items are set by the owner: here you mark one sold out, or switch its sizes S / M / L on or off. Items you add are this branch\'s own, and you can edit them.',
    "Tarmoq mahsulotlarini ega belgilaydi: bu yerda ularning tugaganini belgilash yoki S / M / L o'lchamlarini yoqib-o'chirish mumkin. Siz qo'shgan mahsulotlar shu filialniki va ularni tahrirlash mumkin.",
    'Позиции сети задаёт владелец: здесь можно отметить, что позиция закончилась, или включить и выключить размеры S / M / L. Добавленные вами позиции — собственные позиции филиала, их можно редактировать.',
  );
  String sizeSwitched(String name, String size, bool on) => on
      ? _t(
          '$name: size $size is on',
          "$name: $size o'lcham yoqildi",
          '«$name»: размер $size включён',
        )
      : _t(
          '$name: size $size is off',
          "$name: $size o'lcham o'chirildi",
          '«$name»: размер $size выключен',
        );
  String get sizes => _t('Sizes', "O'lchamlar", 'Размеры');
  String sizeNeedsPrice(String size) => _t(
    'Size $size has no price yet. The owner sets it in the owner panel.',
    "$size o'lchamning narxi yo'q. Uni ega boshqaruv panelida belgilaydi.",
    'У размера $size нет цены. Её задаёт владелец в панели владельца.',
  );
  String get itemDescription => _t('Description', 'Tavsif', 'Описание');
  String get roast => _t('Roast', 'Qovurilishi', 'Обжарка');
  String get origin => _t('Origin', 'Kelib chiqishi', 'Происхождение');
  String get caffeine => _t('Caffeine', 'Kofein', 'Кофеин');
  String get calories => _t('Calories', 'Kaloriya', 'Калории');
  String get prepTime =>
      _t('Prep time', 'Tayyorlash vaqti', 'Время приготовления');
  String mg(num n) => _t('$n mg', '$n mg', '$n мг');
  String kcal(num n) => _t('$n kcal', '$n kkal', '$n ккал');
  String ml(num n) => _t('$n ml', '$n ml', '$n мл');
  String minutes(num n) => _t('$n min', '$n daq', '$n мин');
  String get inStockHere => _t('In stock', 'Mavjud', 'В наличии');
  String get inStockHint => _t(
    'Switch off when it runs out. Only this branch is affected.',
    "Tugaganda o'chiring. Faqat shu filialga ta'sir qiladi.",
    'Выключите, когда закончится. Касается только этого филиала.',
  );
  String get sizesHint => _t(
    'Switch a size off to stop selling it at this branch.',
    "O'lchamni shu filialda sotmaslik uchun o'chiring.",
    'Выключите размер, чтобы не продавать его в этом филиале.',
  );
  String get noPriceYet => _t('No price yet', "Narx yo'q", 'Нет цены');
  String get itemGone => _t(
    'This item is no longer on the menu.',
    "Bu mahsulot endi menyuda yo'q.",
    'Этой позиции больше нет в меню.',
  );
  String markedAvailable(String name, bool on) => on
      ? _t('$name is available', '$name mavjud', '«$name» в наличии')
      : _t('$name marked sold out', '$name tugadi', '«$name» закончилось');

  // ---- Customers & loyalty ----

  String get customersSearch => _t(
    'Name, phone or email',
    'Ism, telefon yoki email',
    'Имя, телефон или почта',
  );
  String get customersEmpty => _t(
    'No customers match that search.',
    "Bu so'rov bo'yicha mijoz topilmadi.",
    'Нет клиентов по этому запросу.',
  );
  String get contact => _t('Contact', 'Aloqa', 'Контакты');
  String get name => _t('Name', 'Ism', 'Имя');
  String get email => _t('Email', 'Email', 'Почта');
  String get noEmail =>
      _t('No email on file', "Email ko'rsatilmagan", 'Почта не указана');
  String get nameRequired => _t(
    'Name and phone are required.',
    'Ism va telefon majburiy.',
    'Имя и телефон обязательны.',
  );
  String get phoneIncomplete => _t(
    'Enter the whole phone number, 9 digits after +998.',
    "Telefon raqamini to'liq kiriting: +998 dan keyin 9 ta raqam.",
    'Введите номер полностью: 9 цифр после +998.',
  );
  String get points => _t('Points', 'Ballar', 'Баллы');
  String get pointsDelta => _t('Points ±', 'Ballar ±', 'Баллы ±');
  String get apply => _t('Apply', "Qo'llash", 'Применить');
  String pointsFlash(int d) {
    final signed = d > 0 ? '+$d' : '$d';
    return _t('$signed points', '$signed ball', 'Баллы: $signed');
  }

  String get pointsReason =>
      _t('Reason (required)', 'Sabab (majburiy)', 'Причина (обязательно)');
  String get pointsReasonRequired => _t(
    'Write why the points are changing.',
    "Ballar nima uchun o'zgarayotganini yozing.",
    'Укажите причину изменения баллов.',
  );
  String get pointsHistory =>
      _t('Points history', 'Ballar tarixi', 'История баллов');
  String get pointsHistoryEmpty => _t(
    'No points changes yet',
    "Ballar hali o'zgarmagan",
    'Изменений баллов пока нет',
  );
  String pointsReasonLabel(String r) => switch (r) {
    'opening' => _t(
      'Opening balance',
      "Boshlang'ich balans",
      'Начальный баланс',
    ),
    'earn' => _t('Earned', "Yig'ildi", 'Начислено'),
    'manual' => _t('Manual', "Qo'lda", 'Вручную'),
    'redeem' => _t('Spent', 'Sarflandi', 'Списано'),
    'refund' => _t('Returned', 'Qaytarildi', 'Возвращено'),
    'signup' => _t(
      'Sign-up bonus',
      "Ro'yxatdan o'tish bonusi",
      'Бонус за регистрацию',
    ),
    'birthday' => _t(
      'Birthday bonus',
      "Tug'ilgan kun bonusi",
      'Бонус ко дню рождения',
    ),
    'expire' => _t('Expired', "Muddati o'tdi", 'Сгорели'),
    _ => r,
  };
  String get pointsInvalid => _t(
    'Enter a whole number, e.g. 50 or -20.',
    'Butun son kiriting, masalan 50 yoki -20.',
    'Введите целое число, например 50 или -20.',
  );
  String get orders => _t('Orders', 'Buyurtmalar', 'Заказы');
  String get noOrders =>
      _t('No orders yet.', "Hozircha buyurtma yo'q.", 'Заказов пока нет.');
  String updated(String name) =>
      _t('$name updated', '$name yangilandi', '«$name» обновлено');

  String tier(Tier t) => switch (t) {
    Tier.regular => _t('Regular', 'Oddiy', 'Обычный'),
    Tier.silver => _t('Silver', 'Kumush', 'Серебряный'),
    Tier.gold => _t('Gold', 'Oltin', 'Золотой'),
  };
  String perk(Tier t) => switch (t) {
    Tier.regular => _t(
      "Earns 1 point per 1,000 so'm spent",
      "Har 1 000 so'm uchun 1 ball",
      '1 балл за каждые 1 000 сум',
    ),
    Tier.silver => _t(
      'A free pastry every 10th visit',
      'Har 10-tashrifda bepul pishiriq',
      'Бесплатная выпечка каждый 10-й визит',
    ),
    Tier.gold => _t(
      'One free drink a month, priority queue',
      'Oyiga bitta bepul ichimlik, navbatsiz xizmat',
      'Один бесплатный напиток в месяц, очередь без ожидания',
    ),
  };
  String tierFrom(int n) => _t('$n+ pts', '$n+ ball', 'от $n б.');
  String get outstanding =>
      _t('Points outstanding', 'Hisoblardagi ballar', 'Баллов на счетах');
  String get enrolled =>
      _t('Enrolled customers', "Dastur a'zolari", 'Участников программы');
  String get loyaltyEmpty => _t(
    'No enrolled customers yet.',
    "Hozircha dastur a'zolari yo'q.",
    'Участников пока нет.',
  );

  // ---- Analytics ----

  String lastDays(int n) => _t('$n days', '$n kun', '$n дн.');
  String get revenue => _t('Revenue', 'Tushum', 'Выручка');
  String get completedTickets =>
      _t('Completed tickets', 'Berilgan cheklar', 'Выданные чеки');
  String get avgTicket => _t('Average ticket', "O'rtacha chek", 'Средний чек');
  String get unitsSold => _t('Units sold', 'Sotilgan dona', 'Продано единиц');
  String get dailyRevenue =>
      _t('Daily revenue', 'Kunlik tushum', 'Выручка по дням');
  String get topSellers =>
      _t('Top sellers', "Eng ko'p sotilganlar", 'Хиты продаж');
  String sold(int n) => _t('$n sold', '$n ta sotildi', 'продано: $n');
  String get noSales => _t(
    'No sales in this period yet.',
    "Bu davrda hali savdo yo'q.",
    'За этот период продаж пока нет.',
  );
  String get byChannel => _t(
    'Revenue by channel',
    "Kanallar bo'yicha tushum",
    'Выручка по каналам',
  );
  String tickets(int n) => _t(
    n == 1 ? '1 ticket' : '$n tickets',
    '$n ta chek',
    switch (_ruPlural(n)) {
      0 => '$n чек',
      1 => '$n чека',
      _ => '$n чеков',
    },
  );

  // ---- Store settings ----

  String get storeName =>
      _t('Store name', 'Muassasa nomi', 'Название заведения');
  String get address => _t('Address', 'Manzil', 'Адрес');
  String get opens => _t('Opens', 'Ochiladi', 'Открывается');
  String get closes => _t('Closes', 'Yopiladi', 'Закрывается');
  String get storeIsOpen => _t(
    'Store is currently open',
    'Muassasa hozir ochiq',
    'Заведение сейчас открыто',
  );
  String get storeIsOpenHint => _t(
    'When off, the app does not take orders for this branch.',
    "O'chirilganda ilova bu filialga buyurtma qabul qilmaydi.",
    'Если выключено, приложение не принимает заказы в этот филиал.',
  );
  String get settingsSaved => _t(
    'Store settings saved',
    'Muassasa sozlamalari saqlandi',
    'Настройки заведения сохранены',
  );
  String get timeFormat => _t(
    'Use HH:MM, e.g. 08:00',
    'HH:MM shaklida, masalan 08:00',
    'Формат ЧЧ:ММ, например 08:00',
  );

  // ---- Dates ----

  /// "Mar 4 · 09:41", with the month in this language.
  String when(DateTime? t) {
    if (t == null) return '';
    final l = t.toLocal();
    final month = switch (lang) {
      AppLang.en => const [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
      ],
      AppLang.uz => const [
        'yan', 'fev', 'mar', 'apr', 'may', 'iyn', //
        'iyl', 'avg', 'sen', 'okt', 'noy', 'dek',
      ],
      AppLang.ru => const [
        'янв', 'фев', 'мар', 'апр', 'мая', 'июн', //
        'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
      ],
    }[l.month - 1];
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    final date = lang == AppLang.en ? '$month ${l.day}' : '${l.day} $month';
    return '$date · $hh:$mm';
  }

  /// 0: один, 1: два–четыре, 2: пять и больше.
  static int _ruPlural(int n) {
    final m10 = n % 10, m100 = n % 100;
    if (m10 == 1 && m100 != 11) return 0;
    if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return 1;
    return 2;
  }

  // ---- Shop (docs/products.md) ----

  String get shelf => _t('Shelf', 'Qoldiq', 'Склад');
  String get shelfHint => _t(
    'Products and prices are set by the owner. Here you count what is on the shelf.',
    'Mahsulot va narxlarni egasi belgilaydi. Bu yerda javonni hisoblaysiz.',
    'Товары и цены задаёт владелец. Здесь вы ведёте учёт полки.',
  );
  String get shelfEmpty => _t(
    'Nothing to count yet.',
    "Hali hisoblanadigan narsa yo'q.",
    'Пока нечего учитывать.',
  );
  String get lowOnly =>
      _t('Low stock only', 'Faqat kam qolganlar', 'Только заканчивающиеся');
  String freeN(int n) => _t('$n free', "$n ta bo'sh", 'свободно: $n');
  String onShelfHeld(int qty, int held) => held > 0
      ? _t(
          'On shelf $qty · held $held',
          'Javonda $qty · band $held',
          'На полке $qty · резерв $held',
        )
      : _t('On shelf $qty', 'Javonda $qty', 'На полке $qty');
  String shelfMove(ShelfMove m) => switch (m) {
    ShelfMove.receive => _t('Receive', 'Kirim', 'Приход'),
    ShelfMove.writeoff => _t('Write off', 'Hisobdan chiqarish', 'Списать'),
    ShelfMove.adjust => _t('Count', 'Inventarizatsiya', 'Инвентаризация'),
  };
  String get quantity => _t('Quantity', 'Soni', 'Количество');
  String get countedQty =>
      _t('Counted on the shelf', 'Javonda sanaldi', 'Посчитано на полке');
  String get writeoffReason => _t(
    'Reason: torn bag, expired…',
    "Sabab: paket yirtilgan, muddati o'tgan…",
    'Причина: порван пакет, истёк срок…',
  );
  String get noteRequired => _t(
    'Say why it is written off.',
    'Hisobdan chiqarish sababini yozing.',
    'Укажите причину списания.',
  );
  String get wholeNumber => _t(
    'Enter a whole number.',
    'Butun son kiriting.',
    'Введите целое число.',
  );
  String get shelfSaved =>
      _t('Shelf updated', 'Qoldiq yangilandi', 'Остаток обновлён');
  String get menuTab => _t('Menu', 'Menyu', 'Меню');
  String get shopTab => _t('Shop', "Do'kon", 'Магазин');
  String leftN(int n) => _t('$n left', '$n ta qoldi', 'осталось $n');
  String get fromShelf => _t('From the shelf', 'Javondan', 'С полки');
  String grindIt(String grind) =>
      _t('GRIND: $grind', 'MAYDALASH: $grind', 'ПОМОЛ: $grind');
  String grindName(String id) => switch (id) {
    'whole' => _t('Whole beans', 'Donacha', 'В зёрнах'),
    'espresso' => _t('For espresso', 'Espresso uchun', 'Под эспрессо'),
    'moka' => _t('For moka pot', 'Geyzer uchun', 'Для гейзерной кофеварки'),
    'filter' => _t('For filter', 'Filtr uchun', 'Под фильтр'),
    'french_press' => _t(
      'For French press',
      'French press uchun',
      'Для френч-пресса',
    ),
    'turka' => _t('For turka', 'Turka uchun', 'Для турки'),
    _ => id,
  };
  String get unitCost =>
      _t('Price of one unit', 'Bir dona narxi', 'Цена за единицу');
  String get supplier => _t('Supplier', 'Yetkazib beruvchi', 'Поставщик');
  String get invoiceNo =>
      _t('Note number', 'Yuk xati raqami', 'Номер накладной');
  String costShort(String cost) =>
      _t('cost $cost', 'tannarx $cost', 'себест. $cost');
  String get costUnknown =>
      _t('cost unknown', "tannarx noma'lum", 'себестоимость неизвестна');
  String get costInvalid => _t(
    'The price of one unit must be above zero, or left empty.',
    "Bir dona narxi noldan katta yoki bo'sh bo'lishi kerak.",
    'Цена за единицу должна быть больше нуля или пустой.',
  );
  String receiptTotal(int qty, String cost, String total) =>
      '$qty × $cost = $total';
  String stockValue(String v) => _t(
    'Stock on the shelf is worth $v at cost.',
    "Javondagi tovar tannarx bo'yicha: $v.",
    'Товар на полке по себестоимости: $v.',
  );
  String get outOfStockHint => _t(
    'Decline it, or receive the goods on the Shelf screen first.',
    'Rad eting yoki avval Qoldiq ekranida kirim qiling.',
    'Отклоните или сначала оформите приход на экране «Склад».',
  );

  // ---- Menu editor (the branch's own items, docs/branch-menu.md) ----

  String get newMenuItem =>
      _t('New menu item', 'Yangi menyu mahsuloti', 'Новая позиция меню');
  String get editMenuItem => _t(
    'Edit menu item',
    'Menyu mahsulotini tahrirlash',
    'Изменить позицию меню',
  );
  String get edit => _t('Edit', 'Tahrirlash', 'Изменить');
  String get ownTag => _t('This branch', 'Shu filial', 'Этот филиал');
  String get chainTag => _t('Chain', 'Tarmoq', 'Сеть');
  String get chainReadonly => _t(
    'A chain item: only the owner edits it. Here you can switch it and its sizes on or off for this branch.',
    "Tarmoq mahsuloti: uni faqat egasi tahrirlaydi. Bu yerda uni va o'lchamlarini shu filial uchun yoqib-o'chirishingiz mumkin.",
    'Позиция сети: редактирует только владелец. Здесь её и её размеры можно включить или выключить для этого филиала.',
  );
  String get ownItemHint => _t(
    "This branch's own item: only this branch sells it, and you can edit or delete it.",
    "Shu filialning o'z mahsuloti: uni faqat shu filial sotadi, uni tahrirlash yoki o'chirish mumkin.",
    'Собственная позиция филиала: продаётся только здесь, её можно изменить или удалить.',
  );
  String addedHere(String name) => _t(
    '$name added to this branch',
    "$name shu filial menyusiga qo'shildi",
    '«$name» добавлено в меню филиала',
  );
  String updatedHere(String name) =>
      _t('$name saved', '$name saqlandi', '«$name» сохранено');
  String removedFromMenu(String name) => _t(
    '$name removed from the menu',
    '$name menyudan olib tashlandi',
    '«$name» убрано из меню',
  );
  String get deleteItem =>
      _t('Delete item', "Mahsulotni o'chirish", 'Удалить позицию');
  String deleteItemAsk(String name) => _t(
    'Delete $name? It leaves the menu for good; past tickets keep it.',
    "$name o'chirilsinmi? U menyudan butunlay olib tashlanadi; eski cheklarda qoladi.",
    'Удалить «$name»? Позиция исчезнет из меню навсегда; в прошлых чеках она останется.',
  );
  String get delete => _t('Delete', "O'chirish", 'Удалить');
  String get itemName => _t('Name', 'Nomi', 'Название');
  String get categoryLabel => _t('Category', 'Kategoriya', 'Категория');
  String get price => _t('Price', 'Narx', 'Цена');
  String get priceRequired => _t(
    'Name and a price greater than zero are required.',
    "Nomi va noldan katta narx ko'rsatilishi shart.",
    'Укажите название и цену больше нуля.',
  );
  String get descPlaceholder =>
      _t("What's in it", 'Tarkibida nima bor', 'Что входит в состав');
  String get availableCounter => _t(
    'Available on the counter-order picker',
    'Kassada buyurtma berishda mavjud',
    'Доступно при оформлении на кассе',
  );
  String get photo => _t('Photo', 'Rasm', 'Фото');
  String get choosePhoto => _t('Choose photo', 'Rasm tanlash', 'Выбрать фото');
  String get replacePhoto =>
      _t('Replace photo', 'Rasmni almashtirish', 'Заменить фото');
  String get removePhoto =>
      _t('Remove photo', "Rasmni o'chirish", 'Удалить фото');
  String get takePhoto =>
      _t('Take a photo', 'Suratga olish', 'Сфотографировать');
  String get fromGallery => _t(
    'Choose from the gallery',
    'Galereyadan tanlash',
    'Выбрать из галереи',
  );
  String get photoHint => _t(
    'JPG, PNG or WebP, up to 2MB.',
    'JPG, PNG yoki WebP, 2 MB gacha.',
    'JPG, PNG или WebP, до 2 МБ.',
  );
  String get photoLater => _t(
    'Uploaded once the item is saved.',
    'Mahsulot saqlangach yuklanadi.',
    'Загрузится после сохранения позиции.',
  );
  String get photoRemoved =>
      _t('Photo removed', "Rasm o'chirildi", 'Фото удалено');
  String get photoSaved => _t('Photo saved', 'Rasm saqlandi', 'Фото сохранено');
  String get ingredients => _t('Ingredients', 'Tarkibi', 'Состав');
  String get ingredient => _t('Ingredient', 'Masalliq', 'Ингредиент');
  String get ingPlaceholder => _t('Oat milk', 'Suli suti', 'Овсяное молоко');
  String get amount => _t('Amount', 'Miqdori', 'Количество');
  String get addIngredient =>
      _t('Add ingredient', "Masalliq qo'shish", 'Добавить ингредиент');
  String get coffeeDetail => _t(
    'Coffee detail — optional',
    'Qahva haqida — ixtiyoriy',
    'О кофе — необязательно',
  );
  String get notSet => _t('Not set', "Ko'rsatilmagan", 'Не указано');
  String get caffeineMg => _t('Caffeine, mg', 'Kofein, mg', 'Кофеин, мг');
  String get caloriesKcal =>
      _t('Calories, kcal', 'Kaloriya, kkal', 'Калории, ккал');
  String get prepMin => _t('Prep, min', 'Tayyorlash, daq', 'Готовка, мин');
  String get sizesEditorHint => _t(
    'Tick the sizes this item is sold in. Each size has its own full price; with no size on, the item has one price.',
    "Mahsulot sotiladigan o'lchamlarni belgilang. Har bir o'lchamning o'z narxi bor; hech biri yoqilmasa, mahsulot bitta narxda.",
    'Отметьте размеры, в которых продаётся позиция. У каждого размера своя полная цена; если ни один не включён, у позиции одна цена.',
  );
  String volumeMl(String size) => _t('$size, ml', '$size, ml', '$size, мл');
  String sizePriceRequired(String size) => _t(
    'Size $size is on — give it a price greater than zero.',
    "$size o'lcham yoqilgan — noldan katta narx kiriting.",
    'Размер $size включён — укажите цену больше нуля.',
  );
  String priceFromSize(String size) => _t(
    'Set by the default size, $size',
    "Standart o'lcham ($size) narxi",
    'Задаётся размером по умолчанию, $size',
  );

  // ---- Shelf: scanning, history and reports (docs/shop-cost-and-reports.md) ----

  String get shelfStock => _t('Stock', 'Qoldiq', 'Остатки');
  String get stockHistory => _t('History', 'Tarix', 'История');
  String get turnover => _t('Turnover', 'Aylanma', 'Оборот');
  String get statistics => _t('Statistics', 'Statistika', 'Статистика');
  String get scanBarcode =>
      _t('Scan barcode', 'Shtrix-kodni skanerlash', 'Сканировать штрихкод');
  String get scanHint => _t(
    'Point the camera at the barcode on the pack.',
    "Kamerani qadoqdagi shtrix-kodga qarating.",
    'Наведите камеру на штрихкод на упаковке.',
  );
  String get barcode => _t('Barcode', 'Shtrix-kod', 'Штрихкод');
  String get typeBarcode =>
      _t('Type the barcode', 'Shtrix-kodni kiriting', 'Введите штрихкод');
  String get find => _t('Find', 'Topish', 'Найти');
  String get cameraUnavailable => _t(
    'The camera is not available. Allow camera access in Settings, or type the code.',
    "Kamera mavjud emas. Sozlamalarda kameraga ruxsat bering yoki kodni kiriting.",
    'Камера недоступна. Разрешите доступ к камере в настройках или введите код.',
  );
  String get allReasons => _t('All reasons', 'Barcha sabablar', 'Все причины');
  String reason(StockReason? r) => switch (r) {
    StockReason.receive => _t('Received', 'Kirim', 'Приход'),
    StockReason.sale => _t('Sold', 'Sotuv', 'Продажа'),
    StockReason.returned => _t('Returned', 'Qaytarish', 'Возврат'),
    StockReason.writeoff => _t(
      'Written off',
      'Hisobdan chiqarildi',
      'Списание',
    ),
    StockReason.adjust => _t('Count', 'Inventarizatsiya', 'Инвентаризация'),
    StockReason.costFix => _t(
      'Cost corrected',
      "Tannarx to'g'rilandi",
      'Исправление себестоимости',
    ),
    null => '—',
  };
  String get movesEmpty =>
      _t('No stock changes yet', "Hali o'zgarish yo'q", 'Изменений пока нет');
  String orderN(String id) => _t('Order #$id', 'Buyurtma #$id', 'Заказ #$id');
  String nowOnShelf(int n) =>
      _t('$n on the shelf after', "keyin javonda $n", 'после: $n на полке');
  String get cost => _t('Cost', 'Tannarx', 'Себестоимость');

  String get rangeToday => _t('Today', 'Bugun', 'Сегодня');
  String get rangeYesterday => _t('Yesterday', 'Kecha', 'Вчера');
  String get rangeMonth => _t('This month', 'Shu oy', 'Этот месяц');
  String get rangeLastMonth => _t('Last month', "O'tgan oy", 'Прошлый месяц');
  String get rangeYear => _t('This year', 'Shu yil', 'Этот год');
  String get rangePick => _t('Pick dates', 'Sanalarni tanlash', 'Выбрать даты');
  String get anyDate => _t('Any date', 'Istalgan sana', 'Любая дата');
  String get clearDates =>
      _t('Clear date filter', 'Sanalarni tozalash', 'Сбросить даты');
  String get allChannels => _t('All channels', 'Barcha kanallar', 'Все каналы');

  /// A shop product's category (`PRODUCT_CATEGORIES` on the server).
  String categoryOf(String c) => switch (c) {
    'beans' => _t('Coffee beans', 'Kofe donachalari', 'Кофе в зёрнах'),
    'ground' => _t('Ground coffee', 'Maydalangan kofe', 'Молотый кофе'),
    'drip' => _t('Drip bags', 'Drip-paketlar', 'Дрип-пакеты'),
    'capsules' => _t('Capsules', 'Kapsulalar', 'Капсулы'),
    'instant' => _t('Instant coffee', 'Eruvchan kofe', 'Растворимый кофе'),
    'accessories' => _t('Accessories', 'Aksessuarlar', 'Аксессуары'),
    '' => '—',
    _ => c,
  };
  String get groupBy => _t('Group by', 'Guruhlash', 'Группировать');
  String group(TurnoverGroup g) => switch (g) {
    TurnoverGroup.variant => _t(
      'Product and pack',
      'Mahsulot va qadoq',
      'Товар и упаковка',
    ),
    TurnoverGroup.product => _t('Product', 'Mahsulot', 'Товар'),
    TurnoverGroup.category => _t('Category', 'Kategoriya', 'Категория'),
  };
  String get opening => _t('Opening', 'Boshida', 'Начало');
  String get received => _t('Received', 'Kirim', 'Приход');
  String get soldUnits => _t('Sold', 'Sotildi', 'Продано');
  String get returned => _t('Returned', 'Qaytdi', 'Возврат');
  String get writtenOff => _t('Written off', 'Chiqarildi', 'Списано');
  String get countAdjusted => _t('Count ±', 'Inventar. ±', 'Инвент. ±');
  String get closing => _t('Closing', 'Oxirida', 'Конец');
  String get costOfSales => _t('Cost of sales', 'Tannarx', 'Себестоимость');
  String get grossProfit =>
      _t('Gross profit', 'Yalpi foyda', 'Валовая прибыль');
  String get markup => _t('Markup', 'Ustama', 'Наценка');
  String get sellThrough => _t('Sell-through', 'Aylanish', 'Продаваемость');
  String get daysOfStock =>
      _t('Days of stock', 'Necha kunga', 'Хватит на, дн.');
  String get stockValueLabel =>
      _t('Stock value', 'Qoldiq qiymati', 'Стоимость остатка');
  String get turnoverEmpty => _t(
    'Nothing moved in this period.',
    "Bu davrda harakat yo'q.",
    'За этот период движений нет.',
  );
  String get turnoverHint => _t(
    'Counts in units, money in sum. Markup is profit over cost. Days of stock: how long the closing stock lasts at this period\'s pace.',
    "Son donada, pul so'mda. Ustama — foydaning tannarxga nisbati. Necha kunga: oxirgi qoldiq shu davr sur'atida necha kunga yetadi.",
    'Количество в штуках, деньги в сумах. Наценка — прибыль к себестоимости. «Хватит на» — на сколько дней хватит остатка при темпе этого периода.',
  );
  String turnoverWarnings(int n) => _t(
    '$n packs: the history does not add up to the count on the shelf. Count them to fix it.',
    "$n ta qadoq: tarix javondagi soniga mos kelmaydi. Tuzatish uchun inventarizatsiya qiling.",
    '$n упак.: история не сходится с остатком на полке. Проведите инвентаризацию.',
  );
  String unknownCostUnits(int n) => _t(
    'Cost unknown for $n sold units. Enter receipt prices so profit is right.',
    "$n ta sotilgan dona uchun tannarx noma'lum. Foyda to'g'ri bo'lishi uchun kirim narxlarini kiriting.",
    'Себестоимость неизвестна для $n проданных шт. Указывайте цены прихода, чтобы прибыль считалась верно.',
  );
  String get vsPrev => _t('vs previous', 'avvalgiga', 'к прошлому');
  String get noPrev => _t(
    'no data before',
    "avvalgi davrda ma'lumot yo'q",
    'нет данных за прошлый период',
  );
  String markupPct(num n) => _t(
    'markup ${n.round()}%',
    'ustama ${n.round()}%',
    'наценка ${n.round()}%',
  );
  String get revenueByDay =>
      _t('Revenue by day', "Kunlar bo'yicha tushum", 'Выручка по дням');
  String get byCategory =>
      _t('By category', "Kategoriya bo'yicha", 'По категориям');
  String get mostSold =>
      _t('Most sold', "Eng ko'p sotilgan", 'Больше всего продано');
  String get mostProfitable =>
      _t('Most profitable', 'Eng foydali', 'Самые прибыльные');
  String get runningOut => _t(
    'Running out within a week',
    'Bir hafta ichida tugaydi',
    'Закончится в течение недели',
  );
  String get runningOutNone => _t(
    'Nothing will run out within a week at this pace.',
    'Shu tezlikda bir hafta ichida hech narsa tugamaydi.',
    'При текущем темпе ничего не закончится в течение недели.',
  );
  String get slowMovers =>
      _t('Slow movers', 'Sekin sotiladi', 'Медленно продаются');
  String get slowNone => _t(
    'Everything on the shelves is selling.',
    'Javondagi hamma narsa sotilyapti.',
    'Всё на полках продаётся.',
  );
  String get writeoffs => _t('Written off', 'Hisobdan chiqarilgan', 'Списания');
  String daysLeft(num n) => _t(
    '${n.round()} days left',
    '${n.round()} kunga yetadi',
    'хватит на ${n.round()} дн.',
  );
  String soldOnShelf(int sold, int qty) => _t(
    'sold $sold · on shelf $qty',
    'sotildi $sold · javonda $qty',
    'продано $sold · на полке $qty',
  );
  String unitsN(int n) => _t('$n units', '$n dona', '$n шт.');

  // ---- Analytics: shelf products ----

  String get shopSales =>
      _t('Shop products', "Do'kon mahsulotlari", 'Товары магазина');
  String get shopSalesHint => _t(
    'Beans and packs sold off the shelf, apart from drinks.',
    "Ichimliklardan tashqari, javondan sotilgan qahva va qadoqlar.",
    'Зерно и упаковки, проданные с полки, без напитков.',
  );
}

/// Prices are whole sum: `25 000 so'm`, `25 000 сум`.
String money(num v, AppLang lang) {
  final digits = v.round().abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  return '${v < 0 ? '-' : ''}$grouped ${lang == AppLang.ru ? 'сум' : "so'm"}';
}

/// `1.2M so'm` for tight tiles; whole sums below a million.
String shortMoney(num v, AppLang lang) {
  final unit = lang == AppLang.ru ? 'сум' : "so'm";
  final (b, m) = switch (lang) {
    AppLang.en => ('B', 'M'),
    AppLang.ru => (' млрд', ' млн'),
    AppLang.uz => (' mlrd', ' mln'),
  };
  if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(1)}$b $unit';
  if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}$m $unit';
  return money(v, lang);
}
