# Do'kon: qadoqlangan mahsulotlar sotuvi

**Sana:** 2026-11-17 · **Holat:** 1–3-bosqichlar qilindi (katalog, qoldiq, sotuv). 4–5-bosqichlar qisman, pastda.
**Qamrov:** server, owner paneli, branch paneli, xodimlar ilovasi (`robusta-mobile-admin`), mijoz ilovasi
(`robusta-mobile`)
**Davomi:** [`shop-cost-and-reports.md`](shop-cost-and-reports.md) (tannarx, aylanma, statistika)
**Bog'liq:** [`branch-menu.md`](branch-menu.md), [`pickup-time.md`](pickup-time.md),
[`RISKS.md` 6.1, 7.1](../../RISKS.md)

## Maqsad

Ichimliklar menyusidan tashqari, platformada **yarim tayyor mahsulot** sotiladi: kofe donachalari,
maydalangan kofe, drip-paketlar, kapsulalar va shunga o'xshash qadoqlangan tovarlar. Mijoz ularni
ilovada ko'radi, savatga qo'shadi va filialdan olib ketadi. Kassada ham sotiladi.

## Menyu mahsulotidan farqi

Mahsulotni `MenuItem`ga yangi kategoriya qilib qo'shish mumkin edi, lekin u boshqacha ishlaydi:

| | Menyu (ichimlik) | Do'kon mahsuloti |
| --- | --- | --- |
| Tayyorlanadi | Barista har buyurtmada tayyorlaydi | Tayyor qadoq, javondan olinadi |
| Variant | O'lcham S / M / L | Og'irlik (250 g, 500 g, 1 kg), maydalash turi |
| Qoldiq (zaxira) | Yo'q, faqat "tugagan" kaliti | **Bor:** har filialda nechta dona borligi |
| Tayyorlash vaqti | `prepMinutes` | Yo'q (maydalash bo'lsa 2-3 daqiqa) |
| Qo'shimcha ma'lumot | Kaloriya, kofein | Qovurilgan sana, kelib chiqishi, ishlov usuli, ta'm notalari, SCA ball |
| Hisobot | Ichimlik savdosi | Alohida: tovar aylanmasi, qoldiq |

Shuning uchun **alohida `Product` modeli** qilinadi, lekin savat va buyurtma **umumiy** bo'ladi: mijoz
bitta buyurtmada latte va 250 g donacha olishi mumkin.

## Mahsulot turlari

`PRODUCT_CATEGORIES`:

- `beans`: kofe donachalari
- `ground`: maydalangan kofe
- `drip`: drip-paketlar
- `capsules`: kapsulalar
- `instant`: eruvchan kofe
- `accessories`: aksessuarlar (filtr, turka, krujka). Ixtiyoriy, keyinroq.

## Server

### Ma'lumot

**`Product`** (`models/Product.ts`)

```ts
{
  id: string,                 // nanoid, MenuItem kabi
  name: string,
  category: ProductCategory,
  description: string,
  imageUrls: string[],        // bir nechta rasm, birinchisi asosiy
  // Kofe tafsilotlari (hammasi ixtiyoriy)
  origin: string,             // "Efiopiya, Yirgacheffe"
  process: '' | 'washed' | 'natural' | 'honey' | 'anaerobic',
  roast: '' | 'Light' | 'Medium' | 'Dark',   // MenuItem.ROAST_LEVELS
  arabicaPercent: number,     // 100 = sof arabika, 70 = blend
  tasteNotes: string[],       // ["shokolad", "yong'oq"]
  scaScore: number,
  grindOptions: GrindId[],    // faqat 'beans' uchun: mijoz tanlay oladigan maydalash turlari
  variants: Variant[],        // kamida bitta
  // Fiskal (RISKS 7.1), faqat owner tahrirlaydi
  ikpuCode: string,
  packageCode: string,
  active: boolean,
  archived: boolean,
  createdAt: Date,
}
```

**`Variant`** (mahsulot ichida, `_id: false`)

```ts
{
  id: string,                 // "250g", "500g", "1kg" yoki nanoid
  label: string,              // "250 g"
  weightG: number,            // dona uchun gramm, aksessuarda bo'lmasligi mumkin
  price: number,              // to'liq narx, so'mda
  sku: string,                // ombor kodi, ixtiyoriy
  barcode: string,            // kassada skaner uchun, ixtiyoriy
  enabled: boolean,
}
```

**Maydalash turlari** (`lib/grind.ts`): `whole` (donacha), `espresso`, `moka`, `filter`, `french_press`,
`turka`. Matnlari uz/ru/en `lib/i18n.ts` orqali.

**`BranchStock`** (`models/BranchStock.ts`): filialdagi qoldiq.

```ts
{
  branchId: string,
  productId: string,
  variantId: string,
  qty: number,               // javonda bor dona
  reserved: number,          // qabul qilingan, lekin hali berilmagan buyurtmalardagi dona
  price: number | null,      // filial narxi; null = tarmoq narxi
  listed: boolean,           // owner: bu filialda sotiladimi
  updatedAt: Date,
}
// index: { branchId, productId, variantId } unique
```

Sotuvga mavjud: `qty - reserved`. Hujjat yo'q bo'lsa, filialda bu variant **yo'q** (0 dona). Bu
`BranchMenuItem`dan farq qiladi: u yerda hujjat yo'qligi "tarmoqdagidek" degani edi.

**`StockMove`** (`models/StockMove.ts`): har bir qoldiq o'zgarishi yoziladi, kim va nima uchun.

```ts
{
  id, branchId, productId, variantId,
  delta: number,             // +20 kirim, -1 sotuv
  reason: 'receive' | 'sale' | 'return' | 'writeoff' | 'adjust' | 'transfer',
  orderId?: string,
  workerId?: string,         // yoki 'owner'
  note: string,
  at: Date,
}
```

Bu RISKS 4.3 dagi "audit yo'q" muammosini mahsulotlarda boshidan oldini oladi.

### Savat va buyurtma

`Cart.lines` va `Order.lines`ga `kind` maydoni qo'shiladi:

```ts
// Cart line
{ kind: 'menu' | 'product', menuItemId?, productId?, variantId?, grind?, sizeId?, qty }

// Order line (snapshot)
{
  kind: 'menu' | 'product',
  menuItemId?, productId?,
  name, qty, price,
  size?,                       // menu
  variant?: { id, label, weightG },   // product
  grind?: { id, label },              // product, beans
}
```

- Eski yozuvlarda `kind` yo'q, ular `menu` hisoblanadi. Mobil ilova va xodimlar ilovasining eski
  versiyalari buzilmaydi: product qatori ham `name`, `qty`, `price`ga ega.
- Savat filialga bog'liq bo'lgani uchun (`Cart.branchId`), mahsulot qoldig'i shu filialda tekshiriladi.
  Yetarli bo'lmasa savat qatori `removed: out_of_stock` yoki `qty` kamaytirilib `limited: true` bilan
  qaytadi.
- Bitta qatorda ko'pi bilan **10 dona** (spamga qarshi, RISKS 6.1).

### Qoldiq qachon o'zgaradi

| Hodisa | `reserved` | `qty` | `StockMove` |
| --- | --- | --- | --- |
| Ilova buyurtmasi joylashtirildi (`pending`) | qoldiq tekshiriladi, o'zgarmaydi | — | — |
| Xodim qabul qildi (`new`) | `+n`. Yetmasa `409 OUT_OF_STOCK`, xodim rad etadi | — | — |
| Bekor qilindi (`declined`, `timeout`, `staff`) | `-n` (agar qabul qilingan bo'lsa) | — | — |
| Berildi (`completed`) | `-n` | `-n` | `sale` |
| Kassa buyurtmasi | — | darhol `-n` | `sale` |
| Kirim, hisobdan chiqarish, inventarizatsiya | — | `±n` | `receive` / `writeoff` / `adjust` |

O'zgartirishlar `findOneAndUpdate` bilan atomik, shart bilan: `{ $expr: { $gte: [{ $subtract: ['$qty',
'$reserved'] }, n] } }`. Ikki xodim bir vaqtda oxirgi qadoqni sota olmaydi.

Qabul qilishda zaxira qilish sababi: `pending` buyurtma 2 daqiqada tugashi mumkin, uni oldindan band
qilsak, tashlab ketilgan buyurtmalar qoldiqni ushlab turadi.

### Tayyorlash vaqti

`lib/pickup.ts`: faqat product qatorlari bo'lgan buyurtma uchun tayyorlash vaqti `PICKUP.minPrepMinutes`,
maydalash bo'lsa `+3` daqiqa. Ichimlik ham bo'lsa, ichimlik vaqti hisoblanadi.

### Ballar

`pointsForTotal` butun buyurtma summasiga ishlaydi, mahsulotlar ham kiradi. Owner xohlasa keyin
`Product.earnsPoints: false` qo'shiladi (ochiq savol).

### API

**Mijoz ilovasi (`/api/app`)**, menyu kabi profilsiz ham ochiq:

| So'rov | Javob |
| --- | --- |
| `GET /shop/categories` | mavjud kategoriyalar va har birida nechta mahsulot |
| `GET /shop/products?branchId=&category=&search=&roast=` | ro'yxat. `branchId` berilsa har variantda `inStock: bool` va filial narxi. Qancha dona qolganini ko'rsatmaymiz, faqat "kam qoldi" (`lowStock: true`, 3 tadan kam) |
| `GET /shop/products/:id?branchId=` | to'liq ma'lumot, variantlar, maydalash turlari |
| `GET /shop/products/:id/branches` | qaysi filiallarda bor (xaritada ko'rsatish uchun) |
| `POST /cart/lines` | mavjud route, `{ kind: 'product', productId, variantId, grind?, qty }` qabul qiladi |

Arxivlangan, `active: false` yoki filialda `listed: false` mahsulot qaytmaydi, detail `404`.

**Owner (`/api/owner`)**

- `GET/POST /products`, `GET/PATCH/DELETE /products/:id` (o'chirish = arxivlash, buyurtma tarixi
  buzilmasligi uchun)
- `POST/DELETE /products/:id/images` (`lib/upload.ts`, ko'pi bilan 5 rasm)
- `GET /products/:id/stock`: barcha filiallardagi qoldiq
- `PATCH /branches/:branchId/stock/:productId/:variantId` `{ listed?, price? }`
- `GET /stock/moves?branchId=&productId=&from=&to=`: tarix

**Filial (`/api/admin`)**: filial mahsulot yaratmaydi va narxni o'zgartirmaydi, faqat qoldiq bilan
ishlaydi.

- `GET /products`: shu filialdagi mahsulotlar, `qty`, `reserved`, `available`
- `POST /stock/receive` `{ productId, variantId, qty, note? }`: kirim
- `POST /stock/writeoff` `{ productId, variantId, qty, reason }`: buzilgan, muddati o'tgan
- `POST /stock/adjust` `{ productId, variantId, qty }`: inventarizatsiyadan keyin aniq son
- Kassa buyurtmasi (`POST /orders`) product qatorlarini qabul qiladi, `barcode` bo'yicha qidirish:
  `GET /products/by-barcode/:code`

Xatolar: `OUT_OF_STOCK`, `VARIANT_OFF`, `GRIND_NOT_ALLOWED`, `NOT_AT_BRANCH` (mavjud), `QTY_LIMIT`.
Hammasi `lib/i18n.ts` orqali tarjima qilinadi.

## Web panel

**Owner paneli**, yangi **"Do'kon"** bo'limi:

- Mahsulotlar ro'yxati: kartochkalar, kategoriya va qovurish filtrlari, qidiruv.
- Forma: nom, kategoriya, rasmlar (drag & drop, tartib), tavsif, kofe tafsilotlari, ta'm notalari
  (teglar), maydalash turlari (checkbox'lar), variantlar jadvali (yorliq, gramm, narx, SKU, shtrix-kod,
  yoqilgan), IKPU va qadoq kodi.
- Qoldiq jadvali: qatorlar mahsulot × variant, ustunlar filiallar. Katakda son, kam qolsa sariq, 0 bo'lsa
  qizil. Katakni bosganda filial narxi va "bu yerda sotilmaydi".
- Harakatlar tarixi: filtrlar bilan `StockMove` ro'yxati, CSV eksport.
- Analitika: mahsulot savdosi alohida grafik (summa, dona, top mahsulotlar).

**Branch paneli**, **"Do'kon / Qoldiq"** sahifasi:

- Shu filialdagi mahsulotlar va qoldiq, "kam qoldi" filtri.
- "Kirim qilish", "Hisobdan chiqarish", "Inventarizatsiya" tugmalari.
- Kassa formasida ichimliklar yonida "Do'kon" tabi va shtrix-kod maydoni.

## Xodimlar ilovasi (`robusta-mobile-admin`)

- `lib/features/shop/`: qoldiq ro'yxati, kirim va hisobdan chiqarish (kamera bilan shtrix-kod skaneri
  ixtiyoriy, `mobile_scanner` paketi).
- Buyurtma kartochkasida product qatorlari alohida belgi bilan: "📦 Javondan", maydalash turi katta
  harf bilan ("ESPRESSO UCHUN MAYDALASH"), xodim e'tibordan chetda qoldirmasligi uchun.
- Qabul qilishda `OUT_OF_STOCK` kelsa: qaysi mahsulot yetmayotgani ko'rsatiladi va "Rad etish" taklif
  qilinadi.
- Kassa ekranida "Do'kon" tabi.

## Mijoz ilovasi (`robusta-mobile`)

- Bosh sahifada yangi **"Do'kon"** bo'limi (yoki pastki menyuda alohida tab): kategoriyalar,
  "Yangi qovurilgan", "Mashhur".
- Mahsulot sahifasi: rasm galereyasi, kelib chiqish, qovurish darajasi (shkala), ta'm notalari (chip),
  arabika foizi. Variant tanlash (250 g / 500 g / 1 kg), `beans` uchun maydalash turi (standart
  "Donacha"), soni.
- Tanlangan filialda yo'q bo'lsa: "Bu filialda tugagan" va "Qaysi filialda bor?" tugmasi (filiallar
  ro'yxati, `GET /shop/products/:id/branches`).
- Savatda ichimliklar va mahsulotlar bitta ro'yxatda, mahsulot qatorida variant va maydalash yoziladi.
  Filial almashtirilsa qoldiq qayta tekshiriladi.
- Buyurtmalar tarixida product qatorlari, "Yana buyurtma berish" ular uchun ham ishlaydi.
- Yangi kod `lib/features/shop/`. Tarjimalar uz/ru/en (`docs/mobile-language.md`).

## Bosqichlar

1. **Katalog**: `Product` modeli, owner CRUD va rasmlar, mijoz ilovasida faqat ko'rish ("filialda
   so'rang"). Qoldiqsiz.
2. **Qoldiq**: `BranchStock`, `StockMove`, branch paneli va xodimlar ilovasida kirim/chiqim.
3. **Sotuv**: savat va buyurtmada `kind: 'product'`, zaxira qilish, kassa, xodimlar ilovasida
   buyurtma kartochkasi.
4. **Hisobot**: analitika, CSV eksport, "kam qoldi" push xabari filialga.
5. **Keyinroq**: yetkazib berish, onlayn to'lov (RISKS 6.1), obuna ("har oy 250 g"), filiallar orasida
   ko'chirish (`transfer`).

## Nima qilindi (2026-11-17)

**Server** (`robusta-web/server/src`)

- Modellar: `models/Product.ts`, `models/BranchStock.ts`, `models/StockMove.ts`. `Order.lines` va
  `Cart.lines`ga `kind`, `productId`, `variant`, `grind` qo'shildi; `Order.stock` (`reserved` / `consumed`).
- Qoldiq mantig'i bitta joyda: `lib/stock.ts` (band qilish, bo'shatish, javondan olish, qaytarish,
  kirim/hisobdan chiqarish/inventarizatsiya). Hammasi shartli `findOneAndUpdate`, har o'zgarish `StockMove`.
- Maydalash turlari: `lib/grind.ts`.
- Controller'lar: `products.controller.ts` (owner), `stock.controller.ts` (filial),
  `appShop.controller.ts` (ilova). Savat (`appCart`), ilova buyurtmasi (`appOrders`), kassa va holat
  o'zgarishi (`orders.controller.ts`), rad etilgan buyurtmani savatga qaytarish (`lib/orderAcceptance.ts`)
  product qatorlarini biladi.
- Arxiv: `DELETE /api/owner/products/:id` faqat `archived: true` qo'yadi (`active` o'zgarmaydi, qoldiq
  saqlanadi). `POST /api/owner/products/:id/restore` arxivdan chiqaradi: mahsulot arxivlanishdan oldingi
  holatiga qaytadi (sotuvda yoki yashirin). Arxivda bo'lmasa `409 NOT_ARCHIVED`.
- `GET /api/admin/analytics/summary` endi `shop: { revenue, units, topProducts }` qaytaradi; "Top sellers"
  faqat ichimliklarni hisoblaydi.
- Xatolar uz/ru/en tarjima qilingan (`lib/i18n.ts`). Seed'ga 5 ta demo mahsulot qo'shildi (`seed/products.ts`).
- Product qatorida `menuItemId` = `productId`, shuning uchun ilovalarning eski versiyalari buyurtma va
  savatni ochganda yiqilmaydi.

**Web panel** (`robusta-web/client/src`)

- Owner → **Do'kon**: mahsulotlar (kartochkalar, forma: rasmlar, kofe tafsilotlari, maydalash turlari,
  variantlar, IKPU), **Arxiv** tabi (kartochkada "Arxivdan chiqarish" tugmasi), **Qoldiq** jadvali (mahsulot × filial, katakni bosib filial narxi va "sotilmaydi"),
  **Tarix** (filtr, CSV).
- Filial → **Qoldiq**: kirim / hisobdan chiqarish / inventarizatsiya, shtrix-kod maydoni (skaner Enter
  bosadi → kirim oynasi), tarix. Kassa formasida **Do'kon** tabi. Buyurtma kartochkasida variant va
  maydalash, "Javondan" belgisi. Analitikada do'kon savdosi.

**Mijoz ilovasi** (`robusta-mobile`)

- Bosh sahifada "Uyga kofe" qatori, `ShopScreen` (kategoriyalar), `ProductScreen` (rasmlar, qadoq, maydalash,
  soni, "Qaysi filialda bor?" oynasi). Savat va buyurtma tafsilotida qadoq va maydalash. Kod:
  `lib/features/shop/`, `lib/state/shop_state.dart`, `lib/data/models/product.dart`.

**Xodimlar ilovasi** (`robusta-mobile-admin`)

- Ko'proq → **Qoldiq** ekrani (kirim / hisobdan chiqarish / inventarizatsiya). Kassada Menyu / Do'kon.
  Buyurtmada "Javondan" va katta harfli "MAYDALASH: …" belgisi. Qabul qilishda `OUT_OF_STOCK` bo'lsa
  maslahat chiqadi.

**Hali qilinmagan**

- "Kam qoldi" push xabari filialga (4-bosqich).
- Xodimlar ilovasida kamera bilan shtrix-kod skaneri (web'da skaner klaviatura sifatida ishlaydi).
- Owner panelida filiallar bo'yicha do'kon savdosi grafigi (hozir faqat filial analitikasida).
- 5-bosqich: yetkazib berish, onlayn to'lov, obuna, filiallar orasida ko'chirish.
- Ochiq savollar (pastda) bo'yicha qarorlar. Hozirgi standartlar: narxni faqat owner qo'yadi; ballar
  butun summaga beriladi; partiya (lot) yo'q.

## Sinov natijasi

2026-11-17 kuni vaqtinchalik MongoDB'da (port 27999, seed) `curl` va Node skript bilan tekshirildi:

- Javonda 2 ta bo'lsa, savatga 3 ta qo'shilganda `qty_limited` bilan 2 ga tushadi; buyurtma `CART_CHANGED`
  bilan to'xtaydi va tasdiqdan keyin joylashadi.
- Qabul qilish band qiladi (`reserved`), berish javondan oladi va `StockMove sale` yozadi, bekor qilish
  bo'shatadi. Tugagan mahsulot boshqa mijoz savatida `out_of_stock`.
- 2 dona uchun 3 ta buyurtmani bir vaqtda qabul qilish: aniq 2 tasi o'tadi, uchinchisi `409 OUT_OF_STOCK`.
- Kassa sotuvi darhol javondan oladi, yetmasa `409`; bekor qilinsa qaytaradi (`return`).
- Hisobdan chiqarish izohsiz `400`, ortiqcha `409`; inventarizatsiya band qilingandan kam bo'lsa `409 BELOW_RESERVED`.
- Owner: shtrix-kod takrori `409`, qoldig'i bor variantni o'chirish `409`, filial narxi ilovada ko'rinadi,
  "sotilmaydi" mahsulot ilovada `404`, arxiv, rasm yuklash/o'chirish, CSV.
- `tsc` (server + client), `vite build`, `flutter analyze` (ikkala ilova) toza. Xodimlar ilovasi testlari
  o'tdi. Mijoz ilovasida 10 ta test yiqiladi, lekin sababi do'kon emas: `BranchCarousel` 16-noyabrda 2 tadan
  kam filialda yashiriladigan bo'lgan, testlar esa 1 filialda uni kutadi (do'kon qatorini olib tashlab ham
  tekshirildi).

## Sinov rejasi

- Oxirgi qadoqni ikki xodim bir vaqtda qabul qiladi: bittasi muvaffaqiyatli, ikkinchisi `409`.
- `pending` buyurtma vaqti tugadi: `reserved` o'zgarmagan.
- Qabul qilingan buyurtma bekor qilindi: `reserved` qaytdi, `qty` o'zgarmadi.
- Berildi: `qty` va `reserved` kamaydi, `StockMove` yozildi.
- Filial A dagi qoldiq filial B savatiga ta'sir qilmaydi.
- `ground` mahsulotiga `grind` yuborilsa `400 GRIND_NOT_ALLOWED`.
- Eski mobil ilova versiyasi product qatori bor buyurtmani ochadi va yiqilmaydi.
- Arxivlangan mahsulot eski buyurtmada nomi va narxi bilan ko'rinadi.

## Ochiq savollar

- **Narx:** filial o'z narxini qo'ya oladimi yoki faqat owner? (Rejada faqat owner.)
- **Ballar:** mahsulot xaridiga ham ball beriladimi? Ballar bilan mahsulot sotib olish mumkinmi?
- **Qovurilgan sana:** partiya (lot) bo'yicha saqlaymizmi (har kirimda sana), yoki mahsulotda bitta
  maydon yetarlimi? Partiya FIFO va muddat nazorati beradi, lekin murakkabroq.
- **Yetkazib berish:** birinchi versiyada faqat olib ketish. Yetkazib berish kerak bo'lsa manzil,
  narx va kuryer alohida hujjat.
- **Ulgurji:** ofis va kafelarga 5 kg dan sotuv bo'ladimi? Bo'lsa, alohida narx va so'rov formasi.
- **Fiskal chek:** mahsulot uchun IKPU kodlarini kim beradi (buxgalter)? RISKS 7.1 bilan birga hal
  qilinadi.
