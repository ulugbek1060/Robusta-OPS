import type { NextFunction, Request, Response } from 'express';

/**
 * Response language for every API surface — the web panels and the mobile app.
 *
 * Controllers keep writing their messages in English; the `localize`
 * middleware translates the `error` field of a JSON answer on the way out. So a
 * message added without a translation still reaches the user, in English,
 * rather than breaking anything. Machine-readable `code` fields never change.
 */
export const LANGS = ['en', 'ru', 'uz'] as const;
export type Lang = (typeof LANGS)[number];
export const DEFAULT_LANG: Lang = 'en';

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      /** Set by `localize` on every request. */
      lang: Lang;
    }
  }
}

export function isLang(v: unknown): v is Lang {
  return typeof v === 'string' && (LANGS as readonly string[]).includes(v);
}

/** `ru`, `uz-Latn-UZ`, `RU-ru` → a supported language, or null. */
export function parseLang(v: unknown): Lang | null {
  if (typeof v !== 'string') return null;
  const base = v.trim().toLowerCase().split(/[-_]/)[0];
  return isLang(base) ? base : null;
}

/**
 * `?lang=` wins (handy from a browser or curl), then `Accept-Language` in the
 * order the client listed it — q-values are ignored, real clients send their
 * preference first.
 */
export function readLang(req: Request): Lang {
  const fromQuery = parseLang(req.query.lang);
  if (fromQuery) return fromQuery;
  for (const part of (req.header('accept-language') ?? '').split(',')) {
    const lang = parseLang(part.split(';')[0]);
    if (lang) return lang;
  }
  return DEFAULT_LANG;
}

type Translations = { ru: string; uz: string };

/** English message → its translations. Exact match. */
const MESSAGES: Record<string, Translations> = {
  // sessions
  'Not authenticated': { ru: 'Требуется вход', uz: 'Avval tizimga kiring' },
  'Not found': { ru: 'Не найдено', uz: 'Topilmadi' },
  'Something went wrong': { ru: 'Что-то пошло не так', uz: 'Nimadir xato ketdi' },
  'Choose a branch first.': { ru: 'Сначала выберите филиал.', uz: 'Avval filialni tanlang.' },
  'This account is frozen. Contact Robusta to restore it.': {
    ru: 'Этот аккаунт заморожен. Свяжитесь с Robusta, чтобы восстановить его.',
    uz: "Bu akkaunt muzlatilgan. Tiklash uchun Robusta bilan bog'laning.",
  },
  'App user not found.': { ru: 'Пользователь не найден.', uz: 'Foydalanuvchi topilmadi.' },
  'Another app account already uses that phone number.': {
    ru: 'Этот номер уже использует другой аккаунт приложения.',
    uz: 'Bu raqam boshqa ilova akkauntida ishlatilmoqda.',
  },
  'Write why the account is being frozen.': { ru: 'Укажите причину заморозки аккаунта.', uz: 'Akkaunt nima uchun muzlatilayotganini yozing.' },
  'Sign in to use this.': { ru: 'Войдите, чтобы воспользоваться этим.', uz: 'Bundan foydalanish uchun tizimga kiring.' },
  'Complete your profile first.': { ru: 'Сначала заполните профиль.', uz: "Avval profilingizni to'ldiring." },
  'Phone number or password is incorrect.': { ru: 'Неверный номер телефона или пароль.', uz: "Telefon raqami yoki parol noto'g'ri." },
  'Your branch is not active. Ask the owner to reassign you.': {
    ru: 'Ваш филиал не активен. Попросите владельца перевести вас в другой.',
    uz: "Filialingiz faol emas. Egasidan sizni boshqa filialga o'tkazishni so'rang.",
  },

  // uploads
  'Image not found': { ru: 'Изображение не найдено', uz: 'Rasm topilmadi' },
  'That image is over 2MB. Choose a smaller one.': { ru: 'Изображение больше 2 МБ. Выберите файл поменьше.', uz: 'Rasm 2 MB dan katta. Kichikroq rasm tanlang.' },
  'Upload one image at a time.': { ru: 'Загружайте по одному изображению.', uz: 'Bir vaqtda bitta rasm yuklang.' },
  'Could not read that upload.': { ru: 'Не удалось прочитать файл.', uz: "Faylni o'qib bo'lmadi." },
  // banners (docs/banners.md)
  'Banner not found': { ru: 'Баннер не найден', uz: 'Banner topilmadi' },
  'The end must be after the start.': { ru: 'Окончание должно быть позже начала.', uz: 'Tugash vaqti boshlanishdan keyin bo\'lishi kerak.' },
  'Start is not a valid date.': { ru: 'Неверная дата начала.', uz: "Boshlanish sanasi noto'g'ri." },
  'End is not a valid date.': { ru: 'Неверная дата окончания.', uz: "Tugash sanasi noto'g'ri." },
  'branchIds must be a list of branch ids.': { ru: 'Неверный список филиалов.', uz: "Filiallar ro'yxati noto'g'ri." },
  'One of the chosen branches does not exist.': { ru: 'Один из выбранных филиалов не существует.', uz: 'Tanlangan filiallardan biri mavjud emas.' },
  'The description must be 150 characters or fewer.': { ru: 'Описание — не более 150 символов.', uz: "Tavsif 150 belgidan oshmasligi kerak." },
  'At most 10 banners can be switched on. Switch another one off first.': {
    ru: 'Включить можно не более 10 баннеров. Сначала выключите другой.',
    uz: "Bir vaqtda ko'pi bilan 10 ta banner yoqilgan bo'lishi mumkin. Avval boshqasini o'chiring.",
  },
  'There can be at most 50 banners. Delete an old one first.': {
    ru: 'Баннеров может быть не более 50. Сначала удалите старый.',
    uz: "Ko'pi bilan 50 ta banner bo'lishi mumkin. Avval eskisini o'chiring.",
  },
  'The banner image must be at least 1000 × 500 pixels.': {
    ru: 'Изображение баннера должно быть не меньше 1000 × 500 пикселей.',
    uz: "Banner rasmi kamida 1000 × 500 piksel bo'lishi kerak.",
  },
  'The banner list changed elsewhere. Reload and try again.': {
    ru: 'Список баннеров изменился в другом окне. Обновите и попробуйте снова.',
    uz: "Bannerlar ro'yxati boshqa oynada o'zgardi. Yangilab, qayta urinib ko'ring.",
  },
  'Unknown language.': { ru: 'Неизвестный язык.', uz: "Noma'lum til." },
  'ids must be a list of banner ids.': { ru: 'Неверный список баннеров.', uz: "Bannerlar ro'yxati noto'g'ri." },
  'Choose a JPG, PNG or WebP image under 2MB.': { ru: 'Выберите изображение JPG, PNG или WebP до 2 МБ.', uz: 'JPG, PNG yoki WebP formatidagi 2 MB gacha rasm tanlang.' },

  // not found
  'Branch not found': { ru: 'Филиал не найден', uz: 'Filial topilmadi' },
  'Menu item not found': { ru: 'Позиция меню не найдена', uz: 'Menyu mahsuloti topilmadi' },
  'Customer not found': { ru: 'Клиент не найден', uz: 'Mijoz topilmadi' },
  'Worker not found': { ru: 'Сотрудник не найден', uz: 'Xodim topilmadi' },
  'Order not found': { ru: 'Заказ не найден', uz: 'Buyurtma topilmadi' },

  // menu
  'Name and a price greater than zero are required.': { ru: 'Укажите название и цену больше нуля.', uz: "Nomi va noldan katta narx ko'rsatilishi shart." },
  'Price must be greater than zero.': { ru: 'Цена должна быть больше нуля.', uz: "Narx noldan katta bo'lishi kerak." },
  'sizes must be a list of { id, enabled, price }.': { ru: 'sizes должен быть списком { id, enabled, price }.', uz: "sizes { id, enabled, price } ro'yxati bo'lishi kerak." },
  'Size must be one of S, M, L.': { ru: 'Размер должен быть S, M или L.', uz: "O'lcham S, M yoki L bo'lishi kerak." },
  'Each size can be listed only once.': { ru: 'Каждый размер можно указать только один раз.', uz: "Har bir o'lcham faqat bir marta ko'rsatiladi." },
  'Size prices must be zero or more.': { ru: 'Цена размера не может быть отрицательной.', uz: "O'lcham narxi manfiy bo'lishi mumkin emas." },
  'Every size that is on needs a price greater than zero.': { ru: 'У каждого включённого размера должна быть цена больше нуля.', uz: "Har bir yoqilgan o'lcham uchun noldan katta narx kerak." },
  'Volume must be between 1 and 5000 ml.': { ru: 'Объём должен быть от 1 до 5000 мл.', uz: "Hajm 1 dan 5000 ml gacha bo'lishi kerak." },
  'This is a chain menu item: only the owner can change it. You can switch it on or off for your branch.': {
    ru: 'Это позиция общего меню сети: изменить её может только владелец. Вы можете включить или выключить её для своего филиала.',
    uz: "Bu tarmoqning umumiy menyusidagi mahsulot: uni faqat egasi o'zgartira oladi. Siz uni faqat o'z filialingiz uchun yoqib yoki o'chira olasiz.",
  },
  'The owner has switched this item off for the whole chain.': {
    ru: 'Владелец выключил эту позицию для всей сети.',
    uz: "Egasi bu mahsulotni butun tarmoq uchun o'chirib qo'ygan.",
  },
  'This size is switched off for the whole chain.': {
    ru: 'Этот размер выключен для всей сети.',
    uz: "Bu o'lcham butun tarmoq uchun o'chirilgan.",
  },
  'Choose a branch, or none for the whole chain.': {
    ru: 'Выберите филиал или «Вся сеть».',
    uz: "Filialni tanlang yoki butun tarmoq uchun bo'sh qoldiring.",
  },
  'available must be true or false.': { ru: 'available должен быть true или false.', uz: "available true yoki false bo'lishi kerak." },
  'Pickup must be "asap" or "scheduled".': { ru: 'Время получения: «asap» или «scheduled».', uz: 'Olib ketish vaqti "asap" yoki "scheduled" bo\'lishi kerak.' },
  'Choose a pickup time.': { ru: 'Выберите время получения.', uz: 'Olib ketish vaqtini tanlang.' },
  'That pickup time has passed. Choose another.': { ru: 'Это время уже прошло. Выберите другое.', uz: "Bu vaqt o'tib ketdi. Boshqasini tanlang." },
  'Choose a pickup time within the next few hours.': { ru: 'Выберите время в ближайшие несколько часов.', uz: 'Yaqin bir necha soat ichidagi vaqtni tanlang.' },
  'enabled must be true or false.': { ru: 'enabled должен быть true или false.', uz: "enabled true yoki false bo'lishi kerak." },
  'Set a price for this size before switching it on.': { ru: 'Сначала укажите цену для этого размера.', uz: "Avval bu o'lcham uchun narx belgilang." },
  'Caffeine, calories and prep time must be zero or more.': {
    ru: 'Кофеин, калории и время приготовления не могут быть отрицательными.',
    uz: "Kofein, kaloriya va tayyorlash vaqti manfiy bo'lishi mumkin emas.",
  },

  // customers
  'Another customer at this branch already uses that phone number.': {
    ru: 'Этот номер уже есть у другого клиента филиала.',
    uz: 'Bu raqam filialdagi boshqa mijozga tegishli.',
  },
  'Enter a non-zero number of points.': { ru: 'Введите количество баллов, отличное от нуля.', uz: 'Noldan farqli ball sonini kiriting.' },
  'Write why the points are changing.': { ru: 'Укажите причину изменения баллов.', uz: "Ballar nima uchun o'zgarayotganini yozing." },
  'Invalid loyalty settings.': { ru: 'Неверные настройки бонусов.', uz: "Bonus sozlamalari noto'g'ri." },
  'That would take the balance below zero.': { ru: 'Баланс не может стать отрицательным.', uz: "Balans manfiy bo'lib qolmasligi kerak." },

  // owner: branches and workers
  'Branch name is required.': { ru: 'Укажите название филиала.', uz: "Filial nomini ko'rsating." },
  'Latitude must be between -90 and 90, and longitude between -180 and 180.': {
    ru: 'Широта должна быть от -90 до 90, долгота — от -180 до 180.',
    uz: "Kenglik -90 dan 90 gacha, uzunlik -180 dan 180 gacha bo'lishi kerak.",
  },
  'Give both latitude and longitude, or leave both blank.': {
    ru: 'Укажите и широту, и долготу или оставьте оба поля пустыми.',
    uz: "Kenglik va uzunlikni birga kiriting yoki ikkalasini ham bo'sh qoldiring.",
  },
  'Worker name is required.': { ru: 'Укажите имя сотрудника.', uz: "Xodim ismini ko'rsating." },
  'Enter a valid phone number — it is what they sign in with.': {
    ru: 'Введите корректный номер телефона — по нему сотрудник входит.',
    uz: "To'g'ri telefon raqamini kiriting — xodim shu raqam bilan kiradi.",
  },
  'Pick an active branch for this worker.': { ru: 'Выберите для сотрудника активный филиал.', uz: 'Xodim uchun faol filialni tanlang.' },
  'Another worker already signs in with that phone number.': {
    ru: 'Этот номер уже используется другим сотрудником.',
    uz: 'Bu raqam bilan boshqa xodim kiradi.',
  },
  'That branch does not exist or is archived.': { ru: 'Такого филиала нет или он в архиве.', uz: "Bunday filial yo'q yoki arxivlangan." },

  // tickets (staff)
  'Add at least one item to the ticket.': { ru: 'Добавьте в чек хотя бы одну позицию.', uz: "Chekka kamida bitta mahsulot qo'shing." },
  'None of the selected items could be found.': { ru: 'Ни одна из выбранных позиций не найдена.', uz: 'Tanlangan mahsulotlarning hech biri topilmadi.' },
  'This order timed out and was not accepted.': { ru: 'Время на принятие заказа истекло.', uz: "Buyurtmani qabul qilish vaqti o'tib ketdi." },
  'A cancelled ticket cannot be reopened.': { ru: 'Отменённый чек нельзя открыть снова.', uz: 'Bekor qilingan chekni qayta ochib bo\'lmaydi.' },
  'A completed ticket is closed.': { ru: 'Выданный чек уже закрыт.', uz: 'Berilgan chek yopilgan.' },
  'Accept the order first.': { ru: 'Сначала примите заказ.', uz: 'Avval buyurtmani qabul qiling.' },
  'Invalid status': { ru: 'Недопустимый статус', uz: "Noto'g'ri holat" },
  'This ticket was just changed on another screen.': { ru: 'Этот чек только что изменили на другом экране.', uz: "Bu chek hozirgina boshqa ekranda o'zgartirildi." },

  // mobile app: sign-in
  'Enter a valid phone number.': { ru: 'Введите корректный номер телефона.', uz: "To'g'ri telefon raqamini kiriting." },
  'SMS delivery is not configured.': { ru: 'Отправка SMS не настроена.', uz: 'SMS yuborish sozlanmagan.' },
  'Could not send the SMS. Try again shortly.': { ru: 'Не удалось отправить SMS. Попробуйте чуть позже.', uz: "SMS yuborib bo'lmadi. Birozdan so'ng qayta urinib ko'ring." },
  'Enter your phone number and the 6-digit code.': { ru: 'Введите номер телефона и 6-значный код.', uz: 'Telefon raqamingiz va 6 xonali kodni kiriting.' },
  'That code has expired or was used too many times. Request a new one.': {
    ru: 'Срок действия кода истёк или превышено число попыток. Запросите новый.',
    uz: "Kodning muddati o'tgan yoki urinishlar soni tugagan. Yangi kod so'rang.",
  },
  'Incorrect code.': { ru: 'Неверный код.', uz: "Kod noto'g'ri." },
  'That code has already been used.': { ru: 'Этот код уже использован.', uz: 'Bu kod allaqachon ishlatilgan.' },
  'Too many requests. Try again later.': { ru: 'Слишком много запросов. Попробуйте позже.', uz: "So'rovlar juda ko'p. Keyinroq urinib ko'ring." },
  'Please wait before asking for another code.': { ru: 'Подождите немного, прежде чем запрашивать новый код.', uz: "Yangi kod so'rashdan oldin biroz kuting." },
  'Too many codes requested for this number. Try again later.': {
    ru: 'Для этого номера запрошено слишком много кодов. Попробуйте позже.',
    uz: "Bu raqam uchun juda ko'p kod so'raldi. Keyinroq urinib ko'ring.",
  },
  'Too many attempts. Try again later.': { ru: 'Слишком много попыток. Попробуйте позже.', uz: "Urinishlar juda ko'p. Keyinroq urinib ko'ring." },

  // mobile app: profile
  'Full name must be between 2 and 80 characters.': { ru: 'Имя должно содержать от 2 до 80 символов.', uz: "Ism 2 dan 80 tagacha belgidan iborat bo'lishi kerak." },
  'Birth date must be a past date written as YYYY-MM-DD.': {
    ru: 'Дата рождения должна быть в прошлом и в формате ГГГГ-ММ-ДД.',
    uz: "Tug'ilgan sana o'tgan sana bo'lishi va YYYY-MM-DD ko'rinishida yozilishi kerak.",
  },

  // mobile app: cart and checkout
  'Choose a branch that exists.': { ru: 'Выберите существующий филиал.', uz: 'Mavjud filialni tanlang.' },
  'lines must be a list of { menuItemId, qty }.': { ru: 'lines должен быть списком { menuItemId, qty }.', uz: "lines { menuItemId, qty } ro'yxati bo'lishi kerak." },
  'Every line needs a menuItemId.': { ru: 'В каждой строке нужен menuItemId.', uz: "Har bir qatorda menuItemId bo'lishi kerak." },
  'Your cart is empty.': { ru: 'Ваша корзина пуста.', uz: "Savatingiz bo'sh." },
  'note must be text.': { ru: 'Комментарий должен быть текстом.', uz: "Izoh matn bo'lishi kerak." },
  'Tell us your name (2–80 characters) so the barista can call it.': {
    ru: 'Укажите имя (2–80 символов), чтобы бариста мог вас позвать.',
    uz: 'Barista sizni chaqira olishi uchun ismingizni kiriting (2–80 belgi).',
  },
  'Enter a valid phone number, or leave it out.': { ru: 'Введите корректный номер телефона или оставьте поле пустым.', uz: "To'g'ri telefon raqamini kiriting yoki bo'sh qoldiring." },
  'Choose the branch that should prepare your order.': { ru: 'Выберите филиал, который приготовит ваш заказ.', uz: 'Buyurtmangizni tayyorlaydigan filialni tanlang.' },
  'That branch is no longer available. Choose another.': { ru: 'Этот филиал больше недоступен. Выберите другой.', uz: 'Bu filial endi mavjud emas. Boshqasini tanlang.' },
  'Some items in your cart are no longer available.': { ru: 'Некоторых позиций из корзины больше нет в наличии.', uz: "Savatingizdagi ba'zi mahsulotlar endi mavjud emas." },
  'Too many orders. Sign in, or try again later.': { ru: 'Слишком много заказов. Войдите в аккаунт или попробуйте позже.', uz: "Buyurtmalar juda ko'p. Tizimga kiring yoki keyinroq urinib ko'ring." },
  'That size is not available for this item.': { ru: 'Этот размер недоступен для этой позиции.', uz: "Bu mahsulot uchun bunday o'lcham mavjud emas." },
  'A size you chose is no longer available.': { ru: 'Выбранный размер больше недоступен.', uz: "Siz tanlagan o'lcham endi mavjud emas." },
  'Your cart just changed. Review it and try again.': { ru: 'Корзина только что изменилась. Проверьте её и попробуйте снова.', uz: "Savatingiz hozirgina o'zgardi. Tekshirib, qayta urinib ko'ring." },

  // shop: products and stock (docs/products.md)
  'Product not found': { ru: 'Товар не найден', uz: 'Mahsulot topilmadi' },
  'Product name is required.': { ru: 'Укажите название товара.', uz: "Mahsulot nomini ko'rsating." },
  'Add at least one variant with a label and a price.': { ru: 'Добавьте хотя бы один вариант с названием и ценой.', uz: "Nomi va narxi bor kamida bitta variant qo'shing." },
  'Every variant needs a label and a price greater than zero.': { ru: 'У каждого варианта должны быть название и цена больше нуля.', uz: "Har bir variantda nom va noldan katta narx bo'lishi kerak." },
  'Weight must be between 1 and 100000 g.': { ru: 'Вес должен быть от 1 до 100000 г.', uz: "Og'irlik 1 dan 100000 g gacha bo'lishi kerak." },
  'Each barcode can be used only once.': { ru: 'Каждый штрихкод можно указать только один раз.', uz: 'Har bir shtrix-kod faqat bir marta ishlatiladi.' },
  'Another product already uses that barcode.': { ru: 'Этот штрихкод уже есть у другого товара.', uz: 'Bu shtrix-kod boshqa mahsulotga biriktirilgan.' },
  'Arabica share and SCA score must be between 0 and 100.': { ru: 'Доля арабики и балл SCA — от 0 до 100.', uz: "Arabika ulushi va SCA balli 0 dan 100 gacha bo'lishi kerak." },
  'Taste notes must be a list.': { ru: 'Вкусовые ноты должны быть списком.', uz: "Ta'm notalari ro'yxat bo'lishi kerak." },
  'Grind options must be a list.': { ru: 'Варианты помола должны быть списком.', uz: "Maydalash turlari ro'yxat bo'lishi kerak." },
  'A branch still has that variant in stock. Switch it off instead of removing it.': {
    ru: 'Этот вариант ещё есть на складе филиала. Выключите его вместо удаления.',
    uz: "Bu variant hali filial qoldig'ida bor. O'chirish o'rniga uni nofaol qiling.",
  },
  'imageUrls can only reorder the photos already uploaded.': { ru: 'imageUrls может только менять порядок загруженных фото.', uz: "imageUrls faqat yuklangan rasmlar tartibini o'zgartira oladi." },
  'The price of one unit must be a whole sum above zero, or left empty.': {
    ru: 'Цена за единицу — целая сумма больше нуля, или оставьте пустым.',
    uz: "Bir dona narxi noldan katta butun summa bo'lishi yoki bo'sh qolishi kerak.",
  },
  'Only the owner and managers can see costs and reports.': {
    ru: 'Себестоимость и отчёты видят только владелец и менеджеры.',
    uz: "Tannarx va hisobotlarni faqat egasi va menejerlar ko'radi.",
  },
  'Only the owner can correct a cost.': { ru: 'Исправить себестоимость может только владелец.', uz: "Tannarxni faqat egasi to'g'rilay oladi." },
  'Choose a period of at most 366 days.': { ru: 'Выберите период не больше 366 дней.', uz: "Ko'pi bilan 366 kunlik davrni tanlang." },
  'Choose the start and end dates.': { ru: 'Выберите даты начала и конца.', uz: 'Boshlanish va tugash sanasini tanlang.' },
  'This product is not archived.': { ru: 'Этот товар не в архиве.', uz: 'Bu mahsulot arxivda emas.' },
  'Accepted orders are still waiting for this product.': { ru: 'Этот товар ещё ждут принятые заказы.', uz: 'Bu mahsulotni hali qabul qilingan buyurtmalar kutmoqda.' },
  'listed must be true or false.': { ru: 'listed должен быть true или false.', uz: "listed true yoki false bo'lishi kerak." },
  'No product has that barcode.': { ru: 'Товара с таким штрихкодом нет.', uz: "Bunday shtrix-kodli mahsulot yo'q." },
  'Say why it is written off.': { ru: 'Укажите причину списания.', uz: 'Hisobdan chiqarish sababini yozing.' },
  'There are not that many on the shelf that are not held for orders.': {
    ru: 'Столько свободного товара (не отложенного под заказы) нет.',
    uz: "Buyurtmalarga band qilinmagan bunchalik mahsulot yo'q.",
  },
  'That count is lower than what is held for accepted orders.': {
    ru: 'Это количество меньше, чем отложено под принятые заказы.',
    uz: 'Bu son qabul qilingan buyurtmalarga band qilinganidan kam.',
  },
  'Not enough stock.': { ru: 'Недостаточно товара.', uz: 'Mahsulot yetarli emas.' },
  'Every product line needs a productId and a variantId.': { ru: 'В каждой строке товара нужны productId и variantId.', uz: "Har bir mahsulot qatorida productId va variantId bo'lishi kerak." },
  'That grind is not offered for this product.': { ru: 'Такой помол для этого товара недоступен.', uz: "Bu mahsulot uchun bunday maydalash turi yo'q." },
  'The branch has fewer of some products than you chose.': { ru: 'В филиале меньше некоторых товаров, чем вы выбрали.', uz: "Filialda ba'zi mahsulotlar siz tanlagandan kam." },

  // mobile app: push
  'Send deviceId, token and platform ("android" or "ios").': {
    ru: 'Передайте deviceId, token и platform ("android" или "ios").',
    uz: 'deviceId, token va platform ("android" yoki "ios") yuboring.',
  },
  'Send the deviceId.': { ru: 'Передайте deviceId.', uz: 'deviceId yuboring.' },
  'lang must be "uz", "ru" or "en".': { ru: 'lang должен быть "uz", "ru" или "en".', uz: 'lang "uz", "ru" yoki "en" bo\'lishi kerak.' },
};

const STATUS_WORDS: Record<string, Translations> = {
  pending: { ru: 'ожидает', uz: 'kutilmoqda' },
  new: { ru: 'новый', uz: 'yangi' },
  ready: { ru: 'готов', uz: 'tayyor' },
  completed: { ru: 'выдан', uz: 'berildi' },
  cancelled: { ru: 'отменён', uz: 'bekor qilindi' },
};

/** Messages with a value written into them. Each match returns the translations. */
const PATTERNS: [RegExp, (m: RegExpMatchArray) => Translations][] = [
  [/^qty must be a whole number from 1 to (\d+)\.$/, (m) => ({ ru: `Количество — целое число от 1 до ${m[1]}.`, uz: `Miqdor 1 dan ${m[1]} gacha butun son bo'lishi kerak.` })],
  [/^At most (\d+) of one item\.$/, (m) => ({ ru: `Не больше ${m[1]} шт. одной позиции.`, uz: `Bitta mahsulotdan ko'pi bilan ${m[1]} ta.` })],
  [/^At most (\d+) different items\.$/, (m) => ({ ru: `Не больше ${m[1]} разных позиций.`, uz: `Ko'pi bilan ${m[1]} xil mahsulot.` })],
  [/^Unknown menu item: (.+)\.$/, (m) => ({ ru: `Неизвестная позиция меню: ${m[1]}.`, uz: `Noma'lum menyu mahsuloti: ${m[1]}.` })],
  [/^(.+): that size is switched off\.$/, (m) => ({ ru: `${m[1]}: этот размер отключён.`, uz: `${m[1]}: bu o'lcham o'chirilgan.` })],
  [/^Reason must be at most (\d+) characters\.$/, (m) => ({ ru: `Причина — не более ${m[1]} символов.`, uz: `Sabab ko'pi bilan ${m[1]} belgidan iborat bo'lishi kerak.` })],
  [/^Note must be at most (\d+) characters\.$/, (m) => ({ ru: `Комментарий — не более ${m[1]} символов.`, uz: `Izoh ko'pi bilan ${m[1]} belgidan iborat bo'lishi kerak.` })],
  [/^The branch closes at (.+)\. Choose an earlier time\.$/, (m) => ({ ru: `Филиал закрывается в ${m[1]}. Выберите время пораньше.`, uz: `Filial ${m[1]} da yopiladi. Ertaroq vaqtni tanlang.` })],
  [/^(.+) is closed right now\.$/, (m) => ({ ru: `${m[1]} сейчас закрыт.`, uz: `${m[1]} hozir yopiq.` })],
  [/^Password must be at least (\d+) characters\.$/, (m) => ({ ru: `Пароль — не менее ${m[1]} символов.`, uz: `Parol kamida ${m[1]} ta belgidan iborat bo'lishi kerak.` })],
  [
    /^A ticket cannot go back from (\w+) to (\w+)\.$/,
    (m) => ({
      ru: `Чек нельзя вернуть из статуса «${STATUS_WORDS[m[1]]?.ru ?? m[1]}» в «${STATUS_WORDS[m[2]]?.ru ?? m[2]}».`,
      uz: `Chekni «${STATUS_WORDS[m[1]]?.uz ?? m[1]}» holatidan «${STATUS_WORDS[m[2]]?.uz ?? m[2]}» holatiga qaytarib bo'lmaydi.`,
    }),
  ],
  [/^At most (\d+) of one product\.$/, (m) => ({ ru: `Не больше ${m[1]} шт. одного товара.`, uz: `Bitta mahsulotdan ko'pi bilan ${m[1]} ta.` })],
  [/^At most (\d+) variants\.$/, (m) => ({ ru: `Не больше ${m[1]} вариантов.`, uz: `Ko'pi bilan ${m[1]} ta variant.` })],
  [/^At most (\d+) taste notes\.$/, (m) => ({ ru: `Не больше ${m[1]} вкусовых нот.`, uz: `Ko'pi bilan ${m[1]} ta ta'm notasi.` })],
  [/^At most (\d+) photos per product\.$/, (m) => ({ ru: `Не больше ${m[1]} фото у товара.`, uz: `Bitta mahsulotga ko'pi bilan ${m[1]} ta rasm.` })],
  [/^Add from (\d+) to (\d+) lines\.$/, (m) => ({ ru: `Добавьте от ${m[1]} до ${m[2]} строк.`, uz: `${m[1]} dan ${m[2]} tagacha qator qo'shing.` })],
  [/^Unknown product: (.+)\.$/, (m) => ({ ru: `Неизвестный товар: ${m[1]}.`, uz: `Noma'lum mahsulot: ${m[1]}.` })],
  [/^Category must be one of (.+)\.$/, (m) => ({ ru: `Категория: одно из ${m[1]}.`, uz: `Kategoriya: ${m[1]} dan biri.` })],
  [/^Process must be one of (.+), or blank\.$/, (m) => ({ ru: `Обработка: одно из ${m[1]} или пусто.`, uz: `Ishlov usuli: ${m[1]} dan biri yoki bo'sh.` })],
  [/^Sum per point must be a whole number from (\d+) to (\d+)\.$/, (m) => ({ ru: `Сумма за балл — целое число от ${m[1]} до ${m[2]}.`, uz: `Bir ball uchun summa ${m[1]} dan ${m[2]} gacha butun son bo'lishi kerak.` })],
  [/^Quantity must be a whole number from (\d+) to (\d+)\.$/, (m) => ({ ru: `Количество — целое число от ${m[1]} до ${m[2]}.`, uz: `Miqdor ${m[1]} dan ${m[2]} gacha butun son bo'lishi kerak.` })],
  [/^Not enough (.+): (\d+) left\.$/, (m) => ({ ru: `Недостаточно: ${m[1]}. Осталось ${m[2]}.`, uz: `Yetarli emas: ${m[1]}. ${m[2]} ta qoldi.` })],
  [/^(.+) is not sold at this branch\.$/, (m) => ({ ru: `${m[1]} не продаётся в этом филиале.`, uz: `${m[1]} bu filialda sotilmaydi.` })],
  [/^Roast must be one of (.+), or blank\.$/, (m) => ({ ru: `Обжарка: одно из ${m[1]} или пусто.`, uz: `Qovurilishi: ${m[1]} dan biri yoki bo'sh.` })],
  [
    /^Ingredients must be a list of at most (\d+) rows, each with a name\.$/,
    (m) => ({ ru: `Состав — не более ${m[1]} строк, у каждой должно быть название.`, uz: `Tarkib ko'pi bilan ${m[1]} qatordan iborat va har birida nom bo'lishi kerak.` }),
  ],
];

/** The message in `lang`, or unchanged when it is English or has no translation yet. */
export function translateError(message: string, lang: Lang): string {
  if (lang === 'en') return message;
  const exact = MESSAGES[message];
  if (exact) return exact[lang];
  for (const [re, build] of PATTERNS) {
    const m = message.match(re);
    if (m) return build(m)[lang];
  }
  return message;
}

/**
 * Reads the request's language and translates `{ error }` in any JSON answer.
 * Mounted once in index.ts, ahead of every router, so no controller has to
 * think about it.
 */
export function localize(req: Request, res: Response, next: NextFunction) {
  const lang = readLang(req);
  req.lang = lang;
  res.vary('Accept-Language');
  res.setHeader('Content-Language', lang);

  const json = res.json.bind(res);
  res.json = (body?: unknown) => {
    if (lang !== 'en' && body && typeof body === 'object' && typeof (body as { error?: unknown }).error === 'string') {
      const b = body as { error: string };
      return json({ ...b, error: translateError(b.error, lang) });
    }
    return json(body);
  };
  next();
}

/* — Text the server writes itself: the OTP SMS and order-status pushes. — */

export function otpSmsText(lang: Lang, code: string, minutes: number): string {
  switch (lang) {
    case 'ru':
      return `Robusta: ваш код ${code}. Действует ${minutes} мин.`;
    case 'uz':
      return `Robusta: kodingiz ${code}. ${minutes} daqiqa amal qiladi.`;
    default:
      return `Robusta: your code is ${code}. It expires in ${minutes} minutes.`;
  }
}

/** Used when the branch has since been removed. The brand name reads naturally in every sentence below. */
export function unknownCafe(lang: Lang): string {
  return lang === 'en' ? 'the café' : 'Robusta';
}

export type StatusNotice = 'confirmed' | 'ready' | 'completed' | 'timeout' | 'declined' | 'cancelled';

/** The push for one step of an app ticket. `id` is the ticket number, `cafe` the branch name. */
export function statusNoticeText(kind: StatusNotice, lang: Lang, id: string, cafe: string): { title: string; body: string } {
  const texts: Record<Lang, Record<StatusNotice, { title: string; body: string }>> = {
    en: {
      confirmed: { title: 'Your order is confirmed', body: `Order #${id} was accepted by ${cafe} and is being prepared.` },
      ready: { title: 'Your order is ready', body: `Order #${id} is ready for pickup at ${cafe}.` },
      completed: { title: 'Enjoy your order', body: `Order #${id} has been picked up. Thanks for visiting ${cafe}!` },
      timeout: { title: 'Your order was not accepted', body: `The café didn't respond in time to order #${id}. Please try your order again.` },
      declined: { title: 'Your order was declined', body: `The café couldn't accept order #${id}. Please try again.` },
      cancelled: { title: 'Your order was cancelled', body: `Order #${id} was cancelled by ${cafe}. Sorry for the inconvenience.` },
    },
    ru: {
      confirmed: { title: 'Заказ подтверждён', body: `${cafe} принял заказ #${id} и уже готовит его.` },
      ready: { title: 'Заказ готов', body: `Заказ #${id} готов — заберите его в ${cafe}.` },
      completed: { title: 'Приятного аппетита', body: `Заказ #${id} выдан. Спасибо, что выбрали ${cafe}!` },
      timeout: { title: 'Заказ не принят', body: `Кофейня не успела ответить на заказ #${id}. Пожалуйста, оформите его ещё раз.` },
      declined: { title: 'Заказ отклонён', body: `Кофейня не смогла принять заказ #${id}. Пожалуйста, попробуйте ещё раз.` },
      cancelled: { title: 'Заказ отменён', body: `${cafe} отменил заказ #${id}. Приносим извинения.` },
    },
    uz: {
      confirmed: { title: 'Buyurtmangiz tasdiqlandi', body: `${cafe} #${id} buyurtmani qabul qildi va tayyorlamoqda.` },
      ready: { title: 'Buyurtmangiz tayyor', body: `#${id} buyurtma tayyor. Uni ${cafe} filialidan olib ketishingiz mumkin.` },
      completed: { title: 'Yoqimli ishtaha', body: `#${id} buyurtma topshirildi. ${cafe} filialiga tashrifingiz uchun rahmat!` },
      timeout: { title: 'Buyurtma qabul qilinmadi', body: `Qahvaxona #${id} buyurtmaga o'z vaqtida javob bermadi. Iltimos, qayta buyurtma bering.` },
      declined: { title: 'Buyurtma rad etildi', body: `Qahvaxona #${id} buyurtmani qabul qila olmadi. Iltimos, qayta urinib ko'ring.` },
      cancelled: { title: 'Buyurtma bekor qilindi', body: `${cafe} #${id} buyurtmani bekor qildi. Noqulaylik uchun uzr so'raymiz.` },
    },
  };
  return texts[lang][kind];
}
