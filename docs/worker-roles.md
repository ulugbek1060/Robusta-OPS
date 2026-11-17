# Xodimlar rollari va ruxsatlar: mahsulot qo'shish va tahrirlash

**Sana:** 2026-11-17 · **Holat:** reja (hali qilinmagan)
**Qamrov:** server, owner paneli (Xodimlar), branch paneli, xodimlar ilovasi (`robusta-mobile-admin`)
**Bog'liq:** [`branch-menu.md`](branch-menu.md), [`products.md`](products.md),
[`shop-cost-and-reports.md`](shop-cost-and-reports.md), [`loyalty-points.md`](loyalty-points.md)

## Maqsad

Ega har bir xodimga nima qila olishini belgilay olishi kerak: kim menyuga mahsulot **qo'shadi**, kim
**tahrirlaydi** yoki **o'chiradi**, kim do'kon mahsulotlarini boshqaradi, kim ballarni o'zgartiradi. Hozir
filialdagi har qanday xodim deyarli hamma narsani qila oladi, rol esa faqat tannarxni ko'rsatadi.

## Hozirgi holat (kodda)

Rollar: `manager` va `barista` (`models/Worker.ts`). Ega rolni Xodimlar formasida tanlaydi.

| Amal | Kim qila oladi | Qayerda tekshiriladi |
| --- | --- | --- |
| Tannarx, aylanma, statistika | `manager` va ega | `lib/costs.ts`, `canSeeCosts` (rol ishlatiladigan **yagona** joy) |
| Filialning o'z menyu mahsulotini qo'shish, tahrirlash, o'chirish, rasm | **Har qanday xodim** | `menu.controller.ts`: faqat filial tekshiriladi |
| Tarmoq mahsulotini filialda o'chirish/yoqish, o'lcham | Har qanday xodim | `menu.controller.ts` |
| Do'kon mahsulotini (`Product`) qo'shish, tahrirlash | Faqat ega | Faqat `/api/owner/products` da bor |
| Filialdagi do'kon narxi, sotuvda/yo'q (`BranchStock`) | Faqat ega | `/api/owner/branches/:id/stock/...` |
| Kirim, hisobdan chiqarish, inventarizatsiya | Har qanday xodim | `stock.controller.ts` |
| Tannarxni to'g'rilash | Faqat ega | `setCost`, `OWNER_ONLY` |
| Mijoz ballarini o'zgartirish | Har qanday xodim | `customers.controller.ts`, `adjustPoints` |
| Filial sozlamalari (soat, ochiq/yopiq) | Har qanday xodim | `store.controller.ts` |
| Buyurtmani bekor qilish | Har qanday xodim | `orders.controller.ts` |

Muammo: yangi barista menyu mahsulotini o'chirib yuborishi, narxni o'zgartirishi yoki mijozga 10 000 ball
yozishi mumkin, va buni kim qilgani hech qayerda yozilmaydi.

## 1. Model: rollar + ruxsatlar

Ruxsatlar **kodda** ro'yxat bo'lib turadi; har rolning standart to'plami bor; ega kerak bo'lsa bitta
xodimga ruxsat **qo'shishi** yoki **olib tashlashi** mumkin. Shunda ko'p hollarda rol tanlash yetarli,
lekin "bu barista menyuni ham tahrirlay olsin" degan holat ham qamrab olinadi.

```ts
// server/src/config/permissions.ts
export const PERMISSIONS = [
  'menu.toggle',        // tarmoq mahsulotini filialda yoqish/o'chirish, o'lcham
  'menu.create',        // filialning o'z menyu mahsulotini qo'shish
  'menu.edit',          // o'z mahsulotini tahrirlash va rasm
  'menu.delete',        // o'z mahsulotini o'chirish
  'products.create',    // do'konga filialning o'z mahsulotini qo'shish (2-bo'lim)
  'products.edit',      // filialning o'z do'kon mahsulotini tahrirlash
  'products.price',     // filialdagi do'kon narxi va "sotuvda" (BranchStock)
  'stock.move',         // kirim, hisobdan chiqarish, inventarizatsiya
  'costs.view',         // tannarx, aylanma, statistika
  'loyalty.adjust',     // ballarni qo'lda o'zgartirish (limit bilan)
  'loyalty.redeem',     // kassada ballar bilan to'lov
  'orders.cancel',      // qabul qilingan buyurtmani bekor qilish
  'store.edit',         // filial soatlari, ochiq/yopiq
  'customers.edit',     // mijoz ismi, telefoni, emaili
] as const;
```

### Rollar va standart ruxsatlar

| Ruxsat | `manager` | `senior` (yangi) | `barista` |
| --- | :---: | :---: | :---: |
| `menu.toggle` | ✓ | ✓ | ✓ |
| `menu.create` | ✓ | ✓ | |
| `menu.edit` | ✓ | ✓ | |
| `menu.delete` | ✓ | | |
| `products.create` | ✓ | | |
| `products.edit` | ✓ | | |
| `products.price` | ✓ | | |
| `stock.move` | ✓ | ✓ | ✓ |
| `costs.view` | ✓ | | |
| `loyalty.adjust` | ✓ (limitsiz) | ✓ (±100 gacha) | |
| `loyalty.redeem` | ✓ | ✓ | ✓ |
| `orders.cancel` | ✓ | ✓ | ✓ |
| `store.edit` | ✓ | | |
| `customers.edit` | ✓ | ✓ | |

`senior` (katta barista): menyuni yuritadi, lekin narx, o'chirish va pulga oid narsalar yo'q. Kerak
bo'lmasa, uni qo'shmasdan ikki rol bilan qolish mumkin (ochiq savol 1).

**Ega** filial ruxsatlaridan tashqarida: hamma narsani qila oladi, tekshiruvlar unga ta'sir qilmaydi.

### Xodim modeli

```ts
// models/Worker.ts ga qo'shiladi
role: 'manager' | 'senior' | 'barista',
grant:  Permission[],   // roldan tashqari qo'shilgan
revoke: Permission[],   // roldan olib tashlangan
pointsLimit?: number,   // loyalty.adjust uchun: bitta o'zgartirishda ko'pi bilan; yo'q = rol standarti
```

Amaldagi ruxsatlar: `(ROLE_DEFAULTS[role] ∪ grant) − revoke`. Bitta funksiyada hisoblanadi
(`lib/permissions.ts`, `permissionsOf(worker)`), hamma joy shundan foydalanadi.

## 2. Do'kon mahsulotlari: filialning o'z mahsuloti

So'rov: xodimlar mahsulot **qo'shishi** va **tahrirlashi**. Menyuda bu allaqachon bor (filialning o'z
mahsuloti, [`branch-menu.md`](branch-menu.md)), do'konda (`Product`) esa yo'q: mahsulotlar faqat
tarmoqniki. Taklif menyudagi bilan bir xil:

- `Product` ga `branchId: string | null` qo'shiladi. `null` = tarmoq mahsuloti (ega boshqaradi, hamma
  filialda), qiymat = shu filialning o'z mahsuloti (faqat shu filialda sotiladi).
- `products.create` ruxsati bor xodim **o'z filiali** uchun mahsulot qo'shadi: nom, kategoriya, kelib
  chiqishi, qadoqlar (narx, SKU, shtrix-kod), rasmlar. `branchId` serverda sessiyadan olinadi.
- `products.edit` bor xodim faqat **o'z filialining** mahsulotlarini tahrirlaydi va arxivlaydi. Tarmoq
  mahsulotini tahrirlashga urinish → `403 CHAIN_PRODUCT_READONLY`.
- `products.price` bor xodim **tarmoq** mahsulotining shu filialdagi narxi va "sotuvda" belgisini
  o'zgartiradi (hozir faqat ega qiladigan `BranchStock.price` / `listed`).
- Ega filial mahsulotini **tarmoqqa ko'chirishi** mumkin (`branchId: null`): yaxshi sotilgan mahsulot
  hamma filialga chiqadi.
- Shtrix-kod butun tarmoqda noyob qoladi (skaner shu bilan topadi).

Mijoz ilovasi va kassa uchun hech narsa o'zgarmaydi: ular filialda nima sotilsa shuni ko'radi.

## 3. Serverda tekshirish

Yangi middleware: `requirePermission('menu.create')`. Ega uchun har doim o'tadi; xodim uchun
`permissionsOf(worker)` ichida bo'lmasa:

```json
403 { "error": "You don't have permission to add menu items.", "code": "PERMISSION_DENIED", "permission": "menu.create" }
```

Xabar `lib/i18n.ts` orqali uch tilda. Rol sessiyada **saqlanmaydi**: har so'rovda xodim bazadan o'qiladi
(`canSeeCosts` hozir shunday qiladi), shunda ega ruxsatni olib tashlasa darhol ishlaydi, qayta kirish
shart emas. Bitta so'rovda bir marta o'qiladi va `req.permissions` ga qo'yiladi.

| Yo'l | Ruxsat |
| --- | --- |
| `PATCH /admin/menu/:id` (tarmoq mahsuloti, faqat `available`) | `menu.toggle` |
| `PATCH /admin/menu/:id/sizes/:sizeId` | `menu.toggle` |
| `POST /admin/menu` | `menu.create` |
| `PATCH /admin/menu/:id` (o'z mahsuloti), `POST`/`DELETE /admin/menu/:id/image` | `menu.edit` |
| `DELETE /admin/menu/:id` | `menu.delete` |
| `POST /admin/products`, `POST /admin/products/:id/images` | `products.create` |
| `PATCH /admin/products/:id`, arxivlash | `products.edit` |
| `PATCH /admin/stock/:productId/:variantId { price, listed }` | `products.price` |
| `POST /admin/stock/receive\|writeoff\|adjust\|receive-batch` | `stock.move` |
| `GET /admin/shop/turnover\|stats`, tannarx maydonlari | `costs.view` (`canSeeCosts` o'rniga) |
| `POST /admin/customers/:id/points` | `loyalty.adjust` + `pointsLimit` |
| `PATCH /admin/orders/:id/status { cancelled }` (qabul qilingandan keyin) | `orders.cancel` |
| `PUT /admin/store` | `store.edit` |
| `PATCH /admin/customers/:id` | `customers.edit` |

Kutilayotgan ilova buyurtmasini **rad etish** ruxsatsiz qoladi: aks holda buyurtma 2 daqiqada o'zi
bekor bo'ladi.

## 4. Kim nima qilgani (audit)

- `MenuItem` va `Product` ga `createdBy`, `updatedBy`, `updatedAt` (`{ id, name }`) qo'shiladi.
- Yangi `AuditLog` kolleksiyasi: `{ at, branchId, actor, action, target, before, after }`. Mahsulot
  qo'shish/tahrirlash/o'chirish, narx, ruxsat o'zgarishi va katta ball o'zgarishlari yoziladi.
- Owner panelida **Faoliyat** ro'yxati: filial, xodim va amal bo'yicha filtr.

## 5. UI

### Owner paneli → Xodimlar

- Formada **Rol** (Menejer / Katta barista / Barista) va **Ruxsatlar** ro'yxati: har biri belgilangan
  yoki belgilanmagan katakcha; roldan kelganlari "rol bo'yicha" deb ko'rsatiladi, qo'lda
  o'zgartirilganlari ajralib turadi, "Rol standartiga qaytarish" tugmasi bilan.
- `loyalty.adjust` yonida limit maydoni.
- Xodimlar jadvalida rol va "+2 / −1" kabi qisqa belgi.

### Branch paneli va xodimlar ilovasi

- `/staff-auth/me` javobiga `role` va `permissions` qo'shiladi. Ikkala ilova tugmalarni shunga qarab
  ko'rsatadi yoki yashiradi: "Yangi menyu mahsuloti", "Tahrirlash", "O'chirish", "Narx", Do'kon tablari,
  ballar, filial sozlamalari.
- Ruxsat yashirincha olib tashlansa va tugma hali ekranda bo'lsa, server `PERMISSION_DENIED` qaytaradi va
  ilova tushunarli xabar ko'rsatib, ruxsatlarni qayta yuklaydi.
- Xodimlar ilovasida **Do'kon → Mahsulotlar**: o'z mahsulotlari ro'yxati va muharrir (nom, kategoriya,
  qadoqlar, shtrix-kod skaner bilan, rasm), tarmoq mahsulotlari faqat ko'rish uchun.

## Mavjud ma'lumot va o'tish

- Hozirgi `manager` → `manager`, `barista` → `barista`; `grant` va `revoke` bo'sh.
- **Xatti-harakat o'zgaradi:** hozir barista menyu mahsulotini qo'shadi, tahrirlaydi va o'chiradi, ballarni
  o'zgartiradi va filial sozlamalarini tahrirlaydi. Yangi standartlarda bular yo'q. Kim buni davom
  ettirishi kerak bo'lsa, ega o'tishdan oldin unga ruxsat qo'shadi (yoki `senior` qiladi).
- Ega buni tekshirishi uchun o'tishdan oldin owner panelida "kim nimani yo'qotadi" ro'yxati ko'rsatiladi.

## Bosqichlar

1. **Ruxsatlar asosi:** `config/permissions.ts`, `permissionsOf`, `requirePermission`, `/staff-auth/me`
   javobi, `canSeeCosts` → `costs.view`. Owner panelida rol va ruxsatlar formasi.
2. **Menyu, ombor, ballar, sozlamalar** yo'llariga tekshiruv; web va ilova tugmalari ruxsatga qarab.
3. **Do'kon mahsulotlari filial uchun:** `Product.branchId`, `/admin/products` yo'llari, branch paneli va
   ilovada muharrir, egada "tarmoqqa ko'chirish".
4. **Audit:** `createdBy/updatedBy`, `AuditLog`, Faoliyat ro'yxati.

## Sinov rejasi

- Barista `POST /admin/menu` → `403 PERMISSION_DENIED`; ega unga `menu.create` qo'shadi → keyingi so'rov
  qayta kirmasdan o'tadi.
- Menejer `menu.delete` olib tashlangan → o'chira olmaydi, tahrirlay oladi.
- Katta barista `+150` ball → `403` (limit 100); `+80` → o'tadi va tarixda ism bilan yoziladi.
- Filial A xodimi filial B mahsulotini tahrirlay olmaydi (`404`, mavjudligi ham bilinmaydi).
- Tarmoq mahsulotini tahrirlash → `403 CHAIN_PRODUCT_READONLY`; `products.price` bilan faqat narx o'tadi.
- Ruxsati yo'q xodimda ilova va branch panelida tegishli tugmalar ko'rinmaydi.
- Ega har doim o'tadi; `requirePermission` ega sessiyasida bazaga xodim so'ramaydi.

## Ochiq savollar

1. **Uchinchi rol (`senior`) kerakmi** yoki menejer + barista va qo'lda ruxsat yetarlimi?
2. **Baristalar hozirgidek menyu mahsuloti qo'sha olsinmi?** Taklif: yo'q, faqat `senior` va menejer.
3. **Filial do'konga o'z mahsulotini qo'sha olsinmi**, yoki xodimlar faqat tarmoq mahsulotlarini
   tahrirlasinmi (ega bergan ruxsat bilan)? Ikkinchi yo'l oddiyroq, lekin bir filialning tahriri hamma
   filialga ta'sir qiladi.
4. **Bitta xodim bir nechta filialda ishlay oladimi?** Hozir `branchId` bitta. Bu hujjat buni
   o'zgartirmaydi.
