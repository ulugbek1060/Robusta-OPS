# Olib ketish vaqti

**Sana:** 2026-11-17 · **Qamrov:** server, mijoz ilovasi, xodimlar ilovasi, web branch paneli
**Andoza:** loyiha ildizidagi ikkita rasm (`photo_2026-11-17_10-53-23.jpg`, `photo_2026-11-17_10-53-28.jpg`)
**Mobil tafsilotlar:** [`robusta-mobile/docs/pickup-time.md`](../../robusta-mobile/docs/pickup-time.md)

Mijoz buyurtma berishdan oldin uni **qachon olib ketishini** tanlaydi, barista esa buyurtma qachon
tayyor bo'lishi kerakligini ko'radi.

## Mijoz nimani tanlaydi

| Variant | Ma'nosi | Serverga |
| --- | --- | --- |
| **Hozir** | Barista darhol boshlaydi. Tayyor bo'lish vaqti = hozir + tayyorlash vaqti | `{ "mode": "asap" }` |
| **15 daq** | 15 daqiqadan keyin olib ketadi | `{ "mode": "scheduled", "at": "<ISO>" }` |
| **Aniq vaqt** | Bugungi 10 daqiqalik slotlardan biri | `{ "mode": "scheduled", "at": "<ISO>" }` |

## Server

### Ma'lumot

- `Order.pickupMode`: `'asap' | 'scheduled'`.
- `Order.pickupAt`: `Date`, buyurtma **tayyor bo'lishi kerak** bo'lgan vaqt (ikkala holatda ham).
- Kassa buyurtmalarida ham, eski buyurtmalarda ham bu maydonlar yo'q.

### Tayyorlash vaqti (`lib/pickup.ts` → `prepEstimateMinutes`)

- Savatdagi mahsulotlarning eng katta `prepMinutes` qiymati olinadi, chunki ichimliklar parallel
  tayyorlanadi.
- Hech bir mahsulotda yozilmagan bo'lsa, 5 daqiqa.
- Natija 3–30 daqiqa oralig'ida ushlab turiladi.
- `GET/PUT /api/app/cart` javobida yangi `prepMinutes` maydoni bor. Ilova "Hozir"ning vaqtini shundan
  hisoblaydi.

### `POST /api/app/orders` → `pickup` (`readPickup`)

- Maydon yo'q bo'lsa yoki `asap` bo'lsa: `pickupAt = hozir + prepMinutes`. Eski ilovalar
  o'zgarishsiz ishlayveradi.
- `scheduled` uchun xatolar, hammasi `400 PICKUP_INVALID` va tarjima qilingan xabar bilan:
  - vaqt 2 daqiqadan ko'proq o'tib ketgan;
  - vaqt 12 soatdan uzoqroq;
  - filialning boshqa kunida;
  - filial yopilish vaqti (`closesAt`) dan keyin.
- Tayyorlash vaqtidan oldingi vaqt (masalan, mijoz savat ekranida uzoq turib qolgan bo'lsa) rad
  etilmaydi: u eng erta mumkin bo'lgan vaqtga suriladi.
- Yarim tundan o'tib ishlaydigan soatlar (`closesAt <= opensAt`) yopilish vaqti bilan tekshirilmaydi.
- Filial soatlari mahalliy vaqtda (`"HH:mm"`). Server ularni `BRANCH_UTC_OFFSET_MINUTES` orqali
  hisoblaydi, standart qiymati 300 (UTC+5, O'zbekiston). Sozlamalar: `config/orders.ts` → `PICKUP`.

Xodimlar API'si (`/api/admin/orders`, SSE oqimi) to'liq buyurtmani qaytaradi, shuning uchun
`pickupMode` va `pickupAt` u yerda o'z-o'zidan bor.

## Web branch paneli

- `components/PickupTag.tsx`:
  - "⚡ Hozir · 10:44 gacha tayyor";
  - "⏰ Olib ketish 11:20 · 35 daq qoldi". 10 daqiqadan kam qolsa yoki vaqt o'tib ketsa ("5 daq
    kechikdi") qizil bo'ladi.
- Qayerda ko'rsatiladi: jonli doskadagi chiptalarda (tayyor bo'lmaganlarida), qabul qilish oynasida
  (barista qabul qilishdan oldin buyurtma hozir kerakmi yoki keyinmi, ko'radi) va buyurtma
  tafsilotlarida.
- "Yangi" ustuni `pickupAt` bo'yicha tartiblanadi: keyinga rejalashtirilgan buyurtma o'z navbatini
  kutadi.
- Doska har 30 soniyada yangilanadi, "qoldi" yozuvi soatga ergashadi.

## Xodimlar ilovasi (`robusta-mobile-admin`)

- Web bilan bir xil: `lib/widgets/pickup_tag.dart` "Jonli" ekrandagi chiptada, qabul qilish oynasida
  va buyurtma oynasida ko'rinadi.
- "Yangi" yo'lagi `dueAt` bo'yicha tartiblanadi (`pickupAt ?? placedAt`).
- "Jonli" ekran har 30 soniyada yangilanadi.

## Sinov

2026-11-17 kuni vaqtinchalik MongoDB'da (port 27999), mehmon tokeni bilan tekshirildi:

| Holat | Natija |
| --- | --- |
| `asap` | 201, `pickupAt` = hozir + 5 daq |
| `pickup` maydonisiz (eski ilova) | 201, `asap` |
| +40 daq | 201, `scheduled` |
| +1 daq | 201, eng erta vaqtga (+5) surildi |
| −10 daq | 400 PICKUP_INVALID |
| +13 soat | 400 PICKUP_INVALID |
| Noto'g'ri `mode` | 400 PICKUP_INVALID |
| Filial yopilgandan keyin | 400 PICKUP_INVALID, o'zbekcha: "Filial 11:20 da yopiladi. Ertaroq vaqtni tanlang." |
| Yopilishdan oldin | 201 |
| Xodimlar API'si | `pickupMode` va `pickupAt` keladi |

`tsc` (server + client), `vite build` va ikkala Flutter ilovasida `flutter analyze` toza.

## O'zgargan fayllar (web)

| Fayl | O'zgarish |
| --- | --- |
| `server/src/lib/pickup.ts` | **yangi**: tayyorlash vaqti, `pickup` ni tekshirish |
| `server/src/config/orders.ts` | `PICKUP` sozlamalari |
| `server/src/models/Order.ts` | `pickupMode`, `pickupAt` |
| `server/src/controllers/appCart.controller.ts` | savatda `prepMinutes` |
| `server/src/controllers/appOrders.controller.ts` | `pickup` ni o'qish, saqlash, javobda qaytarish |
| `server/src/lib/i18n.ts` | xato matnlari (uz/ru) |
| `client/src/components/PickupTag.tsx` | **yangi** |
| `client/src/pages/admin/{AdminLiveOrders,PendingOrdersAlert,OrderDetailPanel}.tsx` | belgi, tartib, taymer |
| `client/src/types/order.ts`, `client/src/i18n/{en,uz,ru}.ts` | maydonlar va matnlar |
