# Bonus ballar: qoidalar, tarix va boshqaruv

**Sana:** 2026-11-17 · **Holat:** 1-bosqich qilindi (2026-11-17), 2–4-bosqichlar reja
**Qamrov:** server, owner paneli, branch paneli, xodimlar ilovasi (`robusta-mobile-admin`), mijoz ilovasi (`robusta-mobile`)
**Bog'liq:** [`worker-roles.md`](worker-roles.md) (kim ballarni o'zgartira oladi), `client/src/pages/legal/terms.ts` (foydalanish shartlari)

## Maqsad

Hozir ballar faqat **yig'iladi**: buyurtma berilganda (`completed`) har 1 000 so'mga 1 ball qo'shiladi.
Ularni **sarflab** bo'lmaydi, qoidani o'zgartirib bo'lmaydi (kodda qattiq yozilgan), va balans nima uchun
o'zgarganini hech kim ko'ra olmaydi. Bu hujjat to'rt narsani qo'shadi:

1. **Qoidalar sozlamasi:** ega owner panelida ball qanday yig'ilishi va sarflanishini belgilaydi.
2. **Ballar tarixi (ledger):** har bir o'zgarish yoziladi: kim, qachon, nima uchun, qaysi buyurtma.
3. **Ballarni sarflash:** kassada (va keyinroq ilovada) ballar bilan chegirma.
4. **Boshqaruv:** owner va branch panellarida, xodimlar ilovasida ko'rish, qo'lda o'zgartirish, hisobot.

## Hozirgi holat (kodda)

| Nima | Qayerda | Qanday ishlaydi |
| --- | --- | --- |
| Yig'ish | `orders.controller.ts`, `updateOrderStatus` | `completed` bo'lganda `pointsForTotal(total)` = `floor(total / 1000)` qo'shiladi |
| Qoida | `config/orders.ts`, `pointsForTotal` | Qattiq yozilgan, sozlab bo'lmaydi |
| Balans | `Customer.loyaltyPoints` | Har **filial** uchun alohida (bir telefon = har filialda alohida mijoz) |
| Qo'lda o'zgartirish | `POST /admin/customers/:id/points { delta }` | Har qanday xodim, sababsiz, tarixsiz. Balans 0 dan pastga tushmaydi |
| Darajalar | Faqat UI: Regular 0, Silver 100, Gold 300 | Hech narsa bermaydi, faqat ko'rsatiladi |
| Mijoz ilovasi | `profile_screen.dart` | "Ball yig'ing" degan taklif bor, lekin balans ko'rsatilmaydi |
| Ilova buyurtmasi | `appOrders.controller.ts` | Telefon bo'yicha filialdagi `Customer`ga bog'lanadi, shuning uchun ball yig'iladi |

Kamchiliklar: sarflash yo'q, tarix yo'q (xato yoki suiiste'molni topib bo'lmaydi), qoida o'zgarmaydi,
darajalar hech narsa bermaydi, mijoz balansini ko'rmaydi.

## 1. Qoidalar (sozlama)

Butun tarmoq uchun bitta sozlama: `LoyaltySettings` kolleksiyasida bitta hujjat (`_id: 'chain'`). Owner
panelida tahrirlanadi. Hujjat bo'lmasa, quyidagi standart qiymatlar ishlaydi, shuning uchun hozirgi
xatti-harakat o'zgarmaydi.

| Maydon | Standart | Ma'nosi |
| --- | --- | --- |
| `enabled` | `true` | O'chirilsa: ball yig'ilmaydi va sarflanmaydi, balanslar saqlanadi |
| `earnPer` | `1000` | Necha so'mga 1 ball (hozirgi qoida) |
| `earnOn` | `"paid"` | Qaysi summadan: `paid` = ballar bilan to'langan qismsiz, `total` = to'liq summa |
| `pointValue` | `100` | 1 ball sarflanganda necha so'm chegirma |
| `minRedeem` | `50` | Bir martada kamida necha ball sarflash mumkin |
| `maxRedeemPct` | `50` | Chekning ko'pi bilan necha foizi ballar bilan to'lanadi |
| `expiryMonths` | `0` | Necha oyda yonadi (`0` = yonmaydi) |
| `signupBonus` | `0` | Ilovada profil to'ldirilganda beriladigan ball |
| `birthdayBonus` | `0` | Tug'ilgan kunda beriladigan ball (`AppCustomer.birthDate` bo'yicha) |
| `tiers` | Regular 0 / Silver 100 / Gold 300 | Har biri: `{ id, name, from, multiplier }` |

**Darajalar** endi foyda beradi: `multiplier` yig'ilgan ballni ko'paytiradi (masalan Silver 1.25,
Gold 1.5). Daraja **oxirgi 12 oyda yig'ilgan** ballar bo'yicha hisoblanadi, joriy balans bo'yicha emas:
aks holda mijoz ball sarflasa darajasi tushib ketadi.

**Misol:** `earnPer 1000`, `pointValue 100`, Gold `×1.5`. Gold mijoz 60 000 so'mlik chek, 100 ball
sarflaydi: chegirma 100 × 100 = 10 000, to'laydi 50 000, yig'adi `floor(50 000 / 1000 × 1.5)` = 75 ball.

Sozlama o'zgarishi **oldingi** buyurtmalarga ta'sir qilmaydi: har buyurtmaga qaysi qoida bilan ball
yozilgani tarixda saqlanadi (`rule` maydoni, pastda).

## 2. Ballar tarixi (ledger)

Yangi kolleksiya: `PointsMove`. Balans o'zgaradigan **har bir** joy shu yerga yozadi; `Customer.loyaltyPoints`
esa tez o'qish uchun yig'indi (cache) bo'lib qoladi.

```ts
{
  id: string,
  branchId: string,
  customerId: string,          // filialdagi Customer
  delta: number,               // +75, −100
  balanceAfter: number,
  reason: 'earn' | 'redeem' | 'refund' | 'manual' | 'signup' | 'birthday' | 'expire' | 'opening',
  orderId?: string,
  note: string,                // 'manual' uchun majburiy
  rule?: { earnPer, pointValue, multiplier },  // 'earn' va 'redeem' uchun
  by: string, byName: string,  // xodim, ega yoki 'system'
  at: Date,
}
```

Indekslar: `{ branchId, customerId, at: -1 }` (mijoz tarixi), `{ branchId, at: -1 }` (filial hisoboti),
`{ reason, at }` (yonish jarayoni).

**Bir vaqtda yozish:** serverdagi MongoDB `DEPLOYMENT-PM2.md` bo'yicha bitta `mongod` (replica set emas),
shuning uchun tranzaksiya yo'q. Buning o'rniga:

1. Balans bitta atomar so'rov bilan o'zgaradi. Sarflashda
   `findOneAndUpdate({ id, loyaltyPoints: { $gte: n } }, { $inc: { loyaltyPoints: -n } }, { new: true })`:
   shunda ikki kassa bir vaqtda bir xil ballni sarflay olmaydi.
2. Darhol keyin tarix yozuvi qo'shiladi; `balanceAfter` 1-qadam qaytargan hujjatdan olinadi.
3. Ikkinchi qadam yiqilsa (server o'chib qolsa), tungi tekshiruv har mijoz uchun tarix yig'indisini
   balans bilan solishtiradi va farqni owner paneliga "mos kelmaydi" deb chiqaradi.

**Mavjud balanslar:** migratsiya har mijoz uchun bitta `opening` yozuvi qo'shadi
(`delta = balanceAfter = hozirgi balans`). Shundan keyin tarix yig'indisi har doim balansga teng.

## 3. Qachon nima bo'ladi

| Hodisa | Tarix yozuvi | Izoh |
| --- | --- | --- |
| Buyurtma berildi (`completed`) | `earn +N` | Hozirgi joyda, lekin sozlama va daraja bilan. Mijoz yo'q bo'lsa hech narsa |
| Kassada ballar bilan to'lov | `redeem −N` | Buyurtma **yaratilganda** yechiladi (ikki marta sarflanmasligi uchun) |
| Ball sarflangan buyurtma bekor qilindi | `refund +N` | Sarflangan ballar qaytadi |
| Xodim qo'lda o'zgartirdi | `manual ±N` | Sabab majburiy. Ruxsat va limit [`worker-roles.md`](worker-roles.md) da |
| Ilovada profil to'ldirildi | `signup +N` | Faqat bir marta, birinchi buyurtma bergan filialda |
| Tug'ilgan kun | `birthday +N` | Kunlik jarayon, yiliga bir marta, oxirgi buyurtma bergan filialda |
| Muddati o'tdi | `expire −N` | Kunlik jarayon. FIFO: avval eng eski `earn` yonadi |

### Ballarni sarflash

Buyurtmada yangi maydonlar: `pointsUsed`, `pointsDiscount`, `subtotal` (chegirmagacha). `total` endi
chegirmadan keyingi summa. Kassa va hisobotlar `total` ni pul sifatida o'qiydi, shuning uchun tushum
to'g'ri qoladi.

- **Kassa (branch paneli va xodimlar ilovasi):** kassa buyurtmasi oynasida mijoz tanlanganda balansi
  ko'rinadi va **"Ballar bilan to'lash"** maydoni chiqadi: `minRedeem` dan ko'p va
  `maxRedeemPct` dan oshmaydigan son.
- **Mijoz ilovasi (2-bosqich):** savatda "N ball ishlatish" tugmasi. Ballar buyurtma qabul qilinganda
  yechiladi, rad etilsa yoki vaqti o'tsa qaytadi.

Berilgan (`completed`) buyurtmani bekor qilib bo'lmaydi (`orders.controller.ts`), shuning uchun yig'ilgan
ballarni qaytarib olish holati yo'q. Xato bilan berilgan ballar `manual` bilan tuzatiladi.

Server tekshiradi: `enabled`, balans yetarli, `minRedeem`, `maxRedeemPct`. Xato kodlari:
`POINTS_DISABLED`, `POINTS_NOT_ENOUGH`, `POINTS_BELOW_MIN`, `POINTS_OVER_LIMIT`.

## 4. Boshqaruv (UI)

### Owner paneli → yangi **Bonuslar** bo'limi

- **Qoidalar:** 1-bo'limdagi sozlamalar formasi, darajalar jadvali bilan. Saqlashdan oldin misol
  hisob ko'rsatiladi ("60 000 so'mlik chek → 60 ball, 100 ball = 10 000 so'm").
- **Hisobot** (sana oralig'i, filial bo'yicha): yig'ilgan, sarflangan, yonib ketgan, qo'lda
  o'zgartirilgan ballar; ballar bilan berilgan chegirma so'mda; hozir muomaladagi ballar va ularning
  so'mdagi qiymati (majburiyat).
- **Tarix:** butun tarmoq bo'yicha `PointsMove` ro'yxati: sabab, filial, xodim, sana bo'yicha filtr; CSV.
- **Shubhali o'zgarishlar:** katta qo'lda o'zgartirishlar (limitdan oshganlari) alohida ro'yxat.

### Branch paneli va xodimlar ilovasi

- **Mijoz kartasi:** balans, daraja, keyingi darajagacha qancha qolgani va shu mijozning ballar tarixi.
- **Qo'lda o'zgartirish:** son va **sabab** (majburiy). Ruxsati yo'q xodimda tugma ko'rinmaydi.
- **Kassa buyurtmasi:** "Ballar bilan to'lash" (3-bo'lim).
- **Bonuslar ekrani** (hozirgi Loyalty): daraja bo'yicha mijozlar ro'yxati, filial tarixi.

### Mijoz ilovasi (`robusta-mobile`)

- Profil: har filialdagi balans, daraja, tarix (`GET /app/me/points`).
- Buyurtma tafsiloti: "+75 ball" yoki "−100 ball ishlatildi".

## API

| Usul | Yo'l | Kim |
| --- | --- | --- |
| `GET` / `PUT` | `/api/owner/loyalty/settings` | Ega |
| `GET` | `/api/owner/loyalty/report?from=&to=&branchId=` | Ega |
| `GET` | `/api/owner/loyalty/moves?branchId=&reason=&from=&to=&format=csv` | Ega |
| `GET` | `/api/admin/loyalty/settings` | Xodim (o'qish uchun: kassa chegaralarini bilishi kerak) |
| `GET` | `/api/admin/customers/:id/points` | `loyalty.view` |
| `POST` | `/api/admin/customers/:id/points { delta, note }` | `loyalty.adjust` (`note` endi majburiy) |
| `POST` | `/api/admin/orders { …, pointsUsed }` | `loyalty.redeem` |
| `GET` | `/api/app/me/points` | Mijoz |

## Bosqichlar

1. **Tarix va sozlama** ✅ **qilindi:** `PointsMove`, `LoyaltySettings`, migratsiya (`opening`), mavjud yig'ish va qo'lda
   o'zgartirish tarixga yozadi, sabab majburiy. Owner panelida qoidalar va tarix. Xatti-harakat
   o'zgarmaydi (standart qiymatlar = hozirgi qoida).
   - Sozlamada hozircha faqat `enabled` va `earnPer`; qolgan maydonlar o'z bosqichida qo'shiladi.
   - Kod: `server/src/lib/points.ts` (`movePoints`, `earnForOrder`, `openExistingBalances`, `pointsMismatches`),
     `controllers/loyalty.controller.ts`. Migratsiya server ishga tushganda o'tadi va takrorlansa hech narsa qilmaydi.
   - "Mos kelmaydi" tekshiruvi tungi jarayon emas: `GET /api/owner/loyalty/mismatches`, owner panelidagi
     Bonuslar sahifasi ochilganda ogohlantirish chiqadi.
   - Qo'shimcha: `GET /api/admin/loyalty/moves?customerId=` (mijoz kartasidagi tarix, web va xodimlar ilovasi).
2. **Kassada sarflash:** buyurtma maydonlari, `redeem` / `refund`, kassa oynasi (web va ilova), hisobotlar
   `subtotal` va chegirmani ko'rsatadi.
3. **Darajalar va bonuslar:** ko'paytiruvchi, `signup`, `birthday`, `expire` uchun kunlik jarayon.
4. **Mijoz ilovasi:** balans, tarix, savatda ballar bilan to'lash.

## Sinov rejasi

- Standart sozlama bilan 25 400 so'mlik chek → 25 ball (hozirgi bilan bir xil).
- Ikki kassa bir vaqtda 100 balldan 80 tadan sarflaydi → biri o'tadi, ikkinchisi `POINTS_NOT_ENOUGH`.
- Ball sarflangan buyurtma bekor qilinadi → `refund`, balans avvalgidek.
- Har mijoz uchun tarix yig'indisi = `loyaltyPoints` (migratsiyadan keyin va har bosqichdan keyin).
- `expiryMonths 12`: 13 oy oldingi `earn` yonadi, yangisi qoladi.
- Sabab yozilmagan qo'lda o'zgartirish → `400 NOTE_REQUIRED`.
- Sozlama o'zgaradi → eski buyurtmalarning `rule` maydoni o'zgarmaydi.

## Ochiq savollar

1. **Balans filialga bog'liqmi yoki butun tarmoqqa?** Hozir har filialda alohida, va foydalanish
   shartlari ham shunday deydi. Tarmoq bo'yicha bitta balans mijoz uchun qulayroq (ilova akkaunti allaqachon
   bitta), lekin filiallar orasida hisob-kitob kerak bo'ladi. Tanlov o'zgarsa, `terms.ts` ham o'zgaradi.
2. **`pointValue` qancha?** 1 ball = 100 so'm va 1 000 so'mga 1 ball bo'lsa, qaytim 10%. Bu biznes qarori.
3. **Sarflangan ballar bilan to'langan qismga ball yig'iladimi?** Taklif: yo'q (`earnOn: "paid"`).
4. **Ilova buyurtmasida ballar qachon yechiladi:** joylashtirilganda yoki qabul qilinganda? Taklif: qabul
   qilinganda.
5. **Kundalik jarayonlar** (`birthday`, `expire`) server ichida taymer bilanmi yoki alohida cron
   bilanmi? Server bitta nusxada (`pm2`) ishlaydi, shuning uchun taymer yetarli.
