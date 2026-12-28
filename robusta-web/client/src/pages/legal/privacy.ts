import type { LegalDoc, LegalText } from './legalDoc';

/**
 * The privacy policy text, one full copy per language. It lives here rather
 * than in the i18n dictionaries because it is a document, not interface copy.
 *
 * Keep it true to what the code does: if the app starts collecting something
 * new (location, email, payments…), this page has to say so before it ships.
 */

/** Shown as "last updated"; bump it whenever the text below changes. */
const UPDATED = '2026-12-28';

const en: LegalDoc = {
  title: 'Privacy policy',
  updatedLabel: 'Last updated',
  intro:
    'This policy explains what personal data Robusta collects through the Robusta mobile app and the website robusta.uz, why we collect it, and what you can do about it. Robusta is a chain of coffee shops in Uzbekistan; "we" in this policy means Robusta.',
  sections: [
    {
      heading: 'What we collect',
      list: [
        'Phone number — to sign you in with a one-time SMS code and to link your orders to your loyalty points.',
        'Name — entered on your profile so the barista can call your order. Date of birth, if you choose to add it — so we can congratulate you on your birthday.',
        'Orders and cart — the items, branch, total, any note you add, and when the order was placed, accepted, ready and collected.',
        'Device information for notifications — a push token, a random device id, the platform (Android or iOS) and the app language, so we can tell you when your order is ready.',
        'If you order as a guest, the name (and optional phone number) you enter at checkout. Guest phone numbers are not verified and are not used for loyalty points.',
      ],
      paragraphs: [
        'If you tap “My location” on the branch map and allow it, the app uses your phone’s location to show where you are on the map while the map is open. This happens on your phone: we do not receive or store your location. You can turn this off at any time in your phone’s settings.',
        'We do not collect your location, contacts, photos or payment card details, and we do not show ads.',
      ],
    },
    {
      heading: 'How we use it',
      list: [
        'To take, prepare and hand over your orders at the branch you chose.',
        'To keep your loyalty balance at each branch.',
        'To send order-status notifications and SMS sign-in codes.',
        'To protect the service — for example, limiting how often sign-in codes can be requested.',
      ],
    },
    {
      heading: 'Who we share it with',
      paragraphs: [
        'We do not sell your personal data. We share it only with the services that make the app work: an SMS provider that delivers sign-in codes, and Google Firebase Cloud Messaging, which delivers push notifications. The branch map in the app is provided by Yandex MapKit: when you open it, your device loads map tiles from Yandex, which receives the technical data any such request carries (such as your IP address and device type) under the Yandex Maps terms of use. We do not send your location to Yandex, but it can see which area of the map is being loaded, including the area around you if you centre the map on yourself. Staff at the branch that prepares your order see your name, phone number and order. We may also disclose data when the law of the Republic of Uzbekistan requires it.',
      ],
    },
    {
      heading: 'How long we keep it',
      paragraphs: [
        'Your account is kept until you delete it. Guest carts are removed after 30 days. Order records are kept as part of the branch’s sales history even after an account is deleted, because we need them for accounting. The branch’s loyalty record for your phone number (your name and points there) is kept with them; you can ask us to remove it using the contacts below.',
      ],
    },
    {
      heading: 'Deleting your account',
      paragraphs: [
        'You can delete your account at any time in the app, under Profile → Delete account. This removes your account and cart and signs you out on every device. You can also ask us to delete it by writing to or calling us at the contacts below.',
      ],
    },
    {
      heading: 'Cookies and the website',
      paragraphs: [
        'The website uses a session cookie only to keep staff and owners signed in, and stores your language choice in your browser. It uses no advertising or tracking cookies.',
      ],
    },
    {
      heading: 'Your rights',
      paragraphs: [
        'Under the Law of the Republic of Uzbekistan “On Personal Data” you may ask what data we hold about you, ask us to correct or delete it, and withdraw your consent. Your data is stored on servers located in Uzbekistan.',
      ],
    },
    {
      heading: 'How we protect it',
      paragraphs: [
        'The app and website talk to our servers only over encrypted HTTPS connections. Sign-in tokens are kept in your phone’s secure storage, staff passwords are stored only as hashes, and only the staff of the branch handling your order can see it.',
      ],
    },
    {
      heading: 'Children',
      paragraphs: ['The app is not directed at children under 13, and we do not knowingly collect their data.'],
    },
    {
      heading: 'Changes to this policy',
      paragraphs: [
        'If we change this policy we will update the date at the top of this page, and for significant changes we will let you know in the app.',
      ],
    },
  ],
  contactHeading: 'Contact us',
  contactLabel: 'Questions about your data, or want it corrected or deleted? Get in touch — we usually reply within a few working days.',
  emailLabel: 'Email',
  phoneLabel: 'Phone',
  siteLabel: 'Website',
};

const ru: LegalDoc = {
  title: 'Политика конфиденциальности',
  updatedLabel: 'Обновлено',
  intro:
    'Эта политика объясняет, какие персональные данные Robusta собирает через мобильное приложение Robusta и сайт robusta.uz, зачем мы это делаем и как вы можете ими управлять. Robusta — сеть кофеен в Узбекистане; «мы» в этом документе означает Robusta.',
  sections: [
    {
      heading: 'Какие данные мы собираем',
      list: [
        'Номер телефона — чтобы вы могли войти по одноразовому SMS-коду и чтобы привязать заказы к вашим бонусным баллам.',
        'Имя — указывается в профиле, чтобы бариста мог назвать ваш заказ. Дата рождения, если вы решите её указать, — чтобы мы могли поздравить вас с днём рождения.',
        'Заказы и корзина — позиции, филиал, сумма, ваш комментарий и время, когда заказ оформлен, принят, готов и выдан.',
        'Данные устройства для уведомлений — push-токен, случайный идентификатор устройства, платформа (Android или iOS) и язык приложения, чтобы сообщить вам, что заказ готов.',
        'Если вы заказываете как гость — имя (и, по желанию, номер телефона), указанные при оформлении. Номер гостя не подтверждается и не используется для бонусных баллов.',
      ],
      paragraphs: [
        'Если вы нажмёте «Моё местоположение» на карте филиалов и дадите разрешение, приложение использует геолокацию телефона, чтобы показывать вас на карте, пока она открыта. Это происходит на вашем телефоне: мы не получаем и не храним ваше местоположение. Отключить доступ можно в любой момент в настройках телефона.',
        'Мы не собираем ваше местоположение, контакты, фотографии или данные банковских карт и не показываем рекламу.',
      ],
    },
    {
      heading: 'Как мы их используем',
      list: [
        'Чтобы принять, приготовить и выдать ваш заказ в выбранном филиале.',
        'Чтобы вести ваш бонусный баланс в каждом филиале.',
        'Чтобы отправлять уведомления о статусе заказа и SMS-коды для входа.',
        'Чтобы защищать сервис — например, ограничивать частоту запроса кодов входа.',
      ],
    },
    {
      heading: 'Кому мы их передаём',
      paragraphs: [
        'Мы не продаём ваши персональные данные. Мы передаём их только сервисам, без которых приложение не работает: SMS-провайдеру, который доставляет коды входа, и Google Firebase Cloud Messaging, который доставляет push-уведомления. Карта филиалов в приложении работает на Yandex MapKit: при её открытии устройство загружает карту с серверов Яндекса, которые получают обычные технические данные такого запроса (например, IP-адрес и тип устройства) по условиям использования Яндекс Карт. Ваше местоположение мы Яндексу не передаём, но ему видно, какой участок карты загружается, в том числе район вокруг вас, если вы центрируете карту на себе. Сотрудники филиала, готовящего ваш заказ, видят ваше имя, номер телефона и заказ. Мы также можем раскрыть данные, если этого требует законодательство Республики Узбекистан.',
      ],
    },
    {
      heading: 'Сколько мы их храним',
      paragraphs: [
        'Аккаунт хранится, пока вы его не удалите. Гостевые корзины удаляются через 30 дней. Записи о заказах остаются в истории продаж филиала и после удаления аккаунта, так как нужны нам для учёта. Вместе с ними остаётся бонусная запись филиала по вашему номеру (имя и баллы); вы можете попросить удалить её по контактам ниже.',
      ],
    },
    {
      heading: 'Удаление аккаунта',
      paragraphs: [
        'Вы можете удалить аккаунт в любой момент в приложении: Профиль → Удалить аккаунт. Это удалит аккаунт и корзину и завершит сеанс на всех устройствах. Также можно попросить нас удалить его, написав или позвонив нам по контактам ниже.',
      ],
    },
    {
      heading: 'Файлы cookie и сайт',
      paragraphs: [
        'Сайт использует сессионный cookie только для того, чтобы сотрудники и владелец оставались в системе, и сохраняет выбранный язык в вашем браузере. Рекламных и отслеживающих cookie нет.',
      ],
    },
    {
      heading: 'Ваши права',
      paragraphs: [
        'В соответствии с Законом Республики Узбекистан «О персональных данных» вы можете узнать, какие данные о вас мы храним, попросить исправить или удалить их и отозвать своё согласие. Ваши данные хранятся на серверах, расположенных в Узбекистане.',
      ],
    },
    {
      heading: 'Как мы их защищаем',
      paragraphs: [
        'Приложение и сайт обмениваются данными с нашими серверами только по зашифрованному соединению HTTPS. Токены входа хранятся в защищённом хранилище телефона, пароли сотрудников — только в виде хешей, а ваш заказ видят лишь сотрудники филиала, который его готовит.',
      ],
    },
    {
      heading: 'Дети',
      paragraphs: ['Приложение не предназначено для детей младше 13 лет, и мы сознательно не собираем их данные.'],
    },
    {
      heading: 'Изменения политики',
      paragraphs: [
        'При изменении политики мы обновим дату в начале страницы, а о существенных изменениях сообщим в приложении.',
      ],
    },
  ],
  contactHeading: 'Контакты',
  contactLabel: 'Есть вопросы о ваших данных или хотите их исправить или удалить? Свяжитесь с нами — обычно мы отвечаем в течение нескольких рабочих дней.',
  emailLabel: 'Эл. почта',
  phoneLabel: 'Телефон',
  siteLabel: 'Сайт',
};

const uz: LegalDoc = {
  title: 'Maxfiylik siyosati',
  updatedLabel: 'Yangilangan',
  intro:
    "Ushbu siyosat Robusta mobil ilovasi va robusta.uz sayti orqali Robusta qanday shaxsiy ma'lumotlarni to'plashini, nima uchun to'plashini va siz ular bilan nima qila olishingizni tushuntiradi. Robusta — O'zbekistondagi qahvaxonalar tarmog'i; ushbu hujjatdagi «biz» Robusta'ni anglatadi.",
  sections: [
    {
      heading: "Qanday ma'lumotlarni to'playmiz",
      list: [
        "Telefon raqami — bir martalik SMS-kod orqali kirishingiz va buyurtmalaringizni bonus ballaringizga bog'lash uchun.",
        "Ism — profilda kiritiladi, barista buyurtmangizni chaqira olishi uchun. Tug'ilgan sana, agar uni ko'rsatsangiz, — sizni tug'ilgan kuningiz bilan tabriklashimiz uchun.",
        "Buyurtmalar va savat — mahsulotlar, filial, summa, qoldirgan izohingiz hamda buyurtma berilgan, qabul qilingan, tayyor bo'lgan va topshirilgan vaqt.",
        "Bildirishnomalar uchun qurilma ma'lumotlari — push-token, tasodifiy qurilma identifikatori, platforma (Android yoki iOS) va ilova tili, buyurtmangiz tayyor bo'lganini xabar qilish uchun.",
        "Agar mehmon sifatida buyurtma bersangiz — rasmiylashtirishda kiritgan ismingiz (va ixtiyoriy telefon raqamingiz). Mehmon raqami tasdiqlanmaydi va bonus ballar uchun ishlatilmaydi.",
      ],
      paragraphs: [
        "Filiallar xaritasida «Mening joylashuvim» tugmasini bosib, ruxsat bersangiz, ilova xarita ochiq turganda sizni unda ko'rsatish uchun telefoningiz joylashuvidan foydalanadi. Bu telefoningizning o'zida bajariladi: biz joylashuvingizni olmaymiz va saqlamaymiz. Ruxsatni istalgan vaqtda telefon sozlamalarida o'chirishingiz mumkin.",
        "Biz joylashuvingiz, kontaktlaringiz, rasmlaringiz yoki bank kartangiz ma'lumotlarini to'plamaymiz va reklama ko'rsatmaymiz.",
      ],
    },
    {
      heading: 'Ulardan qanday foydalanamiz',
      list: [
        'Tanlagan filialingizda buyurtmangizni qabul qilish, tayyorlash va topshirish uchun.',
        'Har bir filialdagi bonus balansingizni yuritish uchun.',
        "Buyurtma holati haqidagi bildirishnomalar va kirish uchun SMS-kodlarni yuborish uchun.",
        "Xizmatni himoya qilish uchun — masalan, kirish kodlarini so'rash chastotasini cheklash.",
      ],
    },
    {
      heading: 'Kimlarga beramiz',
      paragraphs: [
        "Biz shaxsiy ma'lumotlaringizni sotmaymiz. Ularni faqat ilova ishlashi uchun zarur xizmatlarga beramiz: kirish kodlarini yetkazadigan SMS-provayderga va push-bildirishnomalarni yetkazadigan Google Firebase Cloud Messaging'ga. Ilovadagi filiallar xaritasi Yandex MapKit asosida ishlaydi: uni ochganingizda qurilmangiz xaritani Yandex serverlaridan yuklaydi va ular bunday so'rovning odatiy texnik ma'lumotlarini (masalan, IP-manzil va qurilma turi) Yandex Xaritalari foydalanish shartlari asosida oladi. Joylashuvingizni Yandex'ga yubormaymiz, lekin xaritaning qaysi qismi yuklanayotgani, jumladan xaritani o'zingizga markazlashtirsangiz, atrofingizdagi hudud unga ko'rinadi. Buyurtmangizni tayyorlaydigan filial xodimlari ismingiz, telefon raqamingiz va buyurtmangizni ko'radi. O'zbekiston Respublikasi qonunchiligi talab qilganda ham ma'lumotlarni oshkor qilishimiz mumkin.",
      ],
    },
    {
      heading: 'Qancha vaqt saqlaymiz',
      paragraphs: [
        "Akkaunt siz uni o'chirmaguningizcha saqlanadi. Mehmon savatlari 30 kundan keyin o'chiriladi. Buyurtma yozuvlari akkaunt o'chirilgandan keyin ham filialning savdo tarixida qoladi, chunki ular hisob-kitob uchun kerak. Ular bilan birga filialdagi raqamingiz bo'yicha bonus yozuvi (ism va ballar) ham qoladi; uni o'chirishni quyidagi aloqa orqali so'rashingiz mumkin.",
      ],
    },
    {
      heading: "Akkauntni o'chirish",
      paragraphs: [
        "Akkauntingizni istalgan vaqtda ilovada o'chirishingiz mumkin: Profil → Akkauntni o'chirish. Bu akkaunt va savatni o'chiradi hamda barcha qurilmalarda seansni yakunlaydi. Shuningdek, quyidagi kontaktlar orqali yozib yoki qo'ng'iroq qilib, o'chirishni so'rashingiz mumkin.",
      ],
    },
    {
      heading: 'Cookie fayllari va sayt',
      paragraphs: [
        "Sayt seans cookie faylidan faqat xodimlar va egasi tizimda qolishi uchun foydalanadi hamda tanlangan tilni brauzeringizda saqlaydi. Reklama yoki kuzatuv cookie fayllari yo'q.",
      ],
    },
    {
      heading: 'Sizning huquqlaringiz',
      paragraphs: [
        "O'zbekiston Respublikasining «Shaxsga doir ma'lumotlar to'g'risida»gi Qonuniga muvofiq siz haqingizda qanday ma'lumotlar saqlanayotganini bilishingiz, ularni tuzatish yoki o'chirishni so'rashingiz va roziligingizni qaytarib olishingiz mumkin. Ma'lumotlaringiz O'zbekistonda joylashgan serverlarda saqlanadi.",
      ],
    },
    {
      heading: 'Ularni qanday himoya qilamiz',
      paragraphs: [
        "Ilova va sayt serverlarimiz bilan faqat shifrlangan HTTPS ulanishi orqali ma'lumot almashadi. Kirish tokenlari telefoningizning himoyalangan xotirasida saqlanadi, xodimlar parollari faqat xesh ko'rinishida saqlanadi, buyurtmangizni esa faqat uni tayyorlayotgan filial xodimlari ko'radi.",
      ],
    },
    {
      heading: 'Bolalar',
      paragraphs: ["Ilova 13 yoshgacha bo'lgan bolalar uchun mo'ljallanmagan va biz ularning ma'lumotlarini ataylab to'plamaymiz."],
    },
    {
      heading: "Siyosatdagi o'zgarishlar",
      paragraphs: [
        "Siyosat o'zgarsa, sahifa boshidagi sanani yangilaymiz, muhim o'zgarishlar haqida esa ilovada xabar beramiz.",
      ],
    },
  ],
  contactHeading: "Biz bilan bog'lanish",
  contactLabel: "Ma'lumotlaringiz haqida savollaringiz bormi yoki ularni tuzatish yoxud o'chirishni xohlaysizmi? Biz bilan bog'laning — odatda bir necha ish kuni ichida javob beramiz.",
  emailLabel: 'Elektron pochta',
  phoneLabel: 'Telefon',
  siteLabel: 'Sayt',
};

export const PRIVACY: LegalText = { docs: { en, ru, uz }, updated: UPDATED };
