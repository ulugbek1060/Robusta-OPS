# Bannerlar: mobil ilovada reklama rasmlari

**Sana:** 2026-11-19 · **Holat:** 1–4-bosqichlar qilindi (2026-11-19). Ochiq savollar standart qiymatlar
bilan hal qilindi: 2:1, 10 ta yoqilgan, til rasmlari bor, bosish amali yo'q. Diskda kesh
(`cached_network_image`) hali qo'shilmagan: hozircha `Image.network` + keyingi slaydni `precacheImage`.
**Qamrov:** server, owner paneli (`client/src/pages/owner`), mijoz ilovasi (`robusta-mobile`)
**Bog'liq:** [`menu-active-and-branches.md`](menu-active-and-branches.md) (qaysi filial ilovada ko'rinadi),
[`mobile-language.md`](mobile-language.md) (ilova tillari), `server/src/lib/upload.ts` (rasm yuklash)

## Maqsad

Mijoz ilovasining bosh sahifasida aylanib turadigan **banner** qatori: aksiyalar, yangi ichimliklar,
yangi filial ochilishi va hokazo. Bannerda **faqat rasm** bo'ladi: sarlavha, matn, tugma yo'q. Kerakli
yozuv bo'lsa, u dizaynerda rasmning o'ziga chiziladi.

Bannerlarni **faqat owner** boshqaradi: qo'shadi, rasmini almashtiradi, yoqadi/o'chiradi, tartibini
o'zgartiradi, muddat va filial belgilaydi, o'chiradi. Ilovaga reliz chiqarmasdan o'zgaradi.

### Nima kirmaydi (1-bosqich)

- Bannerga bosganda hech narsa bo'lmaydi (havola, ichimlikka o'tish yo'q). Pastda "Keyingi bosqichlar"ga qarang.
- Ko'rishlar va bosishlar statistikasi yo'q.
- Xodimlar (branch paneli, `robusta-mobile-admin`) bannerlarni ko'rmaydi va boshqarmaydi.
- Push-xabar yuborilmaydi.

## Hozirgi holat

| Nima | Qayerda | Holat |
| --- | --- | --- |
| Rasm yuklash | `lib/upload.ts`, `uploadImage` | JPG/PNG/WebP, 2 MB gacha, tasodifiy nom, `/uploads/<nom>` |
| Rasm berish | `index.ts`, `express.static` | `maxAge: 1y, immutable`: nom o'zgarmasa rasm qayta yuklanmaydi |
| Eski faylni o'chirish | `removeUploadedFile` | Faqat o'zimizning `/uploads/...` fayllar |
| Filial ko'rinishi | `lib/branchVisibility.ts` | `archived != true` va `active != false` |
| Ilova bosh sahifasi | `features/home/home_screen.dart` | Sarlavha → filial kartasi → faol buyurtma → filiallar → top → do'kon → qidiruv → menyu |
| Rasm ko'rsatish | `Image.network` | Faqat xotiradagi kesh, diskda kesh yo'q |

Banner uchun hech narsa yo'q: model, API, owner sahifasi, ilova bo'limi yangidan qilinadi.

## 1. Ma'lumot modeli

Yangi kolleksiya `Banner` (`server/src/models/Banner.ts`):

| Maydon | Turi | Majburiy | Ma'nosi |
| --- | --- | --- | --- |
| `id` | string | ha | Ochiq identifikator (`bnr-<random>`), Mongo `_id` tashqariga chiqmaydi |
| `image` | string | ha | Asosiy rasm, `/uploads/...`. Tilga mos rasm bo'lmasa shu ko'rsatiladi |
| `images` | `{ uz?, ru?, en? }` | yo'q | Tilga xos rasmlar (rasmda matn bo'lsa). Bo'sh bo'lsa `image` ishlatiladi |
| `alt` | string | yo'q | Ekranni o'qish dasturi (TalkBack/VoiceOver) uchun qisqa tavsif. Ekranda **ko'rinmaydi** |
| `active` | boolean | ha | Owner qo'lda yoqadi/o'chiradi. Standart: `true` |
| `startsAt` | Date \| null | yo'q | Shu vaqtdan ko'rinadi. `null` = darhol |
| `endsAt` | Date \| null | yo'q | Shu vaqtgacha ko'rinadi. `null` = muddatsiz |
| `branchIds` | string[] | ha | Qaysi filiallarda. **Bo'sh massiv = barcha filiallar** |
| `sort` | number | ha | Tartib: kichigi oldin. Yangi banner oxiriga qo'shiladi (`max + 1`) |
| `createdAt`, `updatedAt` | Date | ha | |
| `createdBy`, `updatedBy` | string | ha | Owner id, kim o'zgartirgani |

Indekslar: `{ active: 1, sort: 1 }` (ilova so'rovi), `{ id: 1 }` unique.

**O'chirish arxivsiz:** banner o'chirilsa, hujjat ham, rasm fayllari ham o'chadi. Bannerni vaqtincha
yashirish uchun `active: false` ishlatiladi. Bannerning tarixi kerak emas: unda pul yoki ball yo'q.

### Banner holati (hisoblanadi, saqlanmaydi)

Owner panelida va ilova filtrlashda bir xil qoida bilan hisoblanadi:

| Holat | Shart | Ilovada ko'rinadimi |
| --- | --- | --- |
| **O'chirilgan** | `active = false` | Yo'q |
| **Rejalashtirilgan** | `active` va `startsAt > hozir` | Yo'q (vaqti kelganda o'zi chiqadi) |
| **Muddati o'tgan** | `active` va `endsAt <= hozir` | Yo'q |
| **Hech qayerda yo'q** | `active`, muddat ichida, lekin `branchIds` dagi **barcha** filiallar arxivlangan yoki o'chirilgan | Yo'q. Owner panelida ogohlantirish |
| **Faol** | qolgan hamma holat | Ha |

## 2. Rasm talablari

| Talab | Qiymat | Sabab |
| --- | --- | --- |
| Format | JPG, PNG, WebP | Mavjud `uploadImage` bilan bir xil |
| Hajm | 2 MB gacha | Mavjud limit. Ilova mobil internetda ham tez ochilishi kerak |
| Nisbat | **2:1** (masalan 1200 × 600) | Ilovadagi kartaning nisbati. Boshqa nisbat qirqiladi (`BoxFit.cover`) |
| Minimal o'lcham | 1000 × 500 | Katta ekranli telefonlarda xira ko'rinmasligi uchun |
| Xavfsiz zona | Chetlardan 6% ichkarida | Burchaklar yumaloqlanadi, nuqtalar (indikator) pastda turadi: matn chetga yopishmasin |

**Tekshiruv qayerda:**

- **Owner panelida (yuklashdan oldin):** brauzer rasmni o'qib, `naturalWidth/naturalHeight` ni tekshiradi.
  O'lcham kichik bo'lsa xato, nisbat 2:1 dan 10% dan ko'p farq qilsa **ogohlantirish** (taqiq emas) va
  ilovada qanday qirqilishini ko'rsatadigan oldindan ko'rish.
- **Serverda:** format va hajmni `uploadImage` tekshiradi. O'lchamni tekshirish uchun `image-size`
  paketi (kichik, native kodsiz) qo'shiladi: 1000 × 500 dan kichik bo'lsa `400`, fayl o'chiriladi.
  Brauzer tekshiruvi chetlab o'tilishi mumkin, server oxirgi so'z.

Rasm qayta ishlanmaydi (siqish, o'lcham o'zgartirish yo'q): owner tayyor rasm yuklaydi. Kerak bo'lsa
keyinroq `sharp` bilan qo'shiladi.

## 3. Server API

### Owner (`/api/owner/banners`, owner cookie)

| So'rov | Tana | Natija |
| --- | --- | --- |
| `GET /owner/banners` | | Barcha bannerlar `sort` bo'yicha, har biriga hisoblangan `state` bilan. Sahifalanmaydi (pastdagi limitga qarang) |
| `POST /owner/banners` | multipart: `image` + maydonlar | Yangi banner. **Rasmsiz yaratib bo'lmaydi**: rasm va ma'lumot bitta so'rovda keladi, shuning uchun rasmsiz "yarim" banner hech qachon paydo bo'lmaydi |
| `PATCH /owner/banners/:id` | `{ active?, startsAt?, endsAt?, branchIds?, alt? }` | O'zgartirish |
| `PUT /owner/banners/:id/image` | multipart `image` | Asosiy rasmni almashtirish. Eski fayl o'chiriladi |
| `PUT /owner/banners/:id/image/:lang` | multipart `image` | `uz`/`ru`/`en` rasmini qo'yish yoki almashtirish |
| `DELETE /owner/banners/:id/image/:lang` | | Til rasmini olib tashlash (asosiyga qaytadi) |
| `PUT /owner/banners/order` | `{ ids: string[] }` | Yangi tartib. `ids` **barcha** banner id larini aynan bir martadan o'z ichiga olishi shart, aks holda `409` (pastga qarang) |
| `DELETE /owner/banners/:id` | | Banner va uning **barcha** rasm fayllari o'chadi |

**Validatsiya (server, `400` va tushunarli xabar):**

- `startsAt` va `endsAt` ikkalasi berilsa, `endsAt > startsAt` bo'lishi shart.
- `endsAt` o'tmishda bo'lsa: saqlanadi (owner eski bannerni ko'rib turishi mumkin), lekin javobda
  `state: "expired"`, panel ogohlantiradi.
- `branchIds` dagi har bir id mavjud filial bo'lishi shart (arxivlangani ham mumkin, lekin mavjud bo'lsin).
  Takrorlar olib tashlanadi.
- `alt` 150 belgigacha.
- **Limit:** bir vaqtda ko'pi bilan **10 ta yoqilgan** (`active: true`) banner. 11-sini yoqish yoki yoqilgan
  holda yaratish `400`: "Avval boshqa bannerni o'chiring". Jami bannerlar (o'chirilganlar bilan) 50 tagacha.
  Ilovada 10 tadan ko'p slayd foydasiz, ro'yxat esa kichik qoladi, shuning uchun sahifalash kerak emas.

**Tartib va bir vaqtda tahrirlash:** owner ikki oynada ishlayotgan bo'lsa, eski ro'yxat bilan tartib
yuborilishi mumkin. Shuning uchun `PUT /order` to'liq ro'yxatni talab qiladi: o'rtada banner qo'shilgan
yoki o'chirilgan bo'lsa id lar mos kelmaydi, server `409 BANNERS_CHANGED` qaytaradi, panel ro'yxatni qayta
yuklab "Ro'yxat boshqa joyda o'zgardi" deydi.

**Fayllar:** rasm almashtirilganda yoki banner o'chirilganda eski fayl `removeUploadedFile` bilan o'chadi.
Yangi rasm yangi tasodifiy nom oladi, shuning uchun `immutable` kesh muammo qilmaydi: ilova yangi
URL ni ko'radi va yangi rasmni yuklaydi. Validatsiya yiqilsa (masalan sana xato), multer saqlagan fayl
ham o'chiriladi, uploads papkasida yetim fayl qolmaydi.

### Mijoz ilovasi (`/api/app/banners`, ochiq, token shart emas)

```
GET /api/app/banners?branchId=<id>
Accept-Language: uz | ru | en
```

Javob: faqat **faol** bannerlar, `sort` bo'yicha, ko'pi bilan 10 ta.

```json
{
  "docs": [
    { "id": "bnr-7f3a", "image": "/uploads/9c1e....webp", "alt": "Kuzgi aksiya: ikkinchi latte 50%" }
  ]
}
```

- `image` allaqachon tilga moslangan: so'ralgan tilning rasmi bo'lsa o'sha, bo'lmasa asosiy rasm. Ilova
  tanlamaydi, server tanlaydi (mavjud `localize` middleware tilni beradi).
- Ilovaga faqat `id`, `image`, `alt` ketadi: `active`, sanalar, `branchIds`, `createdBy` ko'rinmaydi.
  O'chirilgan va rejalashtirilgan bannerlar hech qachon ilovaga chiqmaydi (oldindan "sizib chiqmaydi").
- **Filial bo'yicha filtr:**
  - `branchId` berilgan va ko'rinadigan filial: `branchIds` bo'sh **yoki** shu filialni o'z ichiga olgan bannerlar.
  - `branchId` berilmagan (mijoz hali filial tanlamagan): faqat **barcha filiallar** uchun bannerlar (`branchIds` bo'sh).
  - `branchId` yo'q, arxivlangan yoki o'chirilgan filial: `readBranchParam` → `undefined` → `branchId` berilmagandek
    ishlaydi (404 emas: banner kichik narsa, bosh sahifa yiqilmasin).
  - Banner bir nechta filialga belgilangan, ulardan biri arxivlangan: qolganlarida ko'rinaveradi.
- **Vaqt:** `startsAt <= hozir < endsAt` serverning soati bilan (UTC saqlanadi). Owner panelida sana va vaqt
  **Toshkent vaqtida (UTC+5)** kiritiladi va ko'rsatiladi, serverga ISO bilan ketadi. Shuning uchun "1-dekabr
  00:00 dan" Toshkentda yarim tunda boshlanadi, server qayerda turishidan qat'i nazar.
- **Kesh:** `Cache-Control: public, max-age=60`. Owner bannerni o'chirsa, ilovada ko'pi bilan ~1 daqiqa
  ko'rinib turishi mumkin: bu qabul qilinadi.

## 4. Owner paneli

Yangi bo'lim **"Bannerlar"** (`OwnerPanel` tablari, Loyalty dan keyin, ikonka `Image`).

### Ro'yxat

- Har banner bitta qator/karta: 2:1 kichik rasm, holat yorlig'i (Faol / O'chirilgan / Rejalashtirilgan /
  Muddati o'tgan / Hech qayerda yo'q), muddat ("1-dek – 31-dek" yoki "Muddatsiz"), filiallar ("Barcha
  filiallar" yoki "3 filial"), til rasmlari belgisi (UZ RU EN), yoqish/o'chirish tugmasi.
- **Tartib:** ushlab sudrash (desktop) va ↑ / ↓ tugmalari (telefon va klaviatura uchun). O'zgartirish darhol
  saqlanadi; xato bo'lsa eski tartibga qaytadi va xabar chiqadi.
- Tepada: "Ilovada hozir N ta banner ko'rinadi" va **ilova ko'rinishida oldindan ko'rish** (telefon ramkasida
  aylanadigan qator, filial va til tanlab).
- Bo'sh holat: "Hali banner yo'q" + "Banner qo'shish" tugmasi + rasm talablari (2:1, 1200 × 600, 2 MB).
- 10 ta yoqilgan bo'lsa: yoqish tugmalari o'chiq, sababi yozilgan.

### Qo'shish / tahrirlash oynasi

1. **Rasm** (majburiy): tanlash yoki sudrab tashlash. Tanlangan zahoti 2:1 ramkada oldindan ko'rsatiladi,
   xavfsiz zona chiziqlari bilan. Kichik o'lcham: xato, saqlab bo'lmaydi. Nisbat noto'g'ri: ogohlantirish.
2. **Til rasmlari** (ixtiyoriy, yig'ilgan bo'lim): "Rasmda matn bormi? Har til uchun alohida rasm qo'ying".
   UZ / RU / EN uchun alohida joy, har biri olib tashlanadi.
3. **Filiallar:** "Barcha filiallar" (standart) yoki ro'yxatdan tanlash. Arxivlangan va o'chirilgan filiallar
   ro'yxatda kulrang va "ilovada ko'rinmaydi" deb belgilangan.
4. **Muddat:** "Boshlanish" va "Tugash" (ikkalasi ixtiyoriy, Toshkent vaqti).
5. **Tavsif (ixtiyoriy):** "Ilovada ko'rinmaydi, ko'zi ojiz foydalanuvchilar uchun ovozda o'qiladi".
6. **Yoqilgan** belgisi.

Saqlash tugmasi yuklash davomida bloklanadi (ikki marta bosib ikkita banner yaratmaslik uchun). Yuklash
yiqilsa (tarmoq, 2 MB dan katta), oyna yopilmaydi, kiritilganlar saqlanib qoladi.

### O'chirish

Tasdiqlash oynasi: "Banner va uning rasmlari butunlay o'chiriladi. Bu amalni qaytarib bo'lmaydi.
Vaqtincha yashirish uchun o'chirish o'rniga uni o'chirib qo'ying (toggle)."

## 5. Mijoz ilovasi

### Joylashuvi

Bosh sahifada `_ActiveOrder` dan keyin, `BranchCarousel` dan oldin:

```
Sarlavha → Filial kartasi → Faol buyurtma → [BANNERLAR] → Filiallar → Top → Do'kon → Qidiruv → Menyu
```

Qidiruv yozilganda boshqa qatorlar kabi yashiriladi.

### Ko'rinish va xatti-harakat

| Holat | Nima bo'ladi |
| --- | --- |
| Banner yo'q (bo'sh ro'yxat) | Bo'lim **umuman ko'rinmaydi**, joy qoldirmaydi |
| 1 ta banner | Bitta karta, aylanmaydi, nuqtalar (indikator) yo'q |
| 2–10 ta banner | `PageView`, keyingi karta chetidan ozgina ko'rinadi (`viewportFraction ≈ 0.92`), pastda nuqtalar |
| Avto-aylanish | Har 5 soniyada, cheksiz (oxiridan boshiga). Foydalanuvchi surgandan keyin 8 soniya to'xtaydi |
| Avto-aylanish to'xtaydi | Bo'lim ekrandan chiqib ketganda, ilova fonga o'tganda (`AppLifecycleState.paused`), boshqa tabga o'tilganda, tizimda "harakatni kamaytirish" yoqilgan bo'lsa (`MediaQuery.disableAnimations`) |
| Yuklanmoqda (birinchi marta) | 2:1 kulrang skeleton, shimmer bilan. Ma'lumot kelguncha sahifa sakramasligi uchun joy band |
| Bitta rasm yuklanmadi | O'sha karta brend naqshi (filial kartasidagi kabi) bilan ko'rsatiladi, qolganlari ishlayveradi |
| So'rov yiqildi (tarmoq yo'q, server xatosi) | Oxirgi muvaffaqiyatli ro'yxat bo'lsa o'sha qoladi; bo'lmasa bo'lim yashiriladi. **Xato xabari chiqmaydi**: banner bosh sahifani buzmasligi kerak |
| Pastga tortib yangilash (`LogoRefresh`) | Bannerlar ham qayta so'raladi |
| Filial almashtirildi | Shu filial uchun ro'yxat qayta so'raladi, birinchi slaydga qaytadi |
| Til almashtirildi | Qayta so'raladi (rasm tilga qarab boshqa bo'lishi mumkin) |
| Bannerga bosish | Hech narsa (1-bosqich). Bosilish effekti (ripple) ham yo'q, aks holda foydalanuvchi bir narsa ochilishini kutadi |
| Qorong'i mavzu | Rasm o'zgarmaydi; skeleton va nuqtalar mavzuga moslashadi |
| Planshet / keng ekran | Karta 2:1 nisbatda qoladi, kengligi `min(ekran, 720)`, markazda |
| Ekran o'qish dasturi | `Semantics(image: true, label: alt)`. `alt` bo'sh bo'lsa: "Banner 2 / 5". Avto-aylanish o'chiriladi (`MediaQuery.accessibleNavigation`) |

### Kod

- `data/models/banner.dart`: `Banner { id, image, alt }`, `fromJson`.
- `data/repositories/banner_repository.dart`: `list({branchId})` → `GET /banners`.
- `state/`: `bannersProvider` (Riverpod `FutureProvider`, tanlangan filial va tilni kuzatadi; xato bo'lsa
  oldingi qiymatni saqlaydi).
- `features/home/banner_carousel.dart`: yuqoridagi xatti-harakat. Keyingi slayd rasmi `precacheImage` bilan
  oldindan yuklanadi, shunda o'tishda oq joy ko'rinmaydi.
- Diskda kesh: hozir ilovada yo'q (`Image.network` faqat xotirada). Bannerlar uchun `cached_network_image`
  qo'shish tavsiya etiladi: har ochilishda 2 MB lik rasmlar qayta yuklanmaydi. Rasm URL lari o'zgarmas
  (yangi rasm = yangi nom), shuning uchun eskirgan kesh xavfi yo'q.

## 6. Chekka holatlar (barchasi bir joyda)

| # | Holat | Kutilgan natija |
| --- | --- | --- |
| 1 | Birorta banner yo'q | Ilovada bo'lim yo'q; panelda bo'sh holat |
| 2 | Hamma bannerlar o'chirilgan / muddati o'tgan | Ilovada bo'lim yo'q |
| 3 | Banner rejalashtirilgan, vaqti keldi | Hech kim hech narsa qilmaydi: keyingi so'rovda (≤ 60 s kesh) o'zi chiqadi |
| 4 | Muddat tugadi, ilova ochiq turibdi | Ro'yxat keyingi yangilanishda (pastga tortish, filial/til almashtirish, ilovani qayta ochish) yo'qoladi. Ochiq ekranda bir necha daqiqa qolishi qabul qilinadi |
| 5 | `endsAt <= startsAt` | Server `400`, panel maydon yonida xato |
| 6 | Mijoz filial tanlamagan | Faqat "barcha filiallar" bannerlari |
| 7 | Banner faqat A filialga, mijoz B da | B da ko'rinmaydi |
| 8 | Bannerdagi yagona filial arxivlandi | Banner hech qayerda ko'rinmaydi, panelda "Hech qayerda yo'q" ogohlantirishi |
| 9 | `branchId` noto'g'ri yoki arxivlangan | Filialsiz deb ishlanadi (6-holat), 404 emas |
| 10 | Mijoz tili RU, faqat UZ rasmi bor | Asosiy rasm (`image`) ko'rsatiladi |
| 11 | 2 MB dan katta yoki noto'g'ri format | Server `400`, panelda tushunarli xabar, oyna yopilmaydi |
| 12 | Rasm 2:1 emas | Panel ogohlantiradi va qirqilishini ko'rsatadi; saqlash mumkin |
| 13 | Rasm 1000 × 500 dan kichik | Panel va server rad etadi |
| 14 | 11-bannerni yoqish | `400`, "avval boshqasini o'chiring" |
| 15 | Ikki oynada tartib o'zgartirildi | `409 BANNERS_CHANGED`, panel qayta yuklaydi |
| 16 | Saqlash ikki marta bosildi | Tugma bloklangan, bitta banner yaratiladi |
| 17 | Rasm almashtirildi | Eski fayl o'chadi; ilova yangi URL ni oladi (eski kesh muammo emas) |
| 18 | Banner o'chirildi, ilovada ochiq | ≤ 60 s kesh + keyingi yangilanishgacha ko'rinishi mumkin; rasm fayli o'chgan bo'lsa karta naqsh bilan almashadi (yiqilmaydi) |
| 19 | Validatsiya yiqildi, fayl allaqachon yuklangan | Server faylni o'chiradi, yetim fayl qolmaydi |
| 20 | Internet yo'q | Oxirgi ro'yxat yoki bo'lim yashirin; xato ko'rsatilmaydi |
| 21 | Bitta rasm 404 / yuklanmadi | Faqat o'sha karta naqsh bilan |
| 22 | "Harakatni kamaytirish" yoki ekran o'qish dasturi yoqilgan | Avto-aylanish yo'q, qo'lda suriladi |
| 23 | Ilova fonda | Avto-aylanish to'xtaydi (batareya) |
| 24 | Owner sessiyasi tugagan | Panel boshqa so'rovlar kabi login sahifasiga qaytaradi |
| 25 | Xodim (staff cookie) `/api/owner/banners` ga murojaat | `401`, owner router allaqachon himoyalangan |
| 26 | Server soati va Toshkent vaqti | Sanalar UTC da saqlanadi, panel UTC+5 da ko'rsatadi; serverning joylashuvi ta'sir qilmaydi |

## 7. Bosqichlar

| Bosqich | Nima | Taxminiy hajm |
| --- | --- | --- |
| **1. Server** | `Banner` modeli, owner CRUD + tartib, `GET /app/banners`, `image-size` tekshiruvi, fayl tozalash | 1 kun |
| **2. Owner paneli** | "Bannerlar" bo'limi, oyna, tartiblash, oldindan ko'rish, i18n (uz/ru/en) | 1–1.5 kun |
| **3. Mijoz ilovasi** | Model, repo, provider, `BannerCarousel`, bosh sahifaga joylash, i18n | 1 kun |
| **4. Testlar** | Pastdagi ro'yxat | 0.5 kun |

Server birinchi chiqadi: eski ilova versiyalari `/app/banners` ni so'ramaydi, shuning uchun hech narsa buzilmaydi.

## 8. Testlar

**Server:**

- Faol / o'chirilgan / rejalashtirilgan / muddati o'tgan bannerlar: `GET /app/banners` faqat faollarni qaytaradi.
- Filial filtri: barcha filiallar, bitta filial, filialsiz so'rov, arxivlangan filial id si.
- Til: tilga xos rasm bor / yo'q → to'g'ri `image`.
- Javobda ichki maydonlar (`active`, `branchIds`, `createdBy`) yo'q.
- Validatsiya: `endsAt <= startsAt`, mavjud bo'lmagan filial, 11-faol banner, kichik rasm.
- `PUT /order`: to'liq ro'yxat → saqlanadi; to'liq emas yoki ortiqcha id → `409`.
- O'chirish va rasm almashtirishda fayllar diskdan o'chadi; validatsiya xatosida yuklangan fayl o'chadi.
- Staff cookie bilan owner yo'llariga `401`.

**Ilova (`robusta-mobile/test`, `fake_api.dart` bilan):**

- Bo'sh ro'yxat → bo'lim yo'q. 1 ta → nuqtalar yo'q. 3 ta → nuqtalar, surish ishlaydi.
- So'rov yiqilsa xato vidjeti chiqmaydi.
- Filial va til almashtirilganda qayta so'raladi.
- `disableAnimations` da avto-aylanish yo'q.
- Qidiruv yozilganda bo'lim yashiriladi.

## Keyingi bosqichlar (hozir emas)

- **Bosish amali:** ichimlikka, do'kon mahsulotiga, filialga yoki tashqi havolaga o'tish (`action: { type, target }`).
  Shunda bosilish effekti ham qo'shiladi.
- **Statistika:** ko'rishlar va bosishlar soni har banner uchun.
- **Rasmni serverda tayyorlash:** `sharp` bilan WebP ga o'tkazish va bir nechta o'lcham (telefon zichligiga qarab).
- **Auditoriya:** faqat yangi mijozlar, faqat ma'lum daraja (loyalty tier) uchun.

## Ochiq savollar

1. **Nisbat 2:1 mi?** Dizayner boshqa nisbat (masalan 16:9 yoki 3:1) xohlasa, shu hujjatda va ilovada bitta sonni o'zgartirish kifoya.
2. **10 ta limit** yetadimi?
3. **Tilga xos rasmlar** 1-bosqichda kerakmi, yoki hozircha bitta rasm yetarlimi? Kerak bo'lmasa, 1- va 2-bosqich ~0.5 kunga qisqaradi.
4. **Xodimlar ilovasi** (`robusta-mobile-admin`) da bannerlarni faqat ko'rish kerakmi?
