# Mobile app: changing the language

The API speaks three languages: **Uzbek (`uz`, Latin script)**, **Russian (`ru`)** and **English (`en`)**.
The app picks one and tells the server; the server then answers in it. Nothing is stored per account —
the language travels with each request, plus once per device for push notifications.

What the language changes:

| What | How the server learns the language |
| --- | --- |
| `error` text in every error response | `Accept-Language` header on that request |
| The OTP SMS text | `Accept-Language` on `POST /auth/otp/request` |
| Order-status push notifications (title and body) | `lang` saved with the device by `PUT /push/token` |

What it does **not** change:

- **Machine-readable fields.** `code` (`CART_EMPTY`, `OTP_INCORRECT`, …), `status` (`pending`, `new`, `ready`,
  `completed`, `cancelled`), `cancelReason`, `channel` and menu `category` (`Coffee`, `Tea`, `Pastry`, `Food`,
  `Other`) are fixed English identifiers. Branch on them in code and show your own label (table below).
- **Owner-entered content.** Menu item names, descriptions, ingredients and branch names come back exactly as
  the owner typed them.
- **The push `data` payload.** `type`, `orderId`, `status`, `cancelReason`, `branchId` are identical in every language.

When the app sends no language, the server answers in English, exactly as before this change.

## 1. Send `Accept-Language` on every request

Add one header to every call under `/api/app`, set from the app's current language:

```
Accept-Language: uz
```

`ru` and `en` work the same way. Regional tags are accepted too (`uz-Latn-UZ`, `ru-RU`); only the first
part is read. If the header lists several languages, the first supported one wins and `q=` weights are ignored.
Anything else falls back to English.

For quick testing in a browser or curl, `?lang=uz` on the URL overrides the header.

Every response carries `Content-Language: uz|ru|en`, so you can confirm what the server used.

```bash
# A signed-in customer placing an order with an empty cart:
curl -s -X POST http://localhost:4100/api/app/orders \
  -H 'Authorization: Bearer <token>' -H 'Content-Type: application/json' \
  -H 'Accept-Language: ru' -d '{}'
# 400 → {"error":"Ваша корзина пуста.","code":"CART_EMPTY"}
# Same call with Accept-Language: uz → {"error":"Savatingiz bo'sh.","code":"CART_EMPTY"}
```

Set the header in one place, in the HTTP client's interceptor or base options, reading the language the
user picked. Then a language switch takes effect on the very next request, with nothing to re-fetch.

## 2. Tell the server the device's language for push notifications

Pushes are sent when staff act on an order, long after the app's last request, so the server can't use a
header for them. It uses the language saved with the device's FCM token instead.

`PUT /push/token` takes an optional `lang`:

```json
PUT /api/app/push/token
Authorization: Bearer <guest or customer token>

{ "deviceId": "8b1e…", "token": "<FCM token>", "platform": "android", "lang": "uz" }
```

- `lang`: `"uz"`, `"ru"` or `"en"`. Anything else gets `400` (`lang must be "uz", "ru" or "en".`).
- Leave `lang` out and the server uses the request's `Accept-Language`, so an app that already sends the
  header (step 1) gets this for free.
- Devices registered before this change, and registered with neither `lang` nor the header, get English pushes.

**On a language switch, call `PUT /push/token` again** with the same `deviceId` and token and the new
`lang`. It is the same idempotent call the app already makes at launch and on token refresh, and it only
overwrites this device's row. If the user has turned notifications off and the device is unregistered,
there is nothing to update.

Each of a person's devices keeps its own language, so a phone in Uzbek and a tablet in Russian each get
their own wording for the same order.

### Push texts

The `{cafe}` slot is the branch name. If the branch has since been removed, the text uses "the café"
in English and "Robusta" in Uzbek and Russian.

| Notice (`status` / `cancelReason`) | `uz` title | `ru` title |
| --- | --- | --- |
| `new` (accepted) | Buyurtmangiz tasdiqlandi | Заказ подтверждён |
| `ready` | Buyurtmangiz tayyor | Заказ готов |
| `completed` | Yoqimli ishtaha | Приятного аппетита |
| `cancelled` / `timeout` | Buyurtma qabul qilinmadi | Заказ не принят |
| `cancelled` / `declined` | Buyurtma rad etildi | Заказ отклонён |
| `cancelled` / `staff` | Buyurtma bekor qilindi | Заказ отменён |

## 3. The OTP SMS

The SMS text follows the `Accept-Language` of `POST /auth/otp/request`:

- `uz`: `Robusta: kodingiz 123456. 2 daqiqa amal qiladi.`
- `ru`: `Robusta: ваш код 123456. Действует 2 мин.`
- `en`: `Robusta: your code is 123456. It expires in 2 minutes.`

(The minutes come from the server's OTP lifetime.)

## 4. Labels for the fixed identifiers

These are the labels the web panels use. Use them so the app and the staff screens say the same thing.

| Value | `uz` | `ru` |
| --- | --- | --- |
| `status: pending` | Kutilmoqda | Ожидает |
| `status: new` | Yangi | Новый |
| `status: ready` | Tayyor | Готов |
| `status: completed` | Berildi | Выдан |
| `status: cancelled` | Bekor qilindi | Отменён |
| `category: Coffee` | Qahva | Кофе |
| `category: Tea` | Choy | Чай |
| `category: Pastry` | Pishiriqlar | Выпечка |
| `category: Food` | Taomlar | Еда |
| `category: Other` | Boshqa | Другое |
| `roast: Light` | Och | Светлая |
| `roast: Medium` | O'rtacha | Средняя |
| `roast: Dark` | To'q | Тёмная |

Prices are whole sum. Write the currency as `so'm` in Uzbek and English and `сум` in Russian.

## Checklist for the language switcher

1. Keep the chosen language in local storage. Until the user picks one, the app is in **Russian**
   (`ru`), whatever the phone's language (`LanguageController` in `lib/state/language_state.dart`).
2. Send `Accept-Language: <lang>` on every `/api/app` request, from one interceptor.
3. When the user changes the language:
   - update the stored value (the interceptor picks it up from then on);
   - if a push token is registered, call `PUT /push/token` with the same `deviceId`/`token` and the new `lang`;
   - re-render your own UI strings. Server data needs no reload: only `error` text depends on the language,
     and menu content is the same in every language.
4. Show the server's `error` text to the user as it comes. Branch your logic on `code`, never on the text.
