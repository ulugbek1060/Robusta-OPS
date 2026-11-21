import type { LegalDoc, LegalText } from './legalDoc';

/**
 * How to delete a Robusta account, for people who no longer have the app.
 * The page itself carries the form (DeleteAccountForm), so no request to us is needed.
 * Google Play requires this page (the "delete account URL" in the Data safety
 * form); the App Store needs the in-app button it describes. Keep it true to
 * what DELETE /api/app/me removes (server/src/controllers/appProfile.controller.ts).
 */

const UPDATED = '2026-11-19';

const en: LegalDoc = {
  title: 'Delete your Robusta account',
  updatedLabel: 'Last updated',
  intro:
    'This page explains how to delete your account in the Robusta app (developer: Robusta, robusta.uz) and what happens to your data. You can do it yourself in the app or with the form on this page, using an SMS code sent to your number.',
  sections: [
    {
      heading: 'In the app',
      list: [
        'Open the Robusta app and sign in.',
        'Go to Profile.',
        'Tap Delete account at the bottom of the screen, then confirm.',
        'Your account is deleted at once and you are signed out on every device.',
      ],
    },
    {
      heading: 'On this page, without the app',
      list: [
        'Enter the phone number you sign in with and press Send code.',
        'Enter the 6-digit code from the SMS.',
        'Tick the box to confirm and press Delete account.',
        'Your account is deleted at once and you are signed out on every device.',
      ],
      paragraphs: [
        'If you no longer have that phone number, contact us using the details below and we will help.',
      ],
    },
    {
      heading: 'What is deleted',
      list: [
        'Your account: phone number, name and date of birth.',
        'Your cart.',
        'Your devices registered for notifications.',
        'Any sign-in code that has not been used yet.',
      ],
    },
    {
      heading: 'What is kept',
      paragraphs: [
        'Orders you have already placed stay in the branch’s sales history, with the name and phone number written on the order, because we need them for accounting. A branch’s loyalty record for your phone number (your points there) is kept with them. If you want those removed too, ask us using the contacts below and we will remove what the law allows us to.',
      ],
    },
  ],
  contactHeading: 'Contact us',
  contactLabel: 'If you no longer have your number, or have any question about your data, get in touch. We usually reply within a few working days.',
  emailLabel: 'Email',
  phoneLabel: 'Phone',
  siteLabel: 'Website',
};

const ru: LegalDoc = {
  title: 'Удаление аккаунта Robusta',
  updatedLabel: 'Обновлено',
  intro:
    'Здесь описано, как удалить аккаунт в приложении Robusta (разработчик: Robusta, robusta.uz) и что происходит с вашими данными. Удалить аккаунт можно самостоятельно в приложении или в форме на этой странице, подтвердив номер кодом из SMS.',
  sections: [
    {
      heading: 'В приложении',
      list: [
        'Откройте приложение Robusta и войдите в аккаунт.',
        'Перейдите в раздел «Профиль».',
        'Нажмите «Удалить аккаунт» внизу экрана и подтвердите.',
        'Аккаунт удаляется сразу, сеанс завершается на всех устройствах.',
      ],
    },
    {
      heading: 'На этой странице, без приложения',
      list: [
        'Введите номер телефона, с которым вы входите, и нажмите «Получить код».',
        'Введите 6-значный код из SMS.',
        'Отметьте подтверждение и нажмите «Удалить аккаунт».',
        'Аккаунт удаляется сразу, сеанс завершается на всех устройствах.',
      ],
      paragraphs: [
        'Если у вас больше нет этого номера, свяжитесь с нами по контактам ниже, и мы поможем.',
      ],
    },
    {
      heading: 'Что удаляется',
      list: [
        'Ваш аккаунт: номер телефона, имя и дата рождения.',
        'Ваша корзина.',
        'Ваши устройства, зарегистрированные для уведомлений.',
        'Неиспользованный код входа, если он есть.',
      ],
    },
    {
      heading: 'Что сохраняется',
      paragraphs: [
        'Уже оформленные заказы остаются в истории продаж филиала вместе с указанными в заказе именем и номером телефона, так как они нужны нам для учёта. Вместе с ними сохраняется запись филиала о бонусных баллах для вашего номера. Если вы хотите удалить и их, напишите нам по контактам ниже, и мы удалим то, что позволяет закон.',
      ],
    },
  ],
  contactHeading: 'Связаться с нами',
  contactLabel: 'Если у вас больше нет этого номера или есть вопрос о ваших данных, свяжитесь с нами. Обычно мы отвечаем в течение нескольких рабочих дней.',
  emailLabel: 'Почта',
  phoneLabel: 'Телефон',
  siteLabel: 'Сайт',
};

const uz: LegalDoc = {
  title: "Robusta akkauntini o'chirish",
  updatedLabel: 'Yangilangan',
  intro:
    "Bu sahifada Robusta ilovasidagi (dasturchi: Robusta, robusta.uz) akkauntni qanday o'chirish va ma'lumotlaringiz bilan nima bo'lishi tushuntirilgan. Akkauntni ilovada yoki shu sahifadagi forma orqali, raqamingizga keladigan SMS kod bilan o'zingiz o'chirishingiz mumkin.",
  sections: [
    {
      heading: 'Ilovada',
      list: [
        'Robusta ilovasini oching va akkauntingizga kiring.',
        "«Profil» bo'limiga o'ting.",
        "Ekran pastidagi «Akkauntni o'chirish» tugmasini bosing va tasdiqlang.",
        "Akkaunt darhol o'chiriladi va barcha qurilmalarda seans yakunlanadi.",
      ],
    },
    {
      heading: 'Shu sahifada, ilovasiz',
      list: [
        "Akkauntga kiradigan telefon raqamingizni kiriting va «Kod olish» tugmasini bosing.",
        'SMS dagi 6 xonali kodni kiriting.',
        "Tasdiqlash belgisini qo'ying va «Akkauntni o'chirish» tugmasini bosing.",
        "Akkaunt darhol o'chiriladi va barcha qurilmalarda seans yakunlanadi.",
      ],
      paragraphs: [
        "Agar bu raqam endi sizda bo'lmasa, quyidagi kontaktlar orqali biz bilan bog'laning, yordam beramiz.",
      ],
    },
    {
      heading: "Nima o'chiriladi",
      list: [
        "Akkauntingiz: telefon raqami, ism va tug'ilgan sana.",
        'Savatingiz.',
        "Bildirishnomalar uchun ro'yxatdan o'tgan qurilmalaringiz.",
        "Ishlatilmagan kirish kodi, agar bo'lsa.",
      ],
    },
    {
      heading: 'Nima saqlanib qoladi',
      paragraphs: [
        "Berilgan buyurtmalar buyurtmada yozilgan ism va telefon raqami bilan filialning savdo tarixida qoladi, chunki ular hisob-kitob uchun kerak. Ular bilan birga filialning raqamingiz bo'yicha bonus ballar yozuvi ham saqlanadi. Ularni ham o'chirishni xohlasangiz, quyidagi kontaktlar orqali yozing — qonun ruxsat bergan qismini o'chiramiz.",
      ],
    },
  ],
  contactHeading: "Biz bilan bog'lanish",
  contactLabel: "Raqamingiz endi sizda bo'lmasa yoki ma'lumotlaringiz haqida savolingiz bo'lsa, biz bilan bog'laning. Odatda bir necha ish kuni ichida javob beramiz.",
  emailLabel: 'Email',
  phoneLabel: 'Telefon',
  siteLabel: 'Sayt',
};

export const DELETION: LegalText = { docs: { en, ru, uz }, updated: UPDATED };
