# Filialga xos menyu

**Sana:** 2026-11-17 · **Qamrov:** server, owner paneli, branch paneli, xodimlar ilovasi
**Asos:** [`RISKS.md` 4.2](../../RISKS.md), 1-variant ("Branch products")
**Oldingi hujjat:** [`menu-active-and-branches.md`](menu-active-and-branches.md)

## Muammo

Menyu butun tarmoq uchun bitta edi. Branch paneli tarmoq mahsulotlarini yaratib, tahrirlab va o'chira
olardi: bitta filial xodimi ichimlikning nomini, narxini yoki rasmini **hamma filiallar** uchun
o'zgartirib yuborardi. Xodimlar ilovasidagi "Tugagan" kaliti ham mahsulotni butun tarmoqda o'chirardi.

## Endi: ikki xil mahsulot

| | Tarmoq mahsuloti (`branchId: null`) | Filial mahsuloti (`branchId: "<filial>"`) |
| --- | --- | --- |
| Kim yaratadi | Owner | Filial (branch paneli), yoki owner filialni tanlab |
| Qayerda sotiladi | Barcha filiallarda (owner har filial uchun narx yoki "bu yerda sotilmaydi" qo'yishi mumkin) | **Faqat o'sha filialda** |
| Owner | Hammasini tahrirlaydi | Hammasini tahrirlaydi, boshqa filialga yoki tarmoqqa o'tkazishi mumkin |
| O'sha filial | Faqat **shu filial uchun** yoqadi/o'chiradi, o'lchamni o'chiradi | To'liq tahrirlaydi: rasm, ingredientlar, narx, o'chirish |
| Boshqa filiallar | Faqat o'zi uchun yoqadi/o'chiradi | **Ko'rmaydi** |

## Server

### Ma'lumot

- `MenuItem.branchId`: `String`, standart `null`, indekslangan. Eski yozuvlarda bu maydon yo'q, ular
  tarmoq mahsuloti hisoblanadi (`{ branchId: null }` maydoni yo'q yozuvlarga ham mos keladi).
- `BranchMenuItem.available`: `Boolean`, standart `true`. Bu filial xodimlarining o'z kaliti
  ("tugagan"). Owner'ning `listed` kaliti ("bu yerda sotilmaydi") undan alohida, filial uni bekor qila
  olmaydi.

### Umumiy qoida (`lib/branchMenu.ts`)

- `menuScope(branchId)`: tarmoq mahsulotlari va shu filialniki. Filialsiz chaqirilsa, faqat tarmoq
  mahsulotlari.
- `itemsAt(branchId, items)`: boshqa filialning mahsuloti hech qachon `listed` bo'lmaydi. Shu sababli
  savat (`removed: not_at_branch`), ilova buyurtmasi va kassa buyurtmasi (`NOT_AT_BRANCH`) uni o'zi
  rad etadi.
- `resolveItem`: tarmoq mahsuloti filialda sotiladi, agar `listed && available` bo'lsa va kamida bitta
  o'lchami yoqilgan bo'lsa.

### Ruxsatlar (`controllers/menu.controller.ts`)

Qaysi route ekanligiga qarab belgilanadi. `/api/owner/menu`: owner. `/api/admin/menu`: filial, xodim
yoki filialni ko'rayotgan owner.

| So'rov (`/api/admin/menu…`) | O'z mahsuloti | Tarmoq mahsuloti | Boshqa filialniki |
| --- | --- | --- | --- |
| `GET /menu` | ko'rinadi, `editable: true` | ko'rinadi, `editable: false` | ko'rinmaydi |
| `POST /menu` | yangi mahsulot har doim `branchId = shu filial` | — | — |
| `PATCH /menu/:id` | to'liq tahrir | faqat `{ "available": bool }`, shu filial uchun. Boshqa maydon: `403 CHAIN_ITEM_READONLY`. Owner butun tarmoqda o'chirgan bo'lsa, yoqish: `409 CHAIN_ITEM_OFF` | `404` |
| `PATCH /menu/:id/sizes/:sizeId` | mahsulotning o'zida | shu filial uchun (`BranchMenuItem.sizes`). Tarmoqda o'chiq o'lchamni yoqish: `409 CHAIN_SIZE_OFF` | `404` |
| `DELETE /menu/:id`, `POST/DELETE /menu/:id/image` | mumkin | `403 CHAIN_ITEM_READONLY` | `404` |

Branch panelidagi `GET /menu` javobida tarmoq mahsuloti uchun quyidagilar keladi:

- `available`: **shu filialda** sotiladimi (tarmoq kaliti va filial kaliti ikkalasi ham yoqilgan).
- `chainAvailable`: tarmoqning o'z kaliti.
- `atBranch.available`: filialning o'z kaliti.

Shuning uchun xodimlar ilovasi va web'dagi kassa formasi o'zgarishsiz to'g'ri ishlaydi.

Owner:

- `POST /api/owner/menu` va `PATCH /api/owner/menu/:id` `{ "branchId": "<filial>" | null }` qabul
  qiladi. Noma'lum filial berilsa `400`.
- `GET /api/owner/branches/:id/menu` ("Menyu va narxlar" sahifasi) tarmoq mahsulotlari va shu filial
  mahsulotlarini ko'rsatadi. Har bir qatorda `branchAvailable` bor. `PATCH … { "available": true }`
  xodimlar o'chirgan mahsulotni qayta yoqadi.
- `GET /api/owner/menu/:id/branches`: filial mahsuloti uchun faqat o'sha filialni qaytaradi.

### Mijoz ilovasi (`/api/app`)

- `GET /menu?branchId=X`, `GET /menu/top?branchId=X`: tarmoq mahsulotlari va X ning mahsulotlari.
  X da o'chirilganlar qaytmaydi.
- `GET /menu` (filialsiz): faqat tarmoq mahsulotlari.
- `GET /menu/:id?branchId=Y`: boshqa filialning mahsuloti bo'lsa `404`.
- Javob formati o'zgarmagan (`branchId` ilovaga yuborilmaydi), mobil ilovada o'zgarish kerak emas.

## Web panel

- **Branch paneli:**
  - Yangi banner tushuntiradi: siz qo'shganlar faqat shu filialda sotiladi; tarmoq mahsulotlarini faqat
    yoqib/o'chirasiz.
  - Har bir kartochkada **"Tarmoq"** yoki **"Shu filial"** belgisi bor.
  - **"Kimning mahsuloti"** filtri: barchasi / tarmoq / shu filial.
  - Tarmoq mahsulotining detail panelida "Tahrirlash" va "O'chirish" tugmalari yo'q. Ularning o'rnida
    tushuntirish, "Shu filialda faol" checkbox'i va shu filialdagi o'lchamlar turadi.
  - Owner tarmoqda o'chirgan mahsulotni filial yoqa olmaydi: checkbox o'chiq va sababi yozilgan.
- **Owner paneli:**
  - Formada **"Qayerda sotiladi"** tanlovi bor: barcha filiallar yoki bitta filial.
  - Filial mahsuloti kartochkasida filial nomi chiqadi, detail panelda "Faqat X filialida sotiladi"
    yoziladi.
  - Filtrda filial mahsulotlari bo'yicha tanlash mumkin.
  - *Filiallar → Menyu va narxlar* sahifasida xodimlar o'chirgan mahsulot yonida "xodimlar shu yerda
    o'chirgan" yozuvi va **"Shu yerda yoqish"** tugmasi chiqadi.

## Xodimlar ilovasi (`robusta-mobile-admin`)

- "Mavjud / Tugagan" kaliti endi **faqat shu filialga** ta'sir qiladi; server buni o'zi hal qiladi.
- O'lcham tugmalari filialdagi holatni ko'rsatadi (`m.soldHere`, `lib/features/menu/menu_screen.dart`).
  Shu filialda o'chirilgan o'lcham boshqa filiallarda sotilishda davom etadi.
- Owner tarmoqda o'chirgan mahsulotni yoqishga urinish serverdan tarjima qilingan xato bilan
  qaytariladi.

## Sinov natijasi

2026-11-17 kuni vaqtinchalik MongoDB'da (port 27999, seed + ikkinchi filial) `curl` bilan
tekshirildi. Hammasi kutilgandek:

- Xodim tarmoq mahsulotini nomlay olmaydi va o'chira olmaydi (`403`). Uni shu filialda o'chira oladi,
  boshqa filialda u ko'rinishda qoladi.
- Filial mahsuloti boshqa filial ilovasida ham, filialsiz menyuda ham ko'rinmaydi, detail `404`.
- Owner tarmoqda o'chirgan mahsulotni xodim yoqa olmaydi (`409`).
- Filialda o'lcham o'chirilsa, boshqa filialda o'sha o'lcham qoladi.
- Owner filial uchun mahsulot yaratadi; noma'lum filial berilsa `400`.
- Xodim boshqa filialning mahsulotini ko'rmaydi.

`tsc` (server + client), `vite build` va `flutter analyze` (xodimlar ilovasi) toza.

## Tekshiruv ro'yxati

- [ ] Branch panelida "Yangi mahsulot": mahsulot faqat shu filial ilovasida ko'rinadi.
- [ ] Branch panelida tarmoq mahsulotida "Tahrirlash" yo'q. "Shu filialda faol" checkbox'ini olib
      tashlash uni faqat shu filial ilovasidan yashiradi.
- [ ] Xodimlar ilovasida "Tugagan": boshqa filial ilovasida mahsulot qoladi.
- [ ] Owner *Menyu va narxlar*: "xodimlar shu yerda o'chirgan" yozuvi va "Shu yerda yoqish" ishlaydi.
- [ ] Owner formasida "Qayerda sotiladi" bitta filialga o'zgartiriladi: boshqa filiallardan yo'qoladi.
- [ ] Boshqa filialda savatda turgan filial mahsuloti savatdan olib tashlanadi (`not_at_branch`).

## O'zgargan fayllar

| Fayl | O'zgarish |
| --- | --- |
| `server/src/models/MenuItem.ts` | `branchId` |
| `server/src/models/BranchMenuItem.ts` | `available` (filial kaliti) |
| `server/src/lib/branchMenu.ts` | `menuScope`, `foreignTo`, `available` override'da |
| `server/src/controllers/menu.controller.ts` | ruxsatlar, filial ko'rinishi, owner `branchId` |
| `server/src/controllers/{appCatalog,appCart,branchMenu}.controller.ts`, `lib/topSellers.ts` | `menuScope` filtri |
| `server/src/lib/i18n.ts` | yangi xato matnlari (uz/ru) |
| `client/src/types/{menuItem,branchMenu}.ts`, `lib/ownerApi.ts` | yangi maydonlar |
| `client/src/components/menu/*` | belgilar, filtr, faqat-yoqish rejimi, "Qayerda sotiladi" |
| `client/src/pages/owner/{OwnerMenu,BranchMenuPage}.tsx` | filiallar ro'yxati, "Shu yerda yoqish" |
| `client/src/i18n/{en,uz,ru}.ts` | yangi matnlar |
| `robusta-mobile-admin/lib/features/menu/menu_screen.dart` | o'lchamlar filial holatida |
