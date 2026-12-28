import type { LegalDoc, LegalText } from './legalDoc';

/**
 * The terms of use, one full copy per language. Like the privacy policy, keep
 * it true to what the code does: the 2-minute acceptance window, pay-at-pickup,
 * per-branch loyalty points. If any of that changes, this page changes first.
 */

/** Shown as "last updated"; bump it whenever the text below changes. */
const UPDATED = '2026-12-28';

const en: LegalDoc = {
  title: 'Terms of use',
  updatedLabel: 'Last updated',
  intro:
    'These terms apply to the Robusta mobile app and the website robusta.uz. Robusta is a chain of coffee shops in Uzbekistan; "we" means Robusta and "you" means anyone who uses the app. By using the app you agree to these terms and to our Privacy policy at robusta.uz/privacy-policy. If you do not agree, please do not use the app.',
  sections: [
    {
      heading: 'The service',
      paragraphs: [
        'The app lets you browse the menu of our branches, place an order for pickup at the branch you choose, follow its status, and — if you sign up — collect loyalty points. The app is for ordering for pickup only; we do not deliver.',
      ],
    },
    {
      heading: 'Your account',
      list: [
        'You can order as a guest, or sign in with your phone number and a one-time SMS code.',
        'Give your real name in your profile; the date of birth is optional. The barista uses your name to hand over the order.',
        'Keep your phone and sign-in codes to yourself. Orders placed from your account are treated as yours.',
        'You must be at least 13 years old to create an account.',
        'You can delete your account at any time under Profile → Delete account.',
      ],
    },
    {
      heading: 'Placing an order',
      list: [
        'An order is a request to the branch. After you place it, the branch has 2 minutes to accept it. If the branch declines it or does not answer in time, the order is cancelled and you are not charged anything.',
        'You can ask for your order as soon as possible or for a later pickup time while the branch is open. Shown preparation times are estimates and may be longer when the branch is busy.',
        'Once the branch has accepted an order you cannot cancel it in the app. If something is wrong, call the branch or contact us using the details below.',
        'The branch may cancel an accepted order — for example, if an item has run out. You will see this in the app.',
      ],
    },
    {
      heading: 'Prices and payment',
      paragraphs: [
        'Prices are shown in Uzbek soʻm. Prices and the menu can change, and an item may be unavailable at a particular branch. The price that applies is the one shown when you place the order.',
        'You pay at the branch when you collect your order. The app does not take card payments.',
      ],
    },
    {
      heading: 'Collecting your order',
      paragraphs: [
        'Collect your order at the branch you chose, at the time you chose. The barista will call it by your name or order number. If an order is not collected within a reasonable time on the same day, the branch may dispose of it, and repeated uncollected orders may lead to your ordering being restricted.',
      ],
    },
    {
      heading: 'Loyalty points',
      paragraphs: [
        'Signed-in customers can earn loyalty points on their orders. Points are kept separately at each branch and can be used only at the branch where they were earned. Points have no cash value, cannot be transferred or exchanged for money, and are lost if you delete your account. We may change the loyalty rules; changes do not take away points you have already earned.',
      ],
    },
    {
      heading: 'Acceptable use',
      list: [
        'Do not place orders you do not intend to collect, or orders in someone else’s name without their permission.',
        'Do not try to interfere with the app or our servers, get around its limits, or access other people’s data.',
        'Do not use the app for anything unlawful.',
      ],
      paragraphs: [
        'We may suspend or block access for anyone who breaks these rules.',
      ],
    },
    {
      heading: 'Content and trademarks',
      paragraphs: [
        'The Robusta name, logo, menu photos and texts in the app belong to Robusta or are used with permission. You may not copy or use them for other purposes without our written consent. The branch map is provided by Yandex and is subject to the Yandex Maps terms of use.',
      ],
    },
    {
      heading: 'Availability and liability',
      paragraphs: [
        'We work to keep the app available and accurate, but it is provided “as is”: it may sometimes be unavailable, and menu photos are illustrative. To the extent permitted by law, we are not liable for indirect losses arising from use of the app. Nothing in these terms limits your rights as a consumer under the law of the Republic of Uzbekistan.',
      ],
    },
    {
      heading: 'Governing law',
      paragraphs: [
        'These terms are governed by the law of the Republic of Uzbekistan. We will try to resolve any dispute with you directly first; if that fails, it will be settled by the competent court of the Republic of Uzbekistan.',
      ],
    },
    {
      heading: 'Changes to these terms',
      paragraphs: [
        'We may update these terms. We will change the date at the top of this page, and for significant changes we will let you know in the app. Continuing to use the app after a change means you accept the new terms.',
      ],
    },
  ],
  contactHeading: 'Contact us',
  contactLabel: 'Questions about an order or these terms? Get in touch — we usually reply within a few working days.',
  emailLabel: 'Email',
  phoneLabel: 'Phone',
  siteLabel: 'Website',
};

const ru: LegalDoc = {
  title: 'Условия использования',
  updatedLabel: 'Обновлено',
  intro:
    'Эти условия распространяются на мобильное приложение Robusta и сайт robusta.uz. Robusta — сеть кофеен в Узбекистане; «мы» означает Robusta, «вы» — любого пользователя приложения. Пользуясь приложением, вы соглашаетесь с этими условиями и с нашей Политикой конфиденциальности на robusta.uz/privacy-policy. Если вы не согласны, пожалуйста, не используйте приложение.',
  sections: [
    {
      heading: 'Сервис',
      paragraphs: [
        'Приложение позволяет смотреть меню наших филиалов, оформлять заказ навынос в выбранном филиале, следить за его статусом и — после регистрации — копить бонусные баллы. Приложение предназначено только для заказов с самовывозом; доставки нет.',
      ],
    },
    {
      heading: 'Ваш аккаунт',
      list: [
        'Заказывать можно как гость или войдя по номеру телефона и одноразовому SMS-коду.',
        'Указывайте в профиле настоящее имя; дата рождения необязательна. По имени бариста выдаёт заказ.',
        'Не передавайте свой телефон и коды входа другим. Заказы, сделанные из вашего аккаунта, считаются вашими.',
        'Создать аккаунт можно с 13 лет.',
        'Удалить аккаунт можно в любой момент: Профиль → Удалить аккаунт.',
      ],
    },
    {
      heading: 'Оформление заказа',
      list: [
        'Заказ — это запрос в филиал. После оформления у филиала есть 2 минуты, чтобы принять его. Если филиал отклонит заказ или не ответит вовремя, заказ отменяется, и вы ничего не платите.',
        'Можно заказать как можно скорее или на более позднее время, пока филиал открыт. Указанное время приготовления — ориентировочное и может быть больше, когда в филиале много посетителей.',
        'Принятый филиалом заказ нельзя отменить в приложении. Если что-то не так, позвоните в филиал или свяжитесь с нами по контактам ниже.',
        'Филиал может отменить принятый заказ — например, если какая-то позиция закончилась. Вы увидите это в приложении.',
      ],
    },
    {
      heading: 'Цены и оплата',
      paragraphs: [
        'Цены указаны в узбекских сумах. Цены и меню могут меняться, а некоторые позиции могут отсутствовать в конкретном филиале. Действует цена, показанная в момент оформления заказа.',
        'Оплата производится в филиале при получении заказа. Приложение не принимает оплату картой.',
      ],
    },
    {
      heading: 'Получение заказа',
      paragraphs: [
        'Заберите заказ в выбранном филиале в выбранное время. Бариста назовёт ваше имя или номер заказа. Если заказ не забрали в разумный срок в тот же день, филиал может его утилизировать, а при повторяющихся невостребованных заказах возможность заказывать может быть ограничена.',
      ],
    },
    {
      heading: 'Бонусные баллы',
      paragraphs: [
        'Зарегистрированные пользователи могут получать бонусные баллы за заказы. Баллы учитываются отдельно в каждом филиале и могут быть использованы только в том филиале, где они начислены. Баллы не имеют денежной стоимости, не передаются и не обмениваются на деньги и сгорают при удалении аккаунта. Мы можем менять правила бонусной программы; изменения не отменяют уже начисленные баллы.',
      ],
    },
    {
      heading: 'Правила использования',
      list: [
        'Не оформляйте заказы, которые не собираетесь забирать, и заказы на имя другого человека без его согласия.',
        'Не пытайтесь нарушить работу приложения или наших серверов, обойти его ограничения или получить доступ к чужим данным.',
        'Не используйте приложение в незаконных целях.',
      ],
      paragraphs: ['Мы можем приостановить или заблокировать доступ тем, кто нарушает эти правила.'],
    },
    {
      heading: 'Материалы и товарные знаки',
      paragraphs: [
        'Название и логотип Robusta, фотографии и тексты меню в приложении принадлежат Robusta или используются с разрешения. Их нельзя копировать или использовать в других целях без нашего письменного согласия. Карта филиалов предоставлена Яндексом и регулируется условиями использования Яндекс Карт.',
      ],
    },
    {
      heading: 'Доступность и ответственность',
      paragraphs: [
        'Мы стараемся, чтобы приложение работало без сбоев и содержало точную информацию, но оно предоставляется «как есть»: иногда оно может быть недоступно, а фотографии блюд носят иллюстративный характер. В пределах, допускаемых законом, мы не несём ответственности за косвенные убытки, связанные с использованием приложения. Ничто в этих условиях не ограничивает ваши права потребителя по законодательству Республики Узбекистан.',
      ],
    },
    {
      heading: 'Применимое право',
      paragraphs: [
        'Эти условия регулируются законодательством Республики Узбекистан. Любой спор мы сначала постараемся решить с вами напрямую; если это не удастся, он будет рассмотрен компетентным судом Республики Узбекистан.',
      ],
    },
    {
      heading: 'Изменения условий',
      paragraphs: [
        'Мы можем обновлять эти условия. Мы изменим дату в начале страницы, а о существенных изменениях сообщим в приложении. Продолжая пользоваться приложением после изменений, вы принимаете новые условия.',
      ],
    },
  ],
  contactHeading: 'Контакты',
  contactLabel: 'Есть вопросы о заказе или об этих условиях? Свяжитесь с нами — обычно мы отвечаем в течение нескольких рабочих дней.',
  emailLabel: 'Эл. почта',
  phoneLabel: 'Телефон',
  siteLabel: 'Сайт',
};

const uz: LegalDoc = {
  title: 'Foydalanish shartlari',
  updatedLabel: 'Yangilangan',
  intro:
    "Ushbu shartlar Robusta mobil ilovasi va robusta.uz saytiga taalluqli. Robusta — O'zbekistondagi qahvaxonalar tarmog'i; «biz» Robusta'ni, «siz» esa ilovadan foydalanuvchi har qanday shaxsni anglatadi. Ilovadan foydalanib, siz ushbu shartlarga va robusta.uz/privacy-policy sahifasidagi Maxfiylik siyosatimizga rozilik bildirasiz. Agar rozi bo'lmasangiz, iltimos, ilovadan foydalanmang.",
  sections: [
    {
      heading: 'Xizmat',
      paragraphs: [
        "Ilova orqali filiallarimiz menyusini ko'rishingiz, tanlagan filialingizdan olib ketish uchun buyurtma berishingiz, uning holatini kuzatishingiz va ro'yxatdan o'tsangiz, bonus ballar to'plashingiz mumkin. Ilova faqat olib ketish uchun buyurtmalarga mo'ljallangan; yetkazib berish yo'q.",
      ],
    },
    {
      heading: 'Akkauntingiz',
      list: [
        "Mehmon sifatida yoki telefon raqamingiz va bir martalik SMS-kod orqali kirib buyurtma berishingiz mumkin.",
        "Profilda haqiqiy ismingizni kiriting; tug'ilgan sana ixtiyoriy. Barista buyurtmani ismingiz bo'yicha topshiradi.",
        "Telefoningiz va kirish kodlaringizni boshqalarga bermang. Akkauntingizdan berilgan buyurtmalar sizniki hisoblanadi.",
        "Akkaunt yaratish uchun kamida 13 yoshda bo'lishingiz kerak.",
        "Akkauntingizni istalgan vaqtda o'chirishingiz mumkin: Profil → Akkauntni o'chirish.",
      ],
    },
    {
      heading: 'Buyurtma berish',
      list: [
        "Buyurtma — bu filialga yuborilgan so'rov. Buyurtma berilgach, filialda uni qabul qilish uchun 2 daqiqa bor. Agar filial rad etsa yoki o'z vaqtida javob bermasa, buyurtma bekor qilinadi va siz hech narsa to'lamaysiz.",
        "Buyurtmani imkon qadar tezroq yoki filial ochiq bo'lgan keyingi vaqtga berishingiz mumkin. Ko'rsatilgan tayyorlash vaqti taxminiy bo'lib, filial band bo'lganda ko'proq bo'lishi mumkin.",
        "Filial qabul qilgan buyurtmani ilovada bekor qilib bo'lmaydi. Biror muammo bo'lsa, filialga qo'ng'iroq qiling yoki quyidagi kontaktlar orqali biz bilan bog'laning.",
        "Filial qabul qilingan buyurtmani bekor qilishi mumkin — masalan, biror mahsulot tugab qolsa. Buni ilovada ko'rasiz.",
      ],
    },
    {
      heading: "Narxlar va to'lov",
      paragraphs: [
        "Narxlar o'zbek so'mida ko'rsatilgan. Narxlar va menyu o'zgarishi mumkin, ayrim mahsulotlar muayyan filialda bo'lmasligi mumkin. Buyurtma berilgan paytda ko'rsatilgan narx amal qiladi.",
        "To'lov buyurtmani olishda filialda amalga oshiriladi. Ilova karta orqali to'lov qabul qilmaydi.",
      ],
    },
    {
      heading: 'Buyurtmani olish',
      paragraphs: [
        "Buyurtmangizni tanlagan filialingizdan, tanlagan vaqtingizda oling. Barista ismingiz yoki buyurtma raqamingizni aytadi. Agar buyurtma o'sha kuni oqilona muddatda olinmasa, filial uni yo'q qilishi mumkin, takroriy olinmagan buyurtmalar esa buyurtma berish imkoniyatingiz cheklanishiga olib kelishi mumkin.",
      ],
    },
    {
      heading: 'Bonus ballar',
      paragraphs: [
        "Ro'yxatdan o'tgan mijozlar buyurtmalari uchun bonus ballar olishi mumkin. Ballar har bir filialda alohida hisoblanadi va faqat ular to'plangan filialda ishlatiladi. Ballar pul qiymatiga ega emas, boshqaga berilmaydi, pulga almashtirilmaydi va akkaunt o'chirilganda yo'qoladi. Bonus dasturi qoidalarini o'zgartirishimiz mumkin; o'zgarishlar allaqachon to'plangan ballarni bekor qilmaydi.",
      ],
    },
    {
      heading: 'Foydalanish qoidalari',
      list: [
        "Olib ketish niyatingiz bo'lmagan buyurtmalarni yoki boshqa shaxs nomidan uning roziligisiz buyurtma bermang.",
        "Ilova yoki serverlarimiz ishiga xalaqit berishga, uning cheklovlarini chetlab o'tishga yoki boshqalarning ma'lumotlariga kirishga urinmang.",
        "Ilovadan qonunga zid maqsadlarda foydalanmang.",
      ],
      paragraphs: ["Ushbu qoidalarni buzganlarning kirishini to'xtatib qo'yishimiz yoki bloklashimiz mumkin."],
    },
    {
      heading: 'Materiallar va tovar belgilari',
      paragraphs: [
        "Robusta nomi, logotipi, ilovadagi menyu rasmlari va matnlari Robusta'ga tegishli yoki ruxsat bilan ishlatiladi. Ularni yozma roziligimizsiz nusxalash yoki boshqa maqsadlarda ishlatish mumkin emas. Filiallar xaritasi Yandex tomonidan taqdim etiladi va Yandex Xaritalari foydalanish shartlariga bo'ysunadi.",
      ],
    },
    {
      heading: 'Mavjudlik va javobgarlik',
      paragraphs: [
        "Ilova uzluksiz ishlashi va to'g'ri ma'lumot berishi uchun harakat qilamiz, ammo u «boricha» taqdim etiladi: ba'zan ishlamasligi mumkin, menyu rasmlari esa namuna sifatida berilgan. Qonun ruxsat bergan doirada ilovadan foydalanish bilan bog'liq bilvosita zararlar uchun javobgar emasmiz. Ushbu shartlardagi hech narsa O'zbekiston Respublikasi qonunchiligi bo'yicha iste'molchi sifatidagi huquqlaringizni cheklamaydi.",
      ],
    },
    {
      heading: "Qo'llaniladigan huquq",
      paragraphs: [
        "Ushbu shartlar O'zbekiston Respublikasi qonunchiligi bilan tartibga solinadi. Har qanday nizoni avval siz bilan bevosita hal qilishga harakat qilamiz; agar bu imkonsiz bo'lsa, nizo O'zbekiston Respublikasining vakolatli sudida ko'rib chiqiladi.",
      ],
    },
    {
      heading: "Shartlardagi o'zgarishlar",
      paragraphs: [
        "Ushbu shartlarni yangilashimiz mumkin. Sahifa boshidagi sanani o'zgartiramiz, muhim o'zgarishlar haqida esa ilovada xabar beramiz. O'zgarishlardan keyin ilovadan foydalanishda davom etsangiz, yangi shartlarni qabul qilgan hisoblanasiz.",
      ],
    },
  ],
  contactHeading: "Biz bilan bog'lanish",
  contactLabel: "Buyurtma yoki ushbu shartlar haqida savollaringiz bormi? Biz bilan bog'laning — odatda bir necha ish kuni ichida javob beramiz.",
  emailLabel: 'Elektron pochta',
  phoneLabel: 'Telefon',
  siteLabel: 'Sayt',
};

export const TERMS: LegalText = { docs: { en, ru, uz }, updated: UPDATED };
