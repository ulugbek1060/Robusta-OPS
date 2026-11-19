import type { LegalDoc, LegalText } from './legalDoc';

/**
 * How to delete a Robusta account, for people who no longer have the app.
 * Google Play requires this page (the "delete account URL" in the Data safety
 * form); the App Store needs the in-app button it describes. Keep it true to
 * what DELETE /api/app/me removes (server/src/controllers/appProfile.controller.ts).
 */

const UPDATED = '2026-11-19';

const en: LegalDoc = {
  title: 'Delete your Robusta account',
  updatedLabel: 'Last updated',
  intro:
    'This page explains how to delete your account in the Robusta app (developer: Robusta, robusta.uz) and what happens to your data. You can do it yourself in the app, or ask us to do it for you.',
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
      heading: 'Without the app',
      paragraphs: [
        'Write to us by email or call us using the contacts below. Tell us the phone number you signed in with. We will confirm it is your number and delete the account, and let you know when it is done.',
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
  contactLabel: 'To delete your account without the app, or with any question about your data, get in touch. We usually reply within a few working days.',
  emailLabel: 'Email',
  phoneLabel: 'Phone',
  siteLabel: 'Website',
};

const ru: LegalDoc = {
  title: 'Удаление аккаунта Robusta',
  updatedLabel: 'Обновлено',
  intro:
    'Здесь описано, как удалить аккаунт в приложении Robusta (разработчик: Robusta, robusta.uz) и что происходит с вашими данными. Удалить аккаунт можно самостоятельно в приложении или попросить об этом нас.',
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
      heading: 'Без приложения',
      paragraphs: [
        'Напишите нам на почту или позвоните по контактам ниже и укажите номер телефона, с которым вы входили. Мы убедимся, что это ваш номер, удалим аккаунт и сообщим вам об этом.',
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
  contactLabel: 'Чтобы удалить аккаунт без приложения или задать вопрос о ваших данных, свяжитесь с нами. Обычно мы отвечаем в течение нескольких рабочих дней.',
  emailLabel: 'Почта',
  phoneLabel: 'Телефон',
  siteLabel: 'Сайт',
};

const uz: LegalDoc = {
  title: "Robusta akkauntini o'chirish",
  updatedLabel: 'Yangilangan',
  intro:
    "Bu sahifada Robusta ilovasidagi (dasturchi: Robusta, robusta.uz) akkauntni qanday o'chirish va ma'lumotlaringiz bilan nima bo'lishi tushuntirilgan. Akkauntni ilovada o'zingiz o'chirishingiz yoki buni bizdan so'rashingiz mumkin.",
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
      heading: 'Ilovasiz',
      paragraphs: [
        "Quyidagi kontaktlar orqali bizga email yozing yoki qo'ng'iroq qiling va akkauntga kirgan telefon raqamingizni ayting. Raqam sizniki ekanini tekshiramiz, akkauntni o'chiramiz va sizga xabar beramiz.",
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
  contactLabel: "Akkauntni ilovasiz o'chirish yoki ma'lumotlaringiz haqida savol uchun biz bilan bog'laning. Odatda bir necha ish kuni ichida javob beramiz.",
  emailLabel: 'Email',
  phoneLabel: 'Telefon',
  siteLabel: 'Sayt',
};

export const DELETION: LegalText = { docs: { en, ru, uz }, updated: UPDATED };
