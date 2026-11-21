# Do'kon: tannarx, tovar aylanmasi va statistika

**Sana:** 2026-11-17 · **Holat:** 1–4-bosqichlar qilindi (pastda "Nima qilindi"). 5-bosqich keyinroq.
**Qamrov:** server, owner paneli, branch paneli, xodimlar ilovasi (`robusta-mobile-admin`)
**Asos:** [`products.md`](products.md) (mahsulotlar, `BranchStock`, `StockMove`)

## Maqsad

Hozir do'kon mahsulot qancha **sotilganini** biladi, lekin qanchaga **olinganini** bilmaydi. Shuning uchun
foyda, ustama va qoldiqning puldagi qiymatini ko'rib bo'lmaydi. Bu hujjat uchta narsani qo'shadi:

1. **Tannarx:** har kirimda bir dona qanchaga olingani yoziladi.
2. **Tovar aylanmasi:** tanlangan davr uchun mahsulot, variant va filial bo'yicha boshlang'ich qoldiq,
   kirim, sotuv, hisobdan chiqarish, inventarizatsiya farqi va oxirgi qoldiq.
3. **Statistika sana bo'yicha:** tushum, tannarx, yalpi foyda, ustama, sotilgan dona, kunlik grafik, eng
   ko'p va eng foydali mahsulotlar. Hammasi sana oralig'i bilan.

## 0. Arxiv (qilindi, 2026-11-17)

Arxivdan chiqarish bor edi, lekin topish qiyin bo'lgan: "Faol / Arxiv" filtri qidiruv qatoriga kichik
belgi qilib qo'yilgan edi. Bundan tashqari, o'zgarish hali deploy qilinmagan edi.

- Endi Owner → Do'kon ichida alohida **Arxiv** tabi bor: Mahsulotlar · Qoldiq · Tarix · **Arxiv**.
- Arxivdagi kartochkada **"Arxivdan chiqarish"** tugmasi bor. Mahsulot arxivlanishdan oldingi holatiga
  qaytadi (sotuvda yoki yashirin), qoldig'i saqlangan bo'ladi.
- Server: `POST /api/owner/products/:id/restore`. Arxivda bo'lmasa `409 NOT_ARCHIVED`.
- VPS'da ko'rinishi uchun commit qilib, `docs/redeploy.sh` bilan qayta deploy qilish kerak.

## 1. Tannarx

### Qanday hisoblanadi

**O'rtacha tortilgan tannarx** (weighted average) ishlatiladi: har filial va har variant uchun alohida.

```
yangi o'rtacha = (qoldiq × eski o'rtacha + kirim soni × kirim narxi) / (qoldiq + kirim soni)
```

Misol: javonda 10 ta, o'rtacha 80 000. 20 ta 86 000 dan keldi.
`(10 × 80 000 + 20 × 86 000) / 30 = 84 000`. Shundan keyin har sotilgan dona 84 000 tannarx bilan
yoziladi.

Nima uchun FIFO emas: FIFO har partiyani alohida kuzatishni talab qiladi (`products.md` dagi ochiq savol
"partiya / lot"). O'rtacha tannarx bitta son bilan ishlaydi, kassada ham, hisobotda ham oddiy. Keyinchalik
lot qo'shilsa, FIFO'ga o'tish mumkin; ma'lumot (har kirimning narxi) baribir saqlanadi.

### Ma'lumot

**`BranchStock`** ga:

```ts
avgCost: number | null,   // bir donaning o'rtacha tannarxi, so'mda; null = hali kirim narxi kiritilmagan
```

**`StockMove`** ga:

```ts
unitCost: number | null,  // kirimda: kiritilgan narx; sotuv/hisobdan chiqarishda: o'sha paytdagi avgCost
costTotal: number | null, // unitCost × |delta|, so'mda (kirimda +, chiqimda −)
supplier: string,         // kirimda, ixtiyoriy: "Coffee Import LLC"
invoiceNo: string,        // kirimda, ixtiyoriy: yuk xati raqami
```

**Sotuvning tannarxi `StockMove`da** (`reason: sale`):

```ts
unitPrice: number,        // mijoz to'lagan bir dona narxi
unitCost: number | null,  // sotilgan paytdagi avgCost
channel: string,          // app / counter / kiosk
```

Dastlab `Order.lines.unitCost` rejalashtirilgan edi. Lekin buyurtmalar baristaga ham real vaqtda
(SSE) boradi, tannarx esa unga ko'rinmasligi kerak. Shuning uchun narx, tannarx va kanal sotuvning
qoldiq harakati yozuviga yoziladi: hisobotlar bitta manbadan (`StockMove`) hisoblanadi, buyurtma esa
o'zgarmaydi. Narx sotilgan paytda qotiriladi: keyin kirim narxi o'zgarsa, eski sotuvlarning foydasi
o'zgarmaydi.

**`Product.variants`** ga (owner uchun yordamchi):

```ts
defaultCost: number | null, // kirim oynasida oldindan to'ldiriladigan taxminiy narx
```

### Qachon nima bo'ladi

| Hodisa | `avgCost` | `StockMove.unitCost` |
| --- | --- | --- |
| Kirim, narxi bilan | formulaga ko'ra yangilanadi | kiritilgan narx |
| Kirim, narxsiz | o'zgarmaydi (`null` bo'lsa `null` qoladi) | `null` |
| Sotuv (berildi) | o'zgarmaydi | joriy `avgCost` |
| Qaytarish (bekor qilingan kassa sotuvi) | sotilgandagi `unitCost` bilan formulaga ko'ra qaytadi | sotuvdagi `unitCost` |
| Hisobdan chiqarish | o'zgarmaydi | joriy `avgCost` (yo'qotish summasi) |
| Inventarizatsiya (+/−) | o'zgarmaydi | joriy `avgCost` (kamomad yoki ortiqcha summasi) |
| Qoldiq 0 ga tushdi | oxirgi qiymat saqlanadi | — |

Hammasi `lib/stock.ts` dagi o'sha shartli yangilashlar ichida bajariladi. `avgCost` yangilanishi bitta
pipeline update'da `qty` bilan birga yoziladi, ikki kirim bir vaqtda kelsa ham o'rtacha buzilmaydi.

### Kim ko'radi

- **Tannarxni kiritadi:** kirim qiluvchi xodim yoki owner.
- **Tannarxni ko'radi:** faqat owner va `manager` rolidagi xodim. Barista uni ko'rmaydi: API javobidan
  `avgCost`, `unitCost` olib tashlanadi.
- **Mijoz ilovasiga** hech qachon yuborilmaydi.

### API

- `POST /api/admin/stock/receive` qo'shimcha maydonlar qabul qiladi:
  `{ productId, variantId, qty, unitCost?, supplier?, invoiceNo?, note? }`.
  `unitCost`: 0 dan katta butun son. Owner sozlamasida "kirim narxi majburiy" yoqilgan bo'lsa, narxsiz
  kirim `400 COST_REQUIRED`.
- **Bir nechta qatorli kirim** (bitta yuk xati): `POST /api/admin/stock/receive-batch`
  `{ supplier, invoiceNo, note, lines: [{ productId, variantId, qty, unitCost }] }`. Hammasi yoki hech
  narsa: bitta qator xato bo'lsa, birortasi ham yozilmaydi.
- `GET /api/admin/products` javobida (manager/owner uchun) har variantda `avgCost` va `stockValue`
  (`qty × avgCost`).

### UI

- **Kirim oynasi** (web va xodimlar ilovasi): "Soni" yonida **"Bir dona narxi"** maydoni,
  `defaultCost` yoki oxirgi kirim narxi bilan oldindan to'ldiriladi. Pastda jami summa
  ("20 × 86 000 = 1 720 000 so'm") va yangi o'rtacha tannarx ko'rinadi.
- **Yuk xati bo'yicha kirim:** web'dagi Qoldiq sahifasida "Yuk xati kiritish" tugmasi: yetkazib beruvchi,
  raqam, qatorlar jadvali (mahsulot, variant, soni, narxi), jami. Shtrix-kod skaneri qator qo'shadi.
- **Mahsulot formasi** (owner): har variantda "Taxminiy tannarx" (`defaultCost`) ustuni va shu narx
  bo'yicha ustama foizi: `(narx − tannarx) / tannarx`.
- **Qoldiq jadvali** (owner): katakda soni bilan birga, ixtiyoriy ravishda qiymati (`qty × avgCost`);
  pastda filial bo'yicha "Ombordagi tovar qiymati".

## 2. Tovar aylanmasi

Tanlangan davr va filial uchun har variantga bitta qator:

| Ustun | Qayerdan |
| --- | --- |
| Boshlang'ich qoldiq | davr boshigacha bo'lgan `StockMove.delta` yig'indisi |
| Kirim | `reason: receive` |
| Sotuv | `reason: sale` (manfiy) |
| Qaytarish | `reason: return` |
| Hisobdan chiqarish | `reason: writeoff` |
| Inventarizatsiya farqi | `reason: adjust` |
| Oxirgi qoldiq | boshlang'ich + barcha harakatlar |
| Tushum | sotilgan qatorlarning `price × qty` |
| Tannarx | sotilgan qatorlarning `unitCost × qty` |
| Yalpi foyda, ustama % | tushum − tannarx; foyda / tannarx |
| Aylanish (sell-through) % | sotuv / (boshlang'ich + kirim) |
| Necha kunga yetadi | oxirgi qoldiq / (davrdagi o'rtacha kunlik sotuv) |

Har ustun ham dona, ham so'mda (tannarx bilan). `StockMove` faqat qo'shiladi, o'zgartirilmaydi, shuning
uchun istalgan sanadagi qoldiqni qayta hisoblab chiqarish mumkin.

Tekshiruv: har variant uchun hisoblangan oxirgi qoldiq `BranchStock.qty` ga teng bo'lishi kerak (davr
oxiri bugun bo'lsa). Teng bo'lmasa, hisobot ogohlantirish chiqaradi: bu `StockMove`siz o'zgargan qoldiq
bor degani (bunday bo'lmasligi kerak).

### API

`GET /api/owner/shop/turnover?from=2026-11-01&to=2026-11-30&branchId=&productId=&category=&groupBy=variant|product|category|branch&format=csv`

`GET /api/admin/shop/turnover?from=&to=&…`: o'sha hisobot, faqat shu filial uchun (manager).

Javob:

```json
{
  "from": "2026-11-01", "to": "2026-11-30", "branchId": null,
  "rows": [
    {
      "productId": "brazil-santos", "variantId": "250g", "name": "Brazil Santos", "variant": "250 g",
      "opening": 12, "received": 40, "sold": 31, "returned": 1, "writtenOff": 2, "adjusted": -1, "closing": 19,
      "revenue": 3565000, "cost": 2511000, "grossProfit": 1054000, "marginPct": 42.0,
      "sellThroughPct": 59.6, "daysOfStock": 18, "stockValue": 1539000
    }
  ],
  "totals": { "…": "xuddi shu ustunlar yig'indisi" },
  "warnings": []
}
```

Sana: `from` va `to` filial vaqti bo'yicha (UTC+5, `PICKUP.branchUtcOffsetMinutes`), `to` kunning oxirigacha.
Eng ko'pi bilan 366 kun.

### Indekslar

- `StockMove`: `{ branchId: 1, at: 1 }` (bor), `{ productId: 1, variantId: 1, at: 1 }` (yangi).
- `Order`: `{ branchId: 1, status: 1, completedAt: 1 }` (yangi), `lines.kind` bo'yicha filtrlash uchun
  aggregatsiyada `$unwind` dan keyin `$match`.

## 3. Statistika (sana bo'yicha)

### Ko'rsatkichlar

Davr uchun (va avvalgi xuddi shunday davr bilan solishtirib, ↑/↓ foiz):

- Tushum, tannarx, **yalpi foyda**, ustama %
- Sotilgan dona, buyurtmalar soni, o'rtacha chek (faqat do'kon qatorlari)
- Hisobdan chiqarilgan summa (yo'qotish), inventarizatsiya kamomadi
- Ombordagi tovar qiymati (davr oxirida)

### Grafiklar

- Kunlik (30 kundan uzun davrda haftalik) tushum va yalpi foyda.
- Kategoriya bo'yicha ulush (donacha, maydalangan, drip…).
- Kanal bo'yicha: ilova / kassa.
- Filiallar bo'yicha solishtirish (owner).

### Ro'yxatlar

- Eng ko'p sotilgan (dona) va eng foydali (so'm) 10 ta mahsulot.
- **Sekin aylanadigan:** qoldig'i bor, lekin davrda sotilmagan yoki "necha kunga yetadi" 60 dan oshgan.
- **Tez orada tugaydigan:** "necha kunga yetadi" 7 dan kam.
- Eng ko'p hisobdan chiqarilgan mahsulotlar (sabablari bilan).

### API

`GET /api/owner/shop/stats?from=&to=&branchId=&compare=previous`
`GET /api/admin/shop/stats?from=&to=` (manager, shu filial)

Javobda `kpis`, `prevKpis`, `series: [{ date, revenue, cost, profit, units }]`, `byCategory`,
`byChannel`, `byBranch`, `topSold`, `topProfit`, `slowMovers`, `runningOut`, `writeoffs`.

Mavjud `GET /api/admin/analytics/summary` dagi `shop` bloki saqlanadi (eski ilovalar uchun), unga
`cost` va `grossProfit` qo'shiladi.

## UI

### Sana tanlash (hamma hisobotlar uchun umumiy komponent)

- Tezkor tugmalar: **Bugun · Kecha · 7 kun · 30 kun · Shu oy · O'tgan oy · Shu yil**.
- "Boshqa davr": ikki sana (`from`, `to`).
- Tanlov URL'da saqlanadi (`?from=&to=`), sahifani yangilaganda yoki havolani yuborganda yo'qolmaydi.
- Komponent: `client/src/components/DateRangePicker.tsx`; tarix sahifalari (buyurtmalar, qoldiq tarixi)
  ham shundan foydalanadi.

### Owner paneli → Do'kon

Tablar: Mahsulotlar · Qoldiq · **Aylanma** · **Statistika** · Tarix · Arxiv

- **Aylanma:** sana tanlash, filial va kategoriya filtri, "guruhlash" (variant / mahsulot / kategoriya /
  filial), jadval yuqoridagi ustunlar bilan, pastida jami. CSV va Excel'ga mos CSV (UTF-8 BOM). Qatorni
  bossangiz, o'sha variantning davrdagi `StockMove` ro'yxati ochiladi.
- **Statistika:** KPI kartochkalari (avvalgi davrga nisbatan o'zgarish bilan), kunlik grafik, kategoriya
  va kanal, filiallar solishtiruvi, top ro'yxatlar, sekin aylanadigan va tez tugaydigan mahsulotlar.
- **Qoldiq tarixi:** sana oralig'i filtri qo'shiladi (hozir faqat filial va sabab), kirim qatorlarida
  narx, yetkazib beruvchi va yuk xati raqami.

### Branch paneli → Qoldiq

- Manager: **Aylanma** va **Statistika** tablari, faqat shu filial.
- Barista: tannarx va foyda ko'rinmaydi, faqat dona.

### Xodimlar ilovasi

- Kirim oynasida "Bir dona narxi" maydoni (manager uchun majburiy bo'lishi mumkin).
- Hisobotlar ilovada emas, web'da (katta jadval telefonda noqulay). Faqat "Tez orada tugaydigan"
  ro'yxati Qoldiq ekrani tepasida.

## Ruxsatlar

| | Owner | Manager | Barista |
| --- | --- | --- | --- |
| Kirimda narx kiritish | ✓ | ✓ | ✓ (ko'rinmasdan, sozlamaga ko'ra) |
| Tannarx, foyda, ombor qiymatini ko'rish | barcha filiallar | o'z filiali | ✗ |
| Aylanma va statistika | barcha filiallar | o'z filiali | ✗ |
| Kirim narxini tuzatish | ✓ (`StockMove` ga yangi "tuzatish" yozuvi bilan) | ✗ | ✗ |

Kirim narxi xato kiritilsa, eski yozuv o'zgartirilmaydi: owner `reason: cost_fix` yozuvi qo'shadi
(`delta: 0`, yangi `unitCost`) va `avgCost` qayta hisoblanadi. Tarix shunday to'liq qoladi.

## Mavjud ma'lumot

- Hozirgi qoldiqda `avgCost` yo'q. Migratsiya skripti `avgCost = variant.defaultCost` (bo'lsa) qo'yadi,
  bo'lmasa `null`. `null` tannarxli sotuvlar hisobotda "tannarx noma'lum" deb alohida ko'rsatiladi va
  foyda hisobiga kirmaydi (aks holda foyda sun'iy ravishda yuqori chiqadi).
- Owner bir martalik "Boshlang'ich tannarx" oynasida har variant uchun narx kiritishi mumkin: bu
  `cost_fix` yozuvlarini yaratadi.

## Bosqichlar

1. **Tannarx:** `avgCost`, `unitCost`, kirim oynasida narx, `Order.lines.unitCost`, ruxsatlar, migratsiya.
2. **Yuk xati bo'yicha kirim** (`receive-batch`), yetkazib beruvchi va raqam.
3. **Aylanma hisoboti:** API, jadval, CSV, sana tanlash komponenti.
4. **Statistika:** KPI, grafiklar, top va sekin aylanadigan ro'yxatlar, avvalgi davr bilan solishtirish.
5. Keyinroq: "kam qoldi" push xabari (`products.md` 4-bosqich), avtomatik buyurtma tavsiyasi ("necha
   kunga yetadi" asosida), lot/FIFO.

## Sinov rejasi

- Ikki kirim (10 × 80 000, 20 × 86 000) → `avgCost` 84 000; keyingi sotuv `unitCost` 84 000.
- Ikki kirim bir vaqtda (`Promise.all`) → o'rtacha to'g'ri, `qty` to'g'ri.
- Narxsiz kirim `avgCost`ni o'zgartirmaydi; sozlama yoqilgan bo'lsa `400 COST_REQUIRED`.
- Bekor qilingan kassa sotuvi qaytganda o'rtacha sotuvdagi narx bilan qayta hisoblanadi.
- Aylanma: davr uchun boshlang'ich + harakatlar = oxirgi qoldiq; oxiri bugun bo'lsa `BranchStock.qty` bilan
  bir xil.
- Sana chegaralari: 23:59 dagi (UTC+5) sotuv o'sha kunga tushadi, keyingi kunga emas.
- Barista `GET /admin/products` javobida `avgCost` yo'q; `GET /admin/shop/stats` `403`.
- `null` tannarxli sotuv foydaga kirmaydi va "tannarx noma'lum" qatorida ko'rinadi.
- CSV Excel'da kirill va o'zbek harflari bilan to'g'ri ochiladi.

## Nima qilindi (2026-11-17)

**Server** (`robusta-web/server/src`)

- `BranchStock.avgCost`, `Product.variants.defaultCost`, `StockMove`: `unitCost`, `costTotal`,
  `unitPrice`, `channel`, `supplier`, `invoiceNo`, sabab `cost_fix`. Yangi indekslar.
- `lib/stock.ts`: o'rtacha tannarx kirim bilan bitta atomik pipeline yangilanishida hisoblanadi; sotuv,
  hisobdan chiqarish va inventarizatsiya joriy `avgCost` bilan yoziladi; bekor qilingan kassa sotuvi
  sotilgan tannarxi bilan qaytadi va o'rtachani tiklaydi; `fixCost` (owner).
- `lib/costs.ts`: kim ko'radi (owner, `manager` rolidagi xodim; rol bazadan o'qiladi), javobdan tannarxni
  olib tashlash.
- API: `POST /admin/stock/receive` (+ `unitCost`, `supplier`, `invoiceNo`), `POST /admin/stock/receive-batch`,
  `POST /admin/stock/cost` (owner), `GET /owner|admin/shop/turnover` (+ `format=csv`),
  `GET /owner|admin/shop/stats`. Baristaga `403 COSTS_FORBIDDEN`.
- `lib/shopReports.ts`: aylanma (boshlang'ich qoldiq tarixdan qayta hisoblanadi, bugungi kunda
  `BranchStock.qty` bilan solishtiriladi), statistika (KPI va avvalgi davr, kunlik/haftalik seriya,
  kategoriya, kanal, filial, top, sekin aylanadigan, tez tugaydigan, hisobdan chiqarishlar).
  Kunlar UTC+5 bo'yicha. Chek: buyurtma bo'yicha; bekor qilingani hisoblanmaydi.
- Seed: tannarxlar va 30 kunlik demo sotuvlar.

**Web panel**

- Umumiy `DateRangePicker` (Bugun · Kecha · 7 kun · 30 kun · Shu oy · O'tgan oy · Shu yil + ikki sana),
  tanlov URL'da.
- Owner → Do'kon: **Aylanma** (guruhlash, filial/kategoriya filtri, jami, CSV) va **Statistika**
  tablari; qoldiq jadvalida tannarx, filial bo'yicha ombor qiymati, katakda tannarxni tuzatish;
  mahsulot formasida "Tannarx" ustuni va ustama %.
- Filial → Qoldiq: kirim oynasida narx, jami va yangi o'rtacha; yetkazib beruvchi va yuk xati raqami;
  **Yuk xati** oynasi (qatorlar, shtrix-kod, jami); manager uchun tannarx, ombor qiymati, Aylanma va
  Statistika tablari. Tarixda sana oralig'i, narx, tannarx, yetkazib beruvchi.

**Xodimlar ilovasi:** kirimda narx, yetkazib beruvchi va raqam; manager uchun tannarx va ombor qiymati.

**Qilinmagan**

- "Kirim narxi majburiy" sozlamasi (hozir ixtiyoriy).
- Aylanma qatorini bosganda o'sha variantning harakatlari ro'yxati (hozircha Tarix tabida filtr bilan).
- Mavjud qoldiq uchun alohida migratsiya skripti: o'rniga owner qoldiq jadvalida tannarxni kiritadi
  (`cost_fix` yozuvi). Kiritilmaguncha bunday sotuvlar "tannarx noma'lum" bo'lib, foydaga kirmaydi.
- 5-bosqich: "kam qoldi" push, avtomatik buyurtma tavsiyasi, lot/FIFO.

## Sinov natijasi

Vaqtinchalik MongoDB'da (seed + Node skript), hammasi PASS:

- 10 × 80 000 + 20 × 86 000 → `avgCost` 84 000; narxsiz kirim o'rtachani o'zgartirmaydi.
- Ikki kirim bir vaqtda: soni va o'rtacha aniq (`85 556`).
- Barista: kirim qila oladi, lekin javobda, javonda va tarixda tannarx yo'q; hisobotlar `403`.
  Manager tannarxni tuzata olmaydi (`403`), owner tuzata oladi. Manfiy narx `400`.
- Kassa sotuvi narx, tannarx va kanalni yozadi; bekor qilinsa o'sha tannarx bilan qaytadi, o'rtacha va
  soni avvalgidek.
- Yuk xati: bitta xato qator bo'lsa hech narsa yozilmaydi; to'g'risi jamini to'g'ri qaytaradi.
- Aylanma: oxirgi qoldiq javondagi son bilan bir xil, ogohlantirish yo'q; jami = qatorlar yig'indisi;
  statistika tushumi va foydasi aylanma bilan bir xil; 30 kunlik seriya tushumga teng; 366 kundan uzun
  va teskari davr `400`; CSV UTF-8 BOM bilan.
- Brauzerda: owner Aylanma va Statistika (grafik tooltip'i), manager Qoldiq (kirim narxi, yangi o'rtacha,
  yuk xati shtrix-kod bilan, tarix). `tsc`, `vite build`, `flutter analyze`, xodimlar ilovasi testlari toza.

## Ochiq savollar

- **Kirim narxi majburiymi?** Majburiy bo'lsa hisobot to'liq bo'ladi, lekin xodim narxni bilmasa kirim
  qila olmaydi. Taklif: owner sozlamasi, standart "majburiy emas".
- **Narx QQS bilan yoki QQSsiz?** Buxgalter bilan kelishish kerak (RISKS 7.1). Taklif: QQS bilan, yuk
  xatidagi summa.
- **Filiallar orasida ko'chirish** (`transfer`) qo'shilganda tannarx ham birga ko'chadi: jo'natuvchi
  filialning `avgCost`i bilan.
- **Menyu ichimliklarining tannarxi** (retsept bo'yicha: sut, kofe, stakan) shu hujjatga kirmaydi. Bu
  alohida ish: ingredientlar ombori kerak bo'ladi.
