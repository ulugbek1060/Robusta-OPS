# Mobil: nofaol filiallar va nofaol mahsulotlar

**Sana:** 2026-11-16 · **API o'zgarishi:** javob formati o'zgarmagan, faqat nima qaytishi o'zgardi
**Web/server tomoni:** [`robusta-web/docs/menu-active-and-branches.md`](../../robusta-web/docs/menu-active-and-branches.md)

Owner endi **filialni** va **mahsulotni** nofaol qila oladi. Ikkalasi ham mijoz ilovasida
**ko'rinmasligi** kerak. Filtrlash serverda bajariladi, shuning uchun ilovaga faqat bitta kichik o'zgarish
kerak bo'ldi (pastda, 3-bo'lim).

## 1. Nofaol filial

Server nofaol filialni (`active: false`) arxivlangan filial kabi yashiradi:

| So'rov | Nofaol filial bo'lsa |
| --- | --- |
| `GET /api/app/branches` | Ro'yxatda **yo'q**, demak bosh sahifadagi qator va xaritada ham yo'q |
| `GET /api/app/branches/:id` | `404 BRANCH_NOT_FOUND` |
| `GET /api/app/menu?branchId=…`, `GET /api/app/menu/top?branchId=…` | `404 BRANCH_NOT_FOUND` |
| `GET /api/app/cart` (savat shu filialga bog'langan bo'lsa) | `branch: null`, mahsulotlar savatda qoladi |
| `PUT /api/app/cart/branch { branchId }` | `400 BRANCH_NOT_FOUND` |
| `POST /api/app/orders` | `409 BRANCH_UNAVAILABLE` |

Ilova bularning hammasini avvaldan biladi (arxivlangan filial uchun yozilgan):
- `branch: null` bo'lsa, savat "Filialni tanlang" deb ko'rsatadi.
- `BRANCH_UNAVAILABLE` bo'lsa, `cart_screen.dart` `branchGone` matnini chiqaradi: "Bu filial endi
  mavjud emas. Boshqasini tanlang."
- Bitta filial qolsa, bosh sahifadagi filiallar qatori yashiriladi (`branch_carousel.dart`,
  `branches.length < 2`).
- Xaritada faqat ro'yxatdagi filiallar chiqadi (`branches_map_screen.dart`).

**Ochiq buyurtmalar:** filial nofaol bo'lishidan oldin berilgan buyurtma kuzatishda davom etadi, chunki
xodimlar filialda ishlashda davom etadi.

## 2. Nofaol mahsulot

Owner yoki filial mahsulotni **Nofaol** qilsa (`available: false`):

| So'rov | Natija |
| --- | --- |
| `GET /api/app/menu` (`?branchId=` bilan ham), `GET /api/app/menu/top` | Mahsulot **qaytmaydi** |
| `GET /api/app/menu/:id` (sevimlilar yoki eski havola) | `404` ("Menu item not found") |
| Savatda bo'lsa (`GET /cart`, `PUT /cart`) | Savatdan olib tashlanadi, `removed: [{ reason: "unavailable" }]`. Ilova buni "savat o'zgardi" deb ko'rsatadi |
| `POST /orders` savatda bo'lsa | `409 CART_CHANGED` va yangilangan savat |

Mahsulot qayta **Faol** qilinsa, menyuga o'z-o'zidan qaytadi. Ilovada qo'shimcha ish kerak emas.

## 3. Ilovadagi o'zgarish

Ilova filiallar ro'yxatini (`branchesProvider`) sessiya davomida keshda saqlaydi. Owner filialni nofaol
qilsa, ochiq turgan ilovada u keyingi yangilanishgacha ko'rinib turardi.

**Endi:** ilova fondan qaytganda (`AppLifecycleListener.onResume`) `branchesProvider` qayta yuklanadi,
shuning uchun nofaol filial bosh sahifadan va xaritadan yo'qoladi.
Fayl: `lib/features/shell/main_shell.dart`.

Pull-to-refresh avvaldan filiallarni yangilaydi (`home_screen.dart`, `_refresh`).

## 4. Xodimlar ilovasi (`robusta-mobile-admin`)

- Nofaol filial xodimi **kira oladi**. Buyurtmalar, tarix va menyu avvalgidek ishlaydi.
- Menyudagi "Mavjud / Tugagan" kaliti web'dagi **Faol / Nofaol** bilan bir xil. 2026-11-17 dan beri u
  **faqat shu filialga** ta'sir qiladi: tarmoq mahsuloti shu filialda o'chadi, boshqa filiallarda
  qoladi. O'lcham tugmalari ham filial holatini ko'rsatadi. Batafsil:
  [`robusta-web/docs/branch-menu.md`](../../robusta-web/docs/branch-menu.md).
- Mijoz ilovasi uchun o'zgarish yo'q: server filial mahsulotlarini faqat o'z filialida qaytaradi.
- **Qilindi:** filial nofaol bo'lsa, "Jonli" ekranining tepasida web'dagi kabi ogohlantirish chiqadi
  ("Bu filial nofaol: mijozlar uni ilovada ko'rmaydi…"). Ma'lumot `GET /api/admin/store` → `active`
  dan olinadi (`Branch.active`, `lib/data/models.dart`). Ilova fondan qaytganda `storeProvider`
  qayta yuklanadi, shuning uchun owner o'zgartirgan holat darhol ko'rinadi.
  Fayllar: `lib/features/live/live_screen.dart` (`_InactiveBranchBar`),
  `lib/features/shell/admin_shell.dart`, `lib/core/i18n/strings.dart` (`branchInactive`).

## 5. Tekshiruv ro'yxati

- [ ] Owner filialni nofaol qiladi. Ilovani fonga chiqarib qaytaring: filial bosh sahifadagi qatordan va
      xaritadan yo'qolgan.
- [ ] Savat shu filialga bog'langan bo'lsa: savat "Filialni tanlang" ko'rsatadi, mahsulotlar joyida.
- [ ] Eski ekrandan buyurtma berishga urinish: "Bu filial endi mavjud emas" xabari chiqadi.
- [ ] Faqat bitta faol filial qolganda bosh sahifadagi filiallar qatori yo'q, xaritada bitta pin.
- [ ] Mahsulot nofaol qilinadi: menyuda yo'q, savatda bo'lsa olib tashlanadi va xabar chiqadi.
- [ ] Mahsulot qayta faol qilinadi: pull-to-refresh'dan keyin menyuga qaytadi.
- [ ] Xodimlar ilovasi: filial nofaol qilinadi, ilovani fondan qaytaring, "Jonli" ekranida
      ogohlantirish chiqadi. Qayta faollashtirilganda yo'qoladi.
