# Mobil: olib ketish vaqti

**Sana:** 2026-11-17 · **Server va web:** [`robusta-web/docs/pickup-time.md`](../../robusta-web/docs/pickup-time.md)
**Andoza:** loyiha ildizidagi ikkita rasm

## Savat: "Qachon olib ketasiz?"

`lib/features/cart/pickup_picker.dart` → `PickupPicker`. U savat ekranida, buyurtma kartochkasining
ostida turadi. (2026-11-17: uch segment va slotlar oynasi o'rniga bitta qator chiplar.)

- Gorizontal aylantiriladigan bitta qator chiplar:
  - birinchisi **Hozir**, ostida "~10:44" (hozir + `cart.prepMinutes`);
  - keyin bugungi vaqtlar har 10 daqiqada ("11:00", ostida "21 daq keyin").
- Birinchi vaqt "Hozir" tayyor bo'ladigan vaqtdan kamida 10 daqiqa keyin, 10 daqiqaga yaxlitlanadi.
- Oxirgi vaqt filial yopilishidan 10 daqiqa oldin. Yarim tundan o'tib ishlaydigan filialda, yoki
  ish vaqti o'qilmasa, keyingi 6 soat. Faqat bugungi kun.
- Tanlangan chip yashil. Bitta bosish bilan tanlanadi, alohida oyna yo'q.
- Ostida ⚡ belgisi bilan bitta qator:
  - "Hozir" uchun: "Barista hozir boshlaydi · 10:44 da tayyor";
  - vaqt uchun: "Barista 11:00 ga tayyorlab qo'yadi".
- Vaqtlar har 15 soniyada yangilanadi. Tanlangan vaqtga ulgurib bo'lmay qolsa (hozir + tayyorlash
  vaqtidan oldin), tanlov o'zi "Hozir" ga qaytadi.
- Bugun boshqa vaqt qolmagan bo'lsa, faqat "Hozir" chipi qoladi.

## Buyurtma berish

- `CartController.placeOrder(pickup: …)` → `POST /orders`, `pickup` maydoni bilan. U
  `PickupSelection.toJson` dan olinadi (`PickupSelection.now` yoki `PickupSelection.at(vaqt)`): `{mode: 'asap'}` yoki `{mode: 'scheduled', at: <UTC ISO>}`.
- Server `PICKUP_INVALID` qaytarsa (vaqt o'tib ketgan yoki filial yopilgan): serverning tarjima
  qilingan xabari ko'rsatiladi va tanlov "Hozir" ga qaytadi.
- Buyurtma berilgandan keyin tanlov yana "Hozir" bo'ladi.

## Buyurtma sahifasi

`order_detail_screen.dart` → `_PickupPill`. U filial nomining ostida turadi va buyurtma tugaguncha
yoki bekor qilinguncha ko'rinadi:

- "⏰ 11:20 da olib ketasiz" (tanlangan vaqt);
- "⚡ Taxminan 10:44 da tayyor" (hozir).

## Modellar

- `Cart.prepMinutes`: serverdan keladi, standart qiymati 5.
- `Order.pickupAt`, `Order.pickupScheduled`.
- `ApiCode.pickupInvalid`.

## Tekshiruv ro'yxati

- [ ] Savatda "Hozir" va undan keyin vaqt chiplari, qator aylantiriladi. Bir daqiqa kuting: vaqtlar siljiydi.
- [ ] Oxirgi chip yopilishdan 10 daqiqa oldin, keyingi vaqt yo'q.
- [ ] Vaqt tanlanadi → chip yashil, pastdagi yozuv "… ga tayyorlab qo'yadi".
- [ ] Buyurtma beriladi → buyurtma sahifasida "11:20 da olib ketasiz".
- [ ] Xodimlar ilovasida va web panelda chiptada olib ketish vaqti ko'rinadi.
- [ ] Qorong'i rejimda chiplar o'qiladi.

`flutter analyze` toza. `flutter test`: `test/pickup_test.dart` dagi 4 ta yangi test o'tadi;
avvaldan yiqiladigan 10 ta test yiqiladi, yangi yiqilish yo'q.
