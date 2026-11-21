# Web: one menu page for owner and branch, active/inactive branches and products

**Sana:** 2026-11-16 · **Qamrov:** owner paneli, branch (admin) paneli, server
**Mobil uchun:** [`robusta-mobile/docs/mobile-branch-and-menu-active.md`](../../robusta-mobile/docs/mobile-branch-and-menu-active.md)

## Qisqacha

| Nima | Oldin | Endi |
| --- | --- | --- |
| Branch panelida menyu sahifasi | Oddiy jadval va qisqa forma (nom, narx, tavsif) | **Owner'niki bilan bir xil sahifa**: kartochkalar, detail panel, to'liq forma (rasm, o'lchamlar, ingredientlar, qovurish, kelib chiqishi, kofein, kaloriya, tayyorlash vaqti) |
| Mahsulotni o'chirib qo'yish | "Mavjud / Mavjud emas" belgisi | Aniq **Faol / Nofaol** holati. Ro'yxatda **Hammasi / Faol / Nofaol** filtri, detail panelida bitta checkbox |
| Branch'ni vaqtincha yashirish | Yo'q edi (faqat arxivlash) | Yangi **`active`** maydoni. Nofaol branch mijoz ilovasida ko'rinmaydi, xodimlar esa ishlashda davom etadi |

## 1. Bitta menyu sahifasi (owner = branch)

Owner panelidagi va branch panelidagi menyu sahifasi endi **bitta komponent**. Har bir panel o'z API
chaqiruvlarini `MenuOpsProvider` orqali beradi:

```
components/menu/
  MenuOps.tsx              ← kontekst: menu, loading, create/update/delete, rasm, o'lchamlar
  MenuCatalog.tsx          ← sahifa: qidiruv, kategoriya, Faol/Nofaol filtri, kartochkalar
  MenuItemDetail.tsx       ← o'ng panel: rasm, narx, faollik, o'lchamlar, tafsilotlar, ingredientlar
  MenuItemEditorDialog.tsx ← to'liq forma (yaratish va tahrirlash)

pages/owner/OwnerMenu.tsx  → <MenuOpsProvider value={owner API, scope:'owner'}><MenuCatalog/></…>
pages/admin/AdminMenu.tsx  → <MenuOpsProvider value={branch API, scope:'branch'}><MenuCatalog/></…>
```

O'chirilgan fayllar: `pages/owner/OwnerMenuDialog.tsx`, `pages/owner/OwnerMenuDetail.tsx`,
`pages/admin/MenuItemFormDialog.tsx`. Ularning hammasi yuqoridagi umumiy komponentlarga ko'chdi.

Faqat `scope` ga qarab farq qiladigan joylar:

| | Owner (`scope: 'owner'`) | Branch (`scope: 'branch'`) |
| --- | --- | --- |
| Yuqoridagi banner | "Bu menyu N ta filialda…" | "Bu tarmoqning umumiy menyusi. Narxlar shu filialniki…" |
| Kartochkadagi narx | Tarmoq narxi | **Shu filial narxi** (`atBranch`), yoki "Bu yerda sotilmaydi" |
| Detail'dagi "Filiallar" bo'limi (har filial narxi) | Bor | Yo'q (faqat owner ko'radi) |
| Header'dagi umumiy qidiruv | — | Menyu sahifasida yashirilgan, chunki sahifaning o'z qidiruvi bor |

**Yangilandi (2026-11-17):** menyu endi filialga xos: filial qo'shgan mahsulot faqat o'sha
filialda sotiladi, tarmoq mahsulotlarini esa filial faqat o'zi uchun yoqib/o'chira oladi. Batafsil:
[`branch-menu.md`](branch-menu.md).

### Server

Yangi narsa yo'q. Branch paneli avvaldan `POST/PATCH/DELETE /api/admin/menu` ni ishlatadi, ular owner
bilan **bir xil handler'lar** (`menu.controller.ts`). Ingredientlar va tafsilotlar ikkalasida ham
qabul qilinadi. Rasm uchun branch route'lari oldingi o'zgarishda qo'shilgan:

```
POST   /api/admin/menu/:id/image   (multipart, maydon: image, JPG/PNG/WebP ≤ 2 MB)
DELETE /api/admin/menu/:id/image
```

## 2. Mahsulot: Faol / Nofaol

Yangi maydon yo'q, mavjud **`available`** ishlatiladi:

| `available` | Panelda | Mijoz ilovasida | Kassa (counter order) |
| --- | --- | --- | --- |
| `true` | **Faol** (yashil) | Ko'rinadi, buyurtma qilinadi | Tanlanadi |
| `false` | **Nofaol** (qizil, kartochka xira) | **Ko'rinmaydi** (`GET /api/app/menu` uni qaytarmaydi). Savatda bo'lsa, savatdan olib tashlanadi (`removed: unavailable`) | Ro'yxatda yo'q |

Arxivlash (`archived`, "O'chirish" tugmasi) boshqa narsa: mahsulot ro'yxatdan butunlay chiqadi.
Nofaol mahsulot esa panelda qoladi, rasmi, tarkibi va narxlari saqlanadi, bitta bosish bilan qayta
yoqiladi.

Panelda:
- **Ro'yxat:** `Hammasi · N`, `Faol · N`, `Nofaol · N` filtri (kategoriya va qidiruv bilan birga
  ishlaydi).
- **Detail panel:** "Faol — ilovada ko'rinadi" checkbox'i va holatni tushuntiruvchi qisqa matn. Holat
  o'zgarganda xabar chiqadi.
- **Forma:** "Faol — ilovada va kassada ko'rinadi" checkbox'i.

API: `PATCH /api/owner/menu/:id` yoki `PATCH /api/admin/menu/:id` → `{ "available": false }`.

## 3. Branch: Faol / Nofaol

Yangi maydon **`Branch.active`** (`boolean`, standart `true`). Eski yozuvlarda bu maydon yo'q, ular faol
hisoblanadi.

| | Faol | Nofaol | Arxivlangan |
| --- | --- | --- | --- |
| Mijoz ilovasida ro'yxat, xarita, branch sahifasi | Ko'rinadi | **Ko'rinmaydi** | Ko'rinmaydi |
| Savatga filial sifatida tanlash | Mumkin | `400 BRANCH_NOT_FOUND` | `400 BRANCH_NOT_FOUND` |
| Yangi buyurtma (`POST /api/app/orders`) | Mumkin | `409 BRANCH_UNAVAILABLE` | `409 BRANCH_UNAVAILABLE` |
| Xodimlar kirishi | Mumkin | **Mumkin** | Mumkin emas |
| Ochiq buyurtmalar, tarix, mijozlar | Saqlanadi | Saqlanadi | Saqlanadi |

Qachon ishlatiladi: ta'mirlash, hali ochilmagan yangi filial (xodimlar menyu va narxlarni tayyorlab
turadi), vaqtincha yopilish. `isOpen` ("hozir savdo qilyapti") boshqa narsa: yopiq filial ilovada
**ko'rinadi**, faqat buyurtma qabul qilmaydi.

### Server

- `server/src/models/Branch.ts`: `active: { type: Boolean, default: true }`.
- `server/src/lib/branchVisibility.ts`:
  `APP_VISIBLE_BRANCH = { archived: { $ne: true }, active: { $ne: false } }`.
- Ilova uchun barcha so'rovlar shu filtrni ishlatadi:
  - `appCatalog.controller.ts`: `GET /branches`, `GET /branches/:id`, `?branchId=` (menyu, top sellers)
  - `appCart.controller.ts`: savat filiali (`PUT /cart`, `PUT /cart/branch`, savat ko'rinishi)
  - `appOrders.controller.ts`: `POST /orders`
- Owner: `POST /api/owner/branches` va `PATCH /api/owner/branches/:id` `{ "active": false }` ni qabul
  qiladi.

### Panelda

- **Owner → Filiallar:** har bir kartochkada **"Nofaol qilish" / "Faollashtirish"** tugmasi. Nofaol
  filialda qizil **"Nofaol"** belgisi bor va kartochka xira ko'rinadi.
- **Filial formasi:** "Faol — mijoz ilovasida ko'rinadi" checkbox'i, tushuntirish matni bilan.
- **Branch paneli:** filial nofaol bo'lsa, yuqorida ogohlantirish chiqadi: "Bu filial nofaol: mijozlar
  uni ilovada ko'rmaydi…".

## 4. Tekshiruv ro'yxati

- [ ] Owner va branch panelida "Yangi mahsulot" bir xil formani ochadi (rasm, o'lchamlar,
      ingredientlar, tafsilotlar).
- [ ] Branch panelida qo'shilgan mahsulotning rasmi va ingredientlari owner panelida ham ko'rinadi.
- [ ] Mahsulotni nofaol qilish uni ilova menyusidan va kassadan yashiradi. Qayta yoqish uni qaytaradi.
- [ ] Faol/Nofaol filtrlaridagi sonlar to'g'ri.
- [ ] Filialni nofaol qilish: `GET /api/app/branches` uni qaytarmaydi, `GET /api/app/branches/:id` 404
      beradi, uni tanlagan savat `branch: null` qaytaradi, buyurtma `BRANCH_UNAVAILABLE`.
- [ ] Nofaol filial xodimi kira oladi va ogohlantirishni ko'radi.
- [ ] `tsc --noEmit` (client + server) va `vite build` toza.

## O'zgargan fayllar

| Fayl | O'zgarish |
| --- | --- |
| `client/src/components/menu/*` | **yangi**: umumiy menyu sahifasi, detail, forma, `MenuOps` |
| `client/src/pages/owner/OwnerMenu.tsx`, `pages/admin/AdminMenu.tsx` | faqat provider + `MenuCatalog` |
| `client/src/pages/owner/OwnerBranches.tsx`, `BranchFormDialog.tsx` | Faol/Nofaol tugmasi, belgi, checkbox |
| `client/src/pages/admin/AdminLayout.tsx` | nofaol filial ogohlantirishi; menyuda header qidiruvi yashirilgan |
| `client/src/types/branch.ts` | `active`, `isActiveBranch()` |
| `client/src/i18n/{en,uz,ru}.ts` | yangi matnlar (`menu.*`, `branches.*`, `branchForm.active*`, `admin.branchInactive`) |
| `server/src/models/Branch.ts`, `lib/branchVisibility.ts` | `active` maydoni, ilova filtri |
| `server/src/controllers/{appCatalog,appCart,appOrders,owner}.controller.ts` | filtr va `active` ni saqlash |
