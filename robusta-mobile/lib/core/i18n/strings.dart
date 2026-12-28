import 'package:flutter/widgets.dart';

import 'app_lang.dart';

/// Every word the app writes itself, in the three languages the API speaks.
/// Each entry lists English, Uzbek (Latin) and Russian side by side, so a missing
/// translation is a compile error rather than a blank.
///
/// Server texts (`error`, pushes, the OTP SMS) are translated by the server from
/// `Accept-Language`, and owner-entered content (menu, branches) is shown as typed.
class S {
  const S(this.lang);

  final AppLang lang;

  static S of(BuildContext context) => S(AppLang.of(context));

  String _t(String en, String uz, String ru) => switch (lang) {
    AppLang.en => en,
    AppLang.uz => uz,
    AppLang.ru => ru,
  };

  // ---- Common ---------------------------------------------------------------

  String get tryAgain => _t('Try again', "Qayta urinish", 'Повторить');
  String get cancel => _t('Cancel', 'Bekor qilish', 'Отмена');
  String get change => _t('Change', "O'zgartirish", 'Изменить');
  String get choose => _t('Choose', 'Tanlash', 'Выбрать');
  String get viewCart => _t('View cart', "Savatni ko'rish", 'Открыть корзину');
  String get view => _t('View', "Ko'rish", 'Открыть');
  String get total => _t('Total', 'Jami', 'Итого');
  String get open => _t('Open', 'Ochiq', 'Открыто');
  String get closed => _t('Closed', 'Yopiq', 'Закрыто');
  String get language => _t('Language', 'Til', 'Язык');
  String get appearance => _t('Appearance', "Ko'rinish", 'Оформление');
  String get themeSystem =>
      _t('As on the phone', 'Telefondagidek', 'Как на телефоне');
  String get themeLight => _t('Light', "Yorug'", 'Светлая');
  String get themeDark => _t('Dark', "Qorong'i", 'Тёмная');
  String get networkError => _t(
    'Could not reach the server. Check your connection.',
    "Serverga ulanib bo'lmadi. Internetni tekshiring.",
    'Не удалось связаться с сервером. Проверьте подключение.',
  );
  String get genericError => _t(
    'Something went wrong. Please try again.',
    "Nimadir xato ketdi. Qaytadan urinib ko'ring.",
    'Что-то пошло не так. Попробуйте ещё раз.',
  );
  String tooManyAttempts(int seconds) => _t(
    'Too many attempts. Try again in ${seconds}s.',
    "Urinishlar juda ko'p. $seconds soniyadan so'ng qayta urining.",
    'Слишком много попыток. Повторите через $seconds с.',
  );
  String get nameLength => _t(
    'Your name needs 2 to 80 characters.',
    "Ism 2 dan 80 tagacha belgidan iborat bo'lishi kerak.",
    'Имя должно содержать от 2 до 80 символов.',
  );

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

  // ---- Onboarding -----------------------------------------------------------

  String get onboardingTag => _t(
    'Small-batch roastery',
    'Kichik partiyalarda qovurilgan',
    'Обжарка малыми партиями',
  );

  /// The headline in two lines; the second is set in the accent colour.
  (String, String) get onboardingTitle => switch (lang) {
    AppLang.en => ('Your coffee,', 'right on time'),
    AppLang.uz => ('Qahvangiz', "o'z vaqtida"),
    AppLang.ru => ('Ваш кофе', 'точно вовремя'),
  };
  String get onboardingBody => _t(
    "Pick a drink and a time. It'll be hot on the counter when you walk in.",
    "Ichimlik va vaqtni tanlang. Kelganingizda qahvangiz issiq holda kutib turadi.",
    'Выберите напиток и время. К вашему приходу он будет горячим на стойке.',
  );
  String get continueWithPhone =>
      _t('Continue with phone', 'Telefon raqam bilan', 'Войти по номеру');
  String get continueAsGuest => _t(
    'Look around without an account',
    "Ro'yxatdan o'tmasdan ko'rish",
    'Посмотреть без регистрации',
  );

  /// "By continuing you accept the [Terms] and [Privacy policy].", in pieces
  /// so the two names can be styled: (before, terms, between, privacy, after).
  (String, String, String, String, String) get continueTerms => switch (lang) {
    AppLang.en => (
      'By continuing you accept the ',
      'Terms',
      ' and ',
      'Privacy policy',
      '.',
    ),
    AppLang.uz => (
      'Davom etib, siz ',
      'Shartlar',
      ' va ',
      'Maxfiylik siyosati',
      'ni qabul qilasiz.',
    ),
    AppLang.ru => (
      'Продолжая, вы принимаете ',
      'Условия',
      ' и ',
      'Политику конфиденциальности',
      '.',
    ),
  };

  // ---- Shell ----------------------------------------------------------------

  String get tabHome => _t('Home', 'Asosiy', 'Главная');
  String get tabCart => _t('Cart', 'Savat', 'Корзина');
  String get tabSaved => _t('Saved', 'Saqlangan', 'Избранное');
  String get tabProfile => _t('Profile', 'Profil', 'Профиль');
  String notAcceptedBanner(String orderId) => _t(
    'The café could not accept order #$orderId.',
    "Kofexona #$orderId buyurtmani qabul qila olmadi.",
    'Кофейня не смогла принять заказ #$orderId.',
  );

  // ---- Home -----------------------------------------------------------------

  String added(String name) =>
      _t('Added $name', "$name qo'shildi", '$name добавлен в корзину');
  String addedQty(int qty, String name) => qty > 1
      ? _t(
          'Added $qty × $name',
          "$qty × $name qo'shildi",
          '$qty × $name добавлено в корзину',
        )
      : added(name);
  String get all => _t('All', 'Hammasi', 'Все');
  String get topPicks => _t('Top picks', 'Tavsiya etamiz', 'Рекомендуем');
  String get results => _t('Results', 'Natijalar', 'Результаты');
  String get allDrinks => _t('All drinks', 'Barcha ichimliklar', 'Все напитки');
  String get nothingMatches => _t(
    'Nothing matches that.',
    'Hech narsa topilmadi.',
    'Ничего не найдено.',
  );
  String get hello => _t('Hello,', 'Salom,', 'Привет,');
  String get welcome => _t('Welcome', 'Xush kelibsiz', 'Добро пожаловать');
  String get noNotifications => _t(
    'No new notifications',
    "Yangi bildirishnomalar yo'q",
    'Новых уведомлений нет',
  );
  String get notificationsOn => _t(
    'Notifications on',
    'Bildirishnomalar yoqildi',
    'Уведомления включены',
  );
  String get notificationsOff => _t(
    'Notifications off',
    "Bildirishnomalar o'chirildi",
    'Уведомления выключены',
  );
  String get chooseBranchForOrder => _t(
    'Choose a pickup branch for your order',
    'Buyurtmani olib ketish uchun filialni tanlang',
    'Выберите кофейню, где заберёте заказ',
  );
  String get pickupAt => _t('PICKUP AT', 'OLIB KETISH JOYI', 'ГДЕ ЗАБРАТЬ');
  String openUntil(String time) =>
      _t('Open · until $time', 'Ochiq · $time gacha', 'Открыто · до $time');
  String closedOpensAt(String time) => _t(
    'Closed · opens $time',
    'Yopiq · $time da ochiladi',
    'Закрыто · откроется в $time',
  );
  String get readyForPickup =>
      _t('Ready for pickup', 'Olib ketishga tayyor', 'Готов к выдаче');
  String get waitingForCafe =>
      _t('Waiting for café', 'Kofexona kutilmoqda', 'Ждём кофейню');
  String get beingPrepared =>
      _t('Being prepared', 'Tayyorlanmoqda', 'Готовится');
  String orderAt(String id, String branch) => _t(
    'Order #$id · $branch',
    'Buyurtma #$id · $branch',
    'Заказ #$id · $branch',
  );
  String get search => _t('Search...', 'Qidirish...', 'Поиск...');
  String itemCount(int n) => switch (lang) {
    AppLang.en => '$n ${n == 1 ? 'item' : 'items'}',
    AppLang.uz => '$n ta',
    AppLang.ru => '$n ${_ruPlural(n, 'позиция', 'позиции', 'позиций')}',
  };
  String savedCount(int n) => switch (lang) {
    AppLang.en => '$n ${n == 1 ? 'drink' : 'drinks'} saved',
    AppLang.uz => '$n ta ichimlik saqlangan',
    AppLang.ru => 'Сохранено: $n',
  };
  String orderCount(int n) => switch (lang) {
    AppLang.en => '$n ${n == 1 ? 'order' : 'orders'}',
    AppLang.uz => '$n ta buyurtma',
    AppLang.ru => '$n ${_ruPlural(n, 'заказ', 'заказа', 'заказов')}',
  };
  String get filtersSoon =>
      _t('Filters coming soon', 'Filtrlar tez orada', 'Фильтры скоро появятся');

  // ---- Item detail ----------------------------------------------------------

  String get roast => _t('Roast', 'Qovurilish', 'Обжарка');
  String get origin => _t('Origin', 'Kelib chiqishi', 'Происхождение');
  String get caffeine => _t('Caffeine', 'Kofein', 'Кофеин');
  String get calories => _t('Calories', 'Kaloriya', 'Калории');
  String get prep => _t('Prep', 'Tayyorlash', 'Приготовление');
  String mg(int n) => _t('$n mg', '$n mg', '$n мг');
  String kcal(int n) => _t('$n kcal', '$n kkal', '$n ккал');
  String minutes(int n) => _t('$n min', '$n daq', '$n мин');
  String get details => _t('DETAILS', "MA'LUMOT", 'ПОДРОБНОСТИ');
  String get ingredientsTitle => _t('Ingredients', 'Tarkibi', 'Состав');
  String addToOrder(String price) => _t(
    'Add to order · $price',
    "Buyurtmaga qo'shish · $price",
    'В заказ · $price',
  );

  // ---- Favorites ------------------------------------------------------------

  String get favorites => _t('Favorites', 'Sevimlilar', 'Избранное');
  String get favoritesEmpty => _t(
    'Tap the heart on a drink and it will show up here for a quick reorder.',
    "Ichimlikdagi yurakchani bosing — u tez qayta buyurtma berish uchun shu yerda paydo bo'ladi.",
    'Нажмите на сердечко у напитка — он появится здесь, чтобы быстро заказать снова.',
  );
  String reorder(String price) =>
      _t('Reorder $price', 'Yana buyurtma · $price', 'Заказать снова · $price');

  // ---- Cart -----------------------------------------------------------------

  String get yourOrder => _t('Your order', 'Buyurtmangiz', 'Ваш заказ');
  String get preparedAtLabel =>
      _t('Prepared at', 'Tayyorlanadigan joy', 'Где приготовят');
  String preparedAt(String branch) => _t(
    'Prepared at $branch',
    '$branch da tayyorlanadi',
    'Приготовят в $branch',
  );
  String get closedNow =>
      _t('Closed right now', 'Hozir yopiq', 'Сейчас закрыто');
  String openUntilShort(String time) =>
      _t('Open until $time', '$time gacha ochiq', 'Открыто до $time');
  String get chooseBranch =>
      _t('Choose a branch', 'Filialni tanlang', 'Выберите кофейню');
  String get nameForOrder =>
      _t('NAME FOR THE ORDER', 'BUYURTMA UCHUN ISM', 'ИМЯ ДЛЯ ЗАКАЗА');
  String get nameHint => _t('Jamshid', 'Jamshid', 'Джамшид');
  String get phoneOptional =>
      _t('PHONE (OPTIONAL)', 'TELEFON (IXTIYORIY)', 'ТЕЛЕФОН (НЕОБЯЗАТЕЛЬНО)');
  String get items => _t('Items', 'Mahsulotlar', 'Позиций');
  String get size => _t('Size', 'Hajmi', 'Размер');
  String get inYourOrder =>
      _t('In your order', 'Buyurtmangizda', 'В вашем заказе');
  String get pickAnotherSize => _t(
    'Pick another size to add it too.',
    "Boshqa hajmni tanlab, uni ham qo'shishingiz mumkin.",
    'Выберите другой размер, чтобы добавить и его.',
  );
  String pcs(int n) => _t('$n pcs', '$n ta', '$n шт.');
  String ml(int n) => _t('$n ml', '$n ml', '$n мл');
  String get sweetness => _t('Sweetness', 'Shirinligi', 'Сладость');
  String get sugar => _t('Sugar', 'Shakar', 'Сахар');
  String get sugarNone => _t('None', 'Shakarsiz', 'Без сахара');
  String get sugarLess => _t('Less', 'Kam', 'Меньше');
  String get sugarRegular => _t('Regular', 'Oddiy', 'Обычно');
  String get sugarMore => _t('More', "Ko'p", 'Больше');
  String get options => _t('Options', 'Tanlovlar', 'Опции');
  String get saveAsUsual => _t(
    'Save as my "usual"',
    '«Odatdagidek» qilib saqlash',
    'Сохранить как «обычный»',
  );
  String get saveAsUsualBody => _t(
    'Order it again in one tap later',
    'Keyin bir bosishda buyurtma bering',
    'Потом закажете в одно касание',
  );
  String get usualSaved => _t(
    'Saved as your usual',
    'Odatdagidek saqlandi',
    'Сохранено как обычный',
  );
  String get drinkNoteHint => _t(
    'Not too hot, please',
    'Juda issiq emas, iltimos',
    'Не очень горячий, пожалуйста',
  );
  String get aboutDrink =>
      _t('About this drink', 'Ichimlik haqida', 'О напитке');
  String get placeOrderShort =>
      _t('Place order', 'Buyurtma berish', 'Оформить заказ');
  String get addMore => _t('Add more', "Yana qo'shish", 'Добавить ещё');

  // ---- Pickup time (docs/pickup-time.md) ----
  String get pickupTitle => _t(
    'When will you pick it up?',
    'Qachon olib ketasiz?',
    'Когда заберёте?',
  );
  String get pickupNow => _t('Now', 'Hozir', 'Сейчас');
  String pickupInMin(int m) => _t('in $m min', '$m daq keyin', 'через $m мин');
  String pickupHintNow(String t) => _t(
    'The barista starts now · ready at $t',
    'Barista hozir boshlaydi · $t da tayyor',
    'Бариста начнёт сейчас · готово к $t',
  );
  String pickupHintLater(String t) => _t(
    'The barista times it to be ready at $t',
    'Barista $t ga tayyorlab qo\'yadi',
    'Бариста приготовит к $t',
  );
  String get pickupLabel => _t('Pickup', 'Olib ketish', 'Получение');
  String pickupReadyAt(String t) => _t(
    'Ready at about $t',
    'Taxminan $t da tayyor',
    'Будет готово примерно к $t',
  );
  String pickupScheduledAt(String t) =>
      _t('Pick up at $t', '$t da olib ketasiz', 'Заберёте в $t');
  String get done => _t('Done', 'Tayyor', 'Готово');
  String get clearCartTitle =>
      _t('Clear the cart?', 'Savat tozalansinmi?', 'Очистить корзину?');
  String get clearCartBody => _t(
    'Every drink in it will be removed.',
    "Undagi barcha ichimliklar o'chiriladi.",
    'Все напитки из неё будут удалены.',
  );
  String get clear => _t('Clear', 'Tozalash', 'Очистить');

  /// "By swiping you accept the [Terms] and [Privacy policy].", in pieces so
  /// the two names can be links: (before, terms, between, privacy, after).
  (String, String, String, String, String) get swipeTerms => switch (lang) {
    AppLang.en => (
      'By swiping you accept the ',
      'Terms',
      ' and ',
      'Privacy policy',
      '.',
    ),
    AppLang.uz => (
      'Surib, siz ',
      'Shartlar',
      ' va ',
      'Maxfiylik siyosati',
      'ni qabul qilasiz.',
    ),
    AppLang.ru => (
      'Проводя, вы принимаете ',
      'Условия',
      ' и ',
      'Политику конфиденциальности',
      '.',
    ),
  };
  String placeOrder(String price) => _t(
    'Place order · $price',
    'Buyurtma berish · $price',
    'Оформить заказ · $price',
  );
  String each(String price) =>
      _t('$price each', 'donasi $price', '$price за шт.');
  String get cartEmptyTitle =>
      _t('Nothing here yet', "Hozircha bo'sh", 'Пока пусто');
  String get cartEmptyBody => _t(
    'Add a drink from the menu and it will wait for you here.',
    "Menyudan ichimlik qo'shing — u shu yerda kutib turadi.",
    'Добавьте напиток из меню — он будет ждать вас здесь.',
  );
  String get browseDrinks =>
      _t('Browse drinks', "Ichimliklarni ko'rish", 'Смотреть напитки');
  String unavailable(String name) => _t(
    '$name is not available right now, so it is not in your total.',
    "$name hozir mavjud emas, shuning uchun jamiga kiritilmadi.",
    '$name сейчас недоступен, поэтому не входит в сумму.',
  );
  String notAtBranch(String name, String branch) => _t(
    '$name is not sold at $branch, so it is not in your total.',
    "$name $branch filialida sotilmaydi, shuning uchun jamiga kiritilmadi.",
    '$name не продаётся в филиале $branch, поэтому не входит в сумму.',
  );
  String get removeUnavailable => _t('Remove', "Olib tashlash", 'Убрать');
  String branchSwitched(String branch, int repriced, int notSold) {
    final parts = <String>[
      if (repriced > 0)
        _t(
          repriced == 1
              ? '1 item has a different price'
              : '$repriced items have different prices',
          '$repriced ta mahsulot narxi boshqacha',
          repriced == 1
              ? '1 позиция по другой цене'
              : 'Позиций по другой цене: $repriced',
        ),
      if (notSold > 0)
        _t(
          notSold == 1
              ? '1 item is not sold there'
              : '$notSold items are not sold there',
          '$notSold ta mahsulot u yerda sotilmaydi',
          notSold == 1
              ? '1 позиция там не продаётся'
              : 'Там не продаётся позиций: $notSold',
        ),
    ];
    return _t(
          'Now ordering from $branch',
          'Endi $branch filialidan',
          'Теперь заказ в $branch',
        ) +
        (parts.isEmpty ? '.' : ': ${parts.join(', ')}.');
  }

  String get pricesMayDiffer => _t(
    'Prices can differ from branch to branch.',
    "Narxlar filialga qarab farq qilishi mumkin.",
    'Цены в филиалах могут отличаться.',
  );
  String get ourBranches =>
      _t('Our coffee shops', 'Bizning qahvaxonalar', 'Наши кофейни');
  String branchCount(int n) => switch (lang) {
    AppLang.uz => '$n ta filial',
    AppLang.ru =>
      '$n ${n % 10 == 1 && n % 100 != 11
          ? 'филиал'
          : (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20))
          ? 'филиала'
          : 'филиалов'}',
    _ => n == 1 ? '1 branch' : '$n branches',
  };

  /// Screen-reader label for a banner that has no description of its own.
  String bannerOf(int i, int n) =>
      _t('Banner $i of $n', 'Banner $i / $n', 'Баннер $i из $n');
  String get topSellers =>
      _t('Top sellers', "Eng ko'p sotilganlar", 'Хиты продаж');
  String get pickedForYou => _t(
    'Picked for you today',
    'Bugun siz uchun tanlandi',
    'Выбрано для вас сегодня',
  );
  String get topBadge => _t('Top', 'Top', 'Хит');
  String get yourPickup => _t('Your pickup', 'Sizning filial', 'Ваш филиал');
  String get aboutBranch => _t('About', 'Filial haqida', 'О филиале');

  // ---- Branches map (docs/mobile-map-section.md) ----------------------------
  String get branchesOnMap =>
      _t('Branches on the map', 'Filiallar xaritada', 'Кофейни на карте');
  String get branchesOnMapSubtitle => _t(
    'Find the nearest coffee shop',
    'Eng yaqin qahvaxonani toping',
    'Найдите ближайшую кофейню',
  );
  String get directions => _t('Directions', "Yo'nalish", 'Маршрут');
  String get openBranchPage =>
      _t('Open branch', 'Filialni ochish', 'Открыть кофейню');
  String get mapNoBranches => _t(
    'No branch has a location on the map yet.',
    "Hali hech bir filialning xaritadagi joylashuvi yo'q.",
    'Пока ни у одной кофейни нет точки на карте.',
  );
  String get showAllBranches =>
      _t('Show all', "Hammasini ko'rsatish", 'Показать все');
  String get myLocation =>
      _t('My location', 'Mening joylashuvim', 'Моё местоположение');
  String get allowLocation => _t(
    'Allow location for Robusta to see where you are on the map.',
    "Xaritada qayerda ekaningizni ko'rish uchun Robusta'ga joylashuvga ruxsat bering.",
    'Чтобы видеть себя на карте, разрешите Robusta доступ к геолокации.',
  );
  String get locationOff => _t(
    'Location is turned off on your phone.',
    "Telefoningizda joylashuv o'chirilgan.",
    'На телефоне выключена геолокация.',
  );
  String get locationNotFound => _t(
    "Couldn't find your location. Try again.",
    "Joylashuvingizni aniqlab bo'lmadi. Qayta urinib ko'ring.",
    'Не удалось определить, где вы. Попробуйте ещё раз.',
  );
  String get openSettings => _t('Settings', 'Sozlamalar', 'Настройки');
  String get branchMenuTitle =>
      _t('Menu here', 'Bu yerdagi menyu', 'Меню здесь');
  String get orderFromHere =>
      _t('Order from here', 'Shu yerdan buyurtma', 'Заказать здесь');
  String orderHereTitle(String branch) => _t(
    'Order from $branch?',
    '$branch filialidan buyurtma berasizmi?',
    'Заказать в «$branch»?',
  );
  String get orderHereBody => _t(
    'Your cart moves to this café and your order will be made and picked up here. '
        'Prices follow this café, and anything it does not sell is set aside.',
    "Savatingiz shu kofexonaga o'tadi, buyurtmangiz shu yerda tayyorlanadi va shu yerdan olinadi. "
        "Narxlar shu kofexonaniki bo'ladi, bu yerda sotilmaydigan mahsulotlar chetga olinadi.",
    'Корзина перейдёт в эту кофейню: заказ приготовят и выдадут здесь. '
        'Цены будут этой кофейни, а то, чего здесь нет, отложим в сторону.',
  );
  String get confirmOrderHere =>
      _t('Yes, order here', 'Ha, shu yerdan', 'Да, заказать здесь');
  String get orderingFromHere => _t(
    'Your order is made here',
    'Buyurtmangiz shu yerda tayyorlanadi',
    'Ваш заказ готовят здесь',
  );
  String get branchMenuEmpty => _t(
    'Nothing on the menu here right now.',
    "Hozir bu yerda menyuda hech narsa yo'q.",
    'Сейчас здесь в меню ничего нет.',
  );
  String get addToPickBranch => _t(
    'Add something to your cart to order from here.',
    "Bu yerdan buyurtma berish uchun savatga biror narsa qo'shing.",
    'Добавьте что-нибудь в корзину, чтобы заказать здесь.',
  );
  String get cartChanged => _t(
    'Your cart changed, so we did not place the order. Check it and confirm again.',
    "Savatingiz o'zgardi, shuning uchun buyurtma berilmadi. Tekshirib, qayta tasdiqlang.",
    'Корзина изменилась, поэтому заказ не оформлен. Проверьте её и подтвердите снова.',
  );
  String get branchClosed => _t(
    'That branch is closed right now. Pick another store or try later.',
    "Bu filial hozir yopiq. Boshqasini tanlang yoki keyinroq urinib ko'ring.",
    'Эта кофейня сейчас закрыта. Выберите другую или попробуйте позже.',
  );
  String get branchGone => _t(
    'That branch is no longer available. Pick another store.',
    'Bu filial endi mavjud emas. Boshqasini tanlang.',
    'Эта кофейня больше недоступна. Выберите другую.',
  );
  String get branchRequired => _t(
    'Choose a pickup branch first.',
    'Avval olib ketish filialini tanlang.',
    'Сначала выберите кофейню.',
  );
  String get cartEmpty =>
      _t('Your cart is empty.', "Savatingiz bo'sh.", 'Ваша корзина пуста.');
  String get nameRequired => _t(
    'Add your name so the barista can call it.',
    'Barista chaqirishi uchun ismingizni yozing.',
    'Укажите имя, чтобы бариста мог вас позвать.',
  );
  String orderRateLimited(int seconds) => _t(
    'You have ordered a lot lately. Try again in ${seconds}s.',
    "Yaqinda juda ko'p buyurtma berdingiz. $seconds soniyadan so'ng urinib ko'ring.",
    'Вы недавно сделали много заказов. Повторите через $seconds с.',
  );

  // ---- Branches -------------------------------------------------------------

  String get pickupStore =>
      _t('Pickup store', 'Olib ketish filiali', 'Кофейня для самовывоза');

  // ---- Orders ---------------------------------------------------------------

  String get orderHistory =>
      _t('Order history', 'Buyurtmalar tarixi', 'История заказов');
  String get noOrders =>
      _t('No orders yet.', "Hozircha buyurtmalar yo'q.", 'Заказов пока нет.');
  String get stillWaitingForCafe => _t(
    'Still waiting for the café…',
    'Kofexona javobi hali kutilmoqda…',
    'Всё ещё ждём ответа кофейни…',
  );
  String leftToAccept(String countdown) => _t(
    '$countdown left for the café to accept',
    'Kofexona qabul qilishiga $countdown qoldi',
    'У кофейни осталось $countdown, чтобы принять заказ',
  );
  String get waitingForAcceptance => _t(
    'Waiting for the café to accept your order…',
    'Kofexona buyurtmangizni qabul qilishi kutilmoqda…',
    'Ждём, когда кофейня примет ваш заказ…',
  );
  String get reconnecting =>
      _t('Reconnecting…', 'Qayta ulanmoqda…', 'Переподключение…');
  String get stillWaiting =>
      _t('Still waiting…', 'Hali kutilmoqda…', 'Всё ещё ждём…');
  String get canLeave => _t(
    'You can leave this screen. Your order keeps waiting.',
    'Bu ekrandan chiqishingiz mumkin. Buyurtmangiz kutishda davom etadi.',
    'Можно уйти с этого экрана — заказ продолжит ждать.',
  );
  String get cafeTimedOut => _t(
    "The café didn't respond in time. Please try your order again.",
    "Kofexona o'z vaqtida javob bermadi. Buyurtmani qaytadan bering.",
    'Кофейня не ответила вовремя. Попробуйте оформить заказ ещё раз.',
  );
  String get cafeDeclined => _t(
    "The café couldn't accept your order.",
    'Kofexona buyurtmangizni qabul qila olmadi.',
    'Кофейня не смогла принять ваш заказ.',
  );
  String get itemsBackInCart => _t(
    'Your items are back in your cart, so you can check them and place the order again.',
    'Mahsulotlar savatingizga qaytarildi — tekshirib, buyurtmani qayta berishingiz mumkin.',
    'Позиции вернулись в корзину — проверьте их и оформите заказ снова.',
  );
  String get backToMenu =>
      _t('Back to menu', 'Menyuga qaytish', 'Вернуться в меню');
  String get notifyTitle => _t(
    'Get notified about your order?',
    'Buyurtma haqida xabar olasizmi?',
    'Получать уведомления о заказе?',
  );
  String get notifyBody => _t(
    'We will let you know when the café confirms it, when it is ready '
        'for pickup, and if anything changes. This screen keeps up either way.',
    'Kofexona tasdiqlaganda, buyurtma tayyor bo\'lganda va biror narsa '
        "o'zgarsa, xabar beramiz. Bu ekran baribir yangilanib turadi.",
    'Сообщим, когда кофейня подтвердит заказ, когда он будет готов '
        'и если что-то изменится. Этот экран обновляется в любом случае.',
  );
  String get notNow => _t('Not now', 'Hozir emas', 'Не сейчас');
  String get notifyMe => _t('Notify me', 'Xabar berilsin', 'Уведомлять');
  String get kickerAccepted => _t('ACCEPTED', 'QABUL QILINDI', 'ПРИНЯТ');
  String get kickerPlaced =>
      _t('ORDER PLACED', 'BUYURTMA BERILDI', 'ЗАКАЗ ОФОРМЛЕН');
  String orderNumber(String id) =>
      _t('Order #$id', 'Buyurtma #$id', 'Заказ #$id');
  String get yourDrinks =>
      _t('YOUR DRINKS', 'ICHIMLIKLARINGIZ', 'ВАШИ НАПИТКИ');
  String get yourNote => _t('YOUR NOTE', 'IZOHINGIZ', 'ВАШ КОММЕНТАРИЙ');
  String get signUpForPoints => _t(
    'Sign up to earn points',
    "Ball to'plash uchun ro'yxatdan o'ting",
    'Зарегистрируйтесь, чтобы копить баллы',
  );
  String get guestNoPoints => _t(
    'Guest orders do not earn points. Sign up with your number and this order stays in your history on every device.',
    "Mehmon buyurtmalariga ball berilmaydi. Raqamingiz bilan ro'yxatdan o'ting — bu buyurtma barcha qurilmalaringizdagi tarixda qoladi.",
    'За гостевые заказы баллы не начисляются. Зарегистрируйтесь по номеру — и этот заказ сохранится в истории на всех устройствах.',
  );
  String get stepConfirmed => _t('Confirmed', 'Tasdiqlandi', 'Подтверждён');
  String get stepReady => _t('Ready', 'Tayyor', 'Готов');
  String get stepPickedUp => _t('Picked up', 'Olib ketildi', 'Получен');

  /// The status card's headline and detail line for each step.
  (String, String) statusCard(
    String status,
    String branch,
    String pickedUpAt,
  ) => switch (status) {
    'pending' => (
      _t('Waiting for the café', 'Kofexona kutilmoqda', 'Ждём кофейню'),
      _t(
        '$branch has not accepted it yet.',
        '$branch hali qabul qilmadi.',
        '$branch ещё не принял заказ.',
      ),
    ),
    'new' => (
      _t(
        'Confirmed — being prepared',
        'Tasdiqlandi — tayyorlanmoqda',
        'Подтверждён — готовится',
      ),
      _t(
        'The counter at $branch has your order.',
        'Buyurtmangiz $branch peshtaxtasida.',
        'Ваш заказ уже у стойки в $branch.',
      ),
    ),
    'ready' => (
      readyForPickup,
      _t(
        'Come to the counter at $branch.',
        '$branch peshtaxtasiga keling.',
        'Подойдите к стойке в $branch.',
      ),
    ),
    'completed' => (
      _t(
        'Picked up — enjoy your order',
        'Olib ketildi — yoqimli ishtaha',
        'Получен — приятного аппетита',
      ),
      _t(
        'Picked up at $pickedUpAt.',
        'Olib ketilgan vaqt: $pickedUpAt.',
        'Получен $pickedUpAt.',
      ),
    ),
    _ => (
      _t('Order cancelled', 'Buyurtma bekor qilindi', 'Заказ отменён'),
      _t(
        'Ask the store if you have questions.',
        "Savollaringiz bo'lsa, filialga murojaat qiling.",
        'Если есть вопросы, обратитесь в кофейню.',
      ),
    ),
  };

  // ---- Profile --------------------------------------------------------------

  String get guest => _t('Guest', 'Mehmon', 'Гость');
  String get orderingWithoutAccount => _t(
    'Ordering without an account',
    'Akkauntsiz buyurtma',
    'Заказы без аккаунта',
  );
  String since(int year) =>
      _t('since $year', '$year yildan beri', 'с $year года');
  String get statOrders => _t('Orders', 'Buyurtmalar', 'Заказы');
  String get statInProgress => _t('In progress', 'Jarayonda', 'В работе');
  String get statSaved => _t('Saved', 'Saqlangan', 'Избранное');
  String get earnPointsTitle => _t(
    'Earn points on every order',
    "Har bir buyurtmadan ball to'plang",
    'Копите баллы за каждый заказ',
  );
  String get earnPointsBody => _t(
    'Sign up with your number to collect points and keep your order history on every device. Your cart and past orders come with you.',
    "Ball to'plash va buyurtmalar tarixini barcha qurilmalarda saqlash uchun raqamingiz bilan ro'yxatdan o'ting. Savatingiz va avvalgi buyurtmalaringiz saqlanib qoladi.",
    'Зарегистрируйтесь по номеру, чтобы копить баллы и видеть историю заказов на всех устройствах. Корзина и прошлые заказы сохранятся.',
  );
  String get signUpOrSignIn => _t(
    'Sign up or sign in',
    "Ro'yxatdan o'tish yoki kirish",
    'Регистрация или вход',
  );
  String get yourDetails =>
      _t('Your details', "Ma'lumotlaringiz", 'Ваши данные');
  // ---- Profile settings and sheets -----------------------------------------

  String get notifications =>
      _t('Notifications', 'Bildirishnomalar', 'Уведомления');
  String get whenCoffeeReady => _t(
    'When your coffee is ready',
    "Qahva tayyor bo'lganda",
    'Когда кофе готов',
  );
  String get payment => _t('Payment', "To'lov", 'Оплата');
  String get payAtBranch =>
      _t('Pay at the branch', "Filialda to'laysiz", 'Оплата в кофейне');
  String get payAtBranchBody => _t(
    'You pay when you collect your order. The app does not take payments.',
    "Buyurtmani olib ketayotganda to'laysiz. Ilova to'lov qabul qilmaydi.",
    'Вы платите, когда забираете заказ. Приложение не принимает оплату.',
  );
  String get help => _t('Help', 'Yordam', 'Помощь');
  String get helpSubtitle => _t(
    'Questions, problems, contact',
    'Savollar, muammolar, aloqa',
    'Вопросы, проблемы, связь',
  );
  String get reportProblem => _t(
    'Report a problem',
    'Muammo haqida xabar berish',
    'Сообщить о проблеме',
  );
  String get terms => _t('Terms', 'Shartlar', 'Условия');
  String get privacyPolicy =>
      _t('Privacy policy', 'Maxfiylik siyosati', 'Политика конфиденциальности');
  String get notAvailableYet =>
      _t('Not available yet.', 'Hozircha mavjud emas.', 'Пока недоступно.');
  String get couldNotOpen => _t(
    "Couldn't open it on this phone.",
    "Bu telefonda ochib bo'lmadi.",
    'Не удалось открыть на этом телефоне.',
  );

  String get orderReadyAlerts => _t(
    'Order ready alerts',
    'Buyurtma bildirishnomalari',
    'Уведомления о заказе',
  );
  String get allowNotifications => _t(
    'Allow notifications for Robusta in your phone settings to get these.',
    'Ularni olish uchun telefon sozlamalarida Robusta bildirishnomalariga ruxsat bering.',
    'Чтобы получать их, разрешите уведомления для Robusta в настройках телефона.',
  );
  String get signOut => _t('Sign out', 'Chiqish', 'Выйти');
  String get signOutTitle => _t('Sign out?', 'Chiqasizmi?', 'Выйти?');
  String get signOutBody => _t(
    'This signs you out on all your devices. You can sign back in with a text code.',
    'Barcha qurilmalaringizdan chiqasiz. SMS kod orqali qayta kirishingiz mumkin.',
    'Вы выйдете на всех устройствах. Войти снова можно по коду из SMS.',
  );
  String get deleteAccount =>
      _t('Delete account', "Akkauntni o'chirish", 'Удалить аккаунт');
  String get deleteTitle => _t(
    'Delete your account?',
    "Akkauntingiz o'chirilsinmi?",
    'Удалить аккаунт?',
  );
  String get deleteBody => _t(
    'Your profile and cart are removed and this cannot be undone. Orders you already placed and your points record stay with the store.',
    "Profilingiz va savatingiz o'chiriladi, buni qaytarib bo'lmaydi. Berilgan buyurtmalar va ballaringiz yozuvi filialda saqlanib qoladi.",
    'Профиль и корзина будут удалены без возможности восстановления. Уже оформленные заказы и запись о ваших баллах останутся в кофейне.',
  );
  String get delete => _t('Delete', "O'chirish", 'Удалить');

  // ---- Sign in --------------------------------------------------------------

  String get signUp => _t('Sign up', "Ro'yxatdan o'tish", 'Регистрация');
  String get signInOrSignUp => _t(
    'Sign in or sign up',
    "Kirish yoki ro'yxatdan o'tish",
    'Вход или регистрация',
  );
  String get phoneIntro => _t(
    'Enter your number and we will text you a code. Your cart and orders come with you, and every order earns points.',
    "Raqamingizni kiriting — SMS orqali kod yuboramiz. Savat va buyurtmalaringiz saqlanadi, har bir buyurtma ball keltiradi.",
    'Введите номер — мы пришлём код в SMS. Корзина и заказы сохранятся, а каждый заказ приносит баллы.',
  );
  String get phone => _t('Phone', 'Telefon', 'Телефон');
  String get phoneInvalid => _t(
    'Enter the whole phone number, 9 digits after +998.',
    "Telefon raqamini to'liq kiriting: +998 dan keyin 9 ta raqam.",
    'Введите номер полностью: 9 цифр после +998.',
  );
  String get sendCode => _t('Send code', 'Kod yuborish', 'Отправить код');
  String get checkTexts =>
      _t('Check your texts', "SMS'ni tekshiring", 'Проверьте SMS');
  String codeSentTo(String phone) => _t(
    'We sent a 6-digit code to $phone.',
    '$phone raqamiga 6 xonali kod yubordik.',
    'Мы отправили 6-значный код на $phone.',
  );
  String get code => _t('Code', 'Kod', 'Код');
  String get devCode => _t(
    'Dev code (prefilled — debug build only)',
    "Dev kod (avtomatik to'ldirilgan — faqat debug)",
    'Dev-код (подставлен — только в debug-сборке)',
  );
  String get verify => _t('Verify', 'Tasdiqlash', 'Подтвердить');
  String resendIn(int seconds) => _t(
    'Resend code in ${seconds}s',
    'Kodni $seconds soniyadan so\'ng qayta yuborish',
    'Отправить снова через $seconds с',
  );
  String get resendCode =>
      _t('Resend code', 'Kodni qayta yuborish', 'Отправить код снова');
  String get newCodeSent =>
      _t('New code sent.', 'Yangi kod yuborildi.', 'Новый код отправлен.');
  String codeWrong(int? attemptsLeft) {
    final base = _t(
      'That code is not right.',
      "Kod noto'g'ri.",
      'Неверный код.',
    );
    if (attemptsLeft == null) return base;
    return '$base ${_t('$attemptsLeft attempts left.', '$attemptsLeft ta urinish qoldi.', 'Осталось попыток: $attemptsLeft.')}';
  }

  String get codeExpired => _t(
    'That code has expired. Request a new one.',
    "Kod muddati o'tdi. Yangisini so'rang.",
    'Срок действия кода истёк. Запросите новый.',
  );

  // ---- Profile setup --------------------------------------------------------

  String get makeItYours =>
      _t('Make it yours', "O'zingizga moslang", 'Расскажите о себе');
  String get keepProfileUpToDate => _t(
    'Keep your profile up to date.',
    "Profilingizni yangilab turing.",
    'Поддерживайте профиль в актуальном состоянии.',
  );
  String get oneAccount => _t(
    'One account for orders, favorites and pickup times.',
    'Buyurtmalar, sevimlilar va olib ketish vaqtlari uchun bitta akkaunt.',
    'Один аккаунт для заказов, избранного и времени самовывоза.',
  );
  String get name => _t('Name', 'Ism', 'Имя');
  String get nameExample =>
      _t('Aziza Karimova', 'Aziza Karimova', 'Азиза Каримова');
  String get dateOfBirth => _t(
    'Date of birth (optional)',
    "Tug'ilgan sana (ixtiyoriy)",
    'Дата рождения (необязательно)',
  );
  String get save => _t('Save', 'Saqlash', 'Сохранить');
  String get continueLabel => _t('Continue', 'Davom etish', 'Продолжить');
  String get useDifferentNumber => _t(
    'Use a different number',
    'Boshqa raqamdan foydalanish',
    'Другой номер',
  );

  // ---- Shop (docs/products.md) ----------------------------------------------

  String get shop => _t('Shop', "Do'kon", 'Магазин');
  String get shopTitle => _t('Coffee to take home', 'Uyga kofe', 'Кофе домой');
  String get shopSubtitle => _t(
    'Beans, ground coffee and drip bags from the shelf',
    'Donacha, maydalangan kofe va drip-paketlar javondan',
    'Зерно, молотый кофе и дрип-пакеты с полки',
  );
  String get seeAll => _t('See all', 'Hammasi', 'Все');
  String get allCategories => _t('All', 'Hammasi', 'Все');
  String get shopEmpty => _t(
    'Nothing in the shop yet.',
    "Do'konda hozircha hech narsa yo'q.",
    'В магазине пока ничего нет.',
  );
  String fromPrice(String price) =>
      _t('from $price', '$price dan', 'от $price');
  String get soldOutHere =>
      _t('Out of stock here', 'Bu filialda tugagan', 'Нет в этом филиале');
  String get lowStock => _t('Only a few left', 'Kam qoldi', 'Осталось мало');
  String get pickBranchForStock => _t(
    'Choose a branch in the cart to see what it has.',
    "Filialda borligini ko'rish uchun savatda filialni tanlang.",
    'Выберите филиал в корзине, чтобы увидеть наличие.',
  );
  String get pack => _t('Pack', 'Qadoq', 'Упаковка');
  String get grind => _t('Grind', 'Maydalash', 'Помол');
  String get tasteNotes => _t('Taste notes', "Ta'm notalari", 'Вкусовые ноты');
  String get process => _t('Process', 'Ishlov usuli', 'Обработка');
  String get arabica => _t('Arabica', 'Arabika', 'Арабика');
  String get scaScore => _t('SCA score', 'SCA balli', 'Оценка SCA');
  String roastLevel(String wire) => switch (wire) {
    'Light' => _t('Light', 'Och', 'Светлая'),
    'Medium' => _t('Medium', "O'rtacha", 'Средняя'),
    'Dark' => _t('Dark', "To'q", 'Тёмная'),
    _ => wire,
  };
  String processName(String wire) => switch (wire) {
    'washed' => _t('Washed', 'Yuvilgan', 'Мытая'),
    'natural' => _t('Natural', 'Tabiiy', 'Натуральная'),
    'honey' => _t('Honey', 'Honey', 'Хани'),
    'anaerobic' => _t('Anaerobic', 'Anaerob', 'Анаэробная'),
    _ => wire,
  };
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
  String get whereInStock =>
      _t('Which branch has it?', 'Qaysi filialda bor?', 'Где есть в наличии?');
  String get noBranchHasIt => _t(
    'No branch has it right now.',
    "Hozir hech bir filialda yo'q.",
    'Сейчас нет ни в одном филиале.',
  );
  String get pickThisBranch =>
      _t('Order from here', 'Shu yerdan olish', 'Заказать отсюда');
  String get fromShelf => _t('From the shelf', 'Javondan', 'С полки');
  String outOfStock(String name) => _t(
    '$name is out of stock at this branch, so it is not in the total.',
    "$name bu filialda tugagan, shuning uchun summaga kirmaydi.",
    '$name нет в наличии в этом филиале, поэтому не входит в сумму.',
  );
  String get qtyLimited => _t(
    'The branch has fewer than you chose, so the quantity was lowered.',
    'Filialda siz tanlagandan kam bor, shuning uchun soni kamaytirildi.',
    'В филиале меньше, чем вы выбрали, поэтому количество уменьшено.',
  );
  String maxPerProduct(int n) => _t(
    'At most $n of one product per order.',
    "Bitta buyurtmada bir mahsulotdan ko'pi bilan $n ta.",
    'Не больше $n шт. одного товара в заказе.',
  );

  // ---- Notifications (local fallback) ---------------------------------------

  String get orderUpdated => _t(
    'Your order has been updated.',
    'Buyurtmangiz yangilandi.',
    'Ваш заказ обновлён.',
  );

  static String _ruPlural(int n, String one, String few, String many) {
    final mod10 = n % 10, mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return one;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
    return many;
  }
}

extension StringsContext on BuildContext {
  S get s => S.of(this);
}
