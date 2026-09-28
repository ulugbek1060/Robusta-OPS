# Mobile app API — testing guide

Every customer-app endpoint, with a ready-to-run `curl` call and the real response the dev server returned on
2026-09-23. Use it to check the app screen by screen against the backend. The full reference (all rules and
limits) is [`mobile-api.md`](mobile-api.md). The latest changes are described in
[`mobile-profile-changes.md`](mobile-profile-changes.md).

## What changed recently

| Change | What the app should see |
| --- | --- |
| One branch only | `GET /branches` returns just `mill-lane` (Mill Lane). `old-town` and `airport-t2` no longer exist, and using them gives `400` |
| Profile = phone + name + date of birth | `email`, `gender` and `preferredBranchId` are gone from the profile. `birthDate` is **required** |
| `profileComplete` | `true` only when `fullName` **and** `birthDate` are set |
| Branch chosen in the cart | New `PUT /cart/branch`. `PUT /cart` no longer needs `branchId`. The cart returns a `branch` object. Ordering without a branch gives `400 BRANCH_REQUIRED` |
| OTP code in the response (dev only) | `POST /auth/otp/request` returns `devCode`. It is never sent in production |

## Setup

| Where the app runs | Base URL |
| --- | --- |
| Real phone, same Wi-Fi as the dev Mac | `http://192.168.0.224:4100/api/app` |
| iOS Simulator | `http://localhost:4100/api/app` |
| Android Emulator | `http://10.0.2.2:4100/api/app` |

- JSON in, JSON out. Errors are `{ "error": "…" }`, plus a `code` where the app should react.
- Auth header: `Authorization: Bearer <token>`. No cookies.
- Image paths (`imageUrl`) are relative: prepend the host, for example `http://192.168.0.224:4100/uploads/…`. An empty string means no photo.
- Debug builds need cleartext HTTP allowed: ATS `NSAllowsLocalNetworking` on iOS, and a debug network security config on Android.

Shell variables used below:

```bash
API=http://192.168.0.224:4100/api/app
J='content-type: application/json'
```

### Test data

Branch: `mill-lane` — Mill Lane, 14 Mill Lane, Riverside, open 07:00–21:00.

| Menu id | Name | Category | Price |
| --- | --- | --- | --- |
| `espresso` | Espresso | Coffee | 3 |
| `espresso-tonic` | Espresso Tonic | Coffee | 5.25 |
| `honey-oat-latte` | Honey Oat Latte | Coffee | 5.5 |
| `iced-cortado` | Iced Cortado | Coffee | 4.75 |
| `nitro-cold-brew` | Nitro Cold Brew | Coffee | 4.5 |
| `vanilla-flat-white` | Vanilla Flat White | Coffee | 5.85 |
| `avocado-toast` | Avocado Toast | Food | 8.5 |
| `almond-croissant` | Almond Croissant | Pastry | 4.25 |
| `cardamom-bun` | Cardamom Bun | Pastry | 3.5 |
| `matcha-cloud` | Matcha Cloud | Tea | 6 |

Any phone number works for sign-up. Use a fresh one per test run, because a number can only request 1 code a minute and 5 codes an hour.

To see an order change status, sign in to the staff app (`http://localhost:5183`, `+998 90 111 22 01` / `parol123`),
then mark the ticket ready or completed. The app's order screen should follow.

## Endpoints at a glance

| # | Method | Path | Token | Checked |
| --- | --- | --- | --- | --- |
| 1 | GET | `/branches` | – | 200 |
| 2 | GET | `/menu` | – | 200 |
| 3 | GET | `/menu/:id` | – | 200 / 404 |
| 4 | POST | `/auth/guest` | – | 200 |
| 5 | GET | `/session` | guest or customer | 200 |
| 6 | GET | `/cart` | guest or customer* | 200 |
| 7 | PUT | `/cart` | guest or customer* | 200 / 400 |
| 7b | PUT | `/cart/branch` | guest or customer* | 200 / 400 |
| 8 | DELETE | `/cart` | guest or customer* | 200 |
| 9 | POST | `/orders` | guest or customer* | 201 / 400 / 409 / 429 |
| 10 | GET | `/orders` | guest or customer* | 200 |
| 11 | GET | `/orders/:id` | guest or customer* | 200 / 404 |
| 12 | POST | `/auth/otp/request` | – | 200 / 429 |
| 13 | POST | `/auth/otp/verify` | – (guest token optional) | 200 / 400 |
| 14 | GET | `/me` | customer | 200 / 401 |
| 15 | PUT | `/me/profile` | customer | 200 / 400 |
| 16 | POST | `/auth/logout` | customer | 200 |
| 17 | DELETE | `/me` | customer | 200 |

\* A signed-in customer must have a complete profile first, or the call returns `403 PROFILE_INCOMPLETE`.

---

## 1. Browse (no token)

### 1.1 `GET /branches`

```bash
curl -s $API/branches
```

```json
{
  "docs": [
    { "id": "mill-lane", "name": "Mill Lane", "address": "14 Mill Lane, Riverside", "phone": "+998 71 200 10 14",
      "lat": 41.31128, "lng": 69.27968, "opensAt": "07:00", "closesAt": "21:00", "isOpen": true }
  ]
}
```

**Check in the app:** only one branch is listed. If the app has a branch picker, it can pre-select the only branch.

### 1.2 `GET /menu?category=&search=&page=&limit=&all=`

```bash
curl -s "$API/menu?limit=2"                 # paged
curl -s "$API/menu?category=Coffee&all=true" # one category, no paging
curl -s "$API/menu?search=latte"
```

```json
{
  "docs": [
    { "id": "espresso", "name": "Espresso", "category": "Coffee", "price": 3,
      "description": "Double shot, pulled to order.", "roast": "Dark", "origin": "Brazil, Cerrado",
      "caffeineMg": 128, "calories": 5, "prepMinutes": 2,
      "ingredients": [ { "name": "Espresso beans", "amount": "18 g" }, { "name": "Filtered water", "amount": "36 ml" } ],
      "imageUrl": "" },
    { "id": "espresso-tonic", "name": "Espresso Tonic", "category": "Coffee", "price": 5.25, "…": "…" }
  ],
  "page": 1, "limit": 2, "totalDocs": 10, "totalPages": 5, "hasPrevPage": false, "hasNextPage": true
}
```

`category` is one of `Coffee`, `Tea`, `Pastry`, `Food`, `Other`. The default page size is 25 and the maximum is 200.

### 1.3 `GET /menu/:id`

```bash
curl -s $API/menu/espresso   # 200, same shape as one item above
curl -s $API/menu/nope       # 404
```

```json
{ "error": "Menu item not found" }
```

## 2. Guest mode

### 2.1 `POST /auth/guest`

```bash
GUEST=$(curl -s -X POST $API/auth/guest | jq -r .token)
```

```json
{ "token": "eyJhbGciOi…", "tokenType": "Bearer", "expiresIn": 2592000, "kind": "guest",
  "guestId": "6f1db36f-1944-41bf-a0db-e83cb915bfd6" }
```

Call it once when the app has no token, and store the token. Limit: 30 per hour per IP.

### 2.2 `GET /session`

```bash
curl -s $API/session -H "authorization: Bearer $GUEST"
```

```json
{ "kind": "guest" }
```

A guest calling an account-only endpoint (`/me`, `/me/profile`, `/auth/logout`, `DELETE /me`) gets:

```json
401 { "error": "Sign in to use this.", "code": "SIGN_IN_REQUIRED" }
```

## 3. Cart

The same shape comes back from `GET`, `PUT` and `DELETE`. Prices and names always come from the live menu.

### 3.1 `GET /cart`

```bash
curl -s $API/cart -H "authorization: Bearer $GUEST"
```

```json
{ "branchId": null, "branch": null, "lines": [], "total": 0, "removed": [] }
```

### 3.2 `PUT /cart` — replaces the cart's items

```bash
curl -s -X PUT $API/cart -H "authorization: Bearer $GUEST" -H "$J" \
  -d '{"lines":[{"menuItemId":"espresso","qty":2},{"menuItemId":"almond-croissant","qty":1}]}'
```

`branchId` is optional here and the branch already chosen is kept. Before one is chosen, `branchId` and `branch` are `null`.

### 3.2b `PUT /cart/branch` — choose the branch that prepares the order

```bash
curl -s -X PUT $API/cart/branch -H "authorization: Bearer $GUEST" -H "$J" -d '{"branchId":"mill-lane"}'
```

```json
{
  "branchId": "mill-lane",
  "branch": { "id": "mill-lane", "name": "Mill Lane", "address": "14 Mill Lane, Riverside",
              "opensAt": "07:00", "closesAt": "21:00", "isOpen": true },
  "lines": [
    { "menuItemId": "espresso", "name": "Espresso", "price": 3, "qty": 2, "lineTotal": 6, "imageUrl": "" },
    { "menuItemId": "almond-croissant", "name": "Almond Croissant", "price": 4.25, "qty": 1, "lineTotal": 4.25, "imageUrl": "" }
  ],
  "total": 10.25,
  "removed": []
}
```

A branch that no longer exists (for example the old `old-town`) is refused:

```json
400 { "error": "Choose a branch that exists.", "code": "BRANCH_NOT_FOUND" }
```

Choosing a branch while the cart is empty gives `400 CART_EMPTY`. See [`mobile-cart-branch.md`](mobile-cart-branch.md) for the full cart-screen flow.

Rules: `qty` is 1–99, at most 50 different items, and repeated ids are merged. An empty `lines` list empties the cart.
`removed` lists items that can no longer be sold. Show them as a warning.

### 3.3 `DELETE /cart`

```bash
curl -s -X DELETE $API/cart -H "authorization: Bearer $GUEST"
```

```json
{ "branchId": null, "branch": null, "lines": [], "total": 0, "removed": [] }
```

With no token at all, cart and order calls return `401 { "error": "Not authenticated" }`.

## 4. Orders

### 4.1 `POST /orders` — as a guest

A guest must send `name` and can optionally send `phone`. `note` is optional, up to 300 characters.

```bash
curl -s -X POST $API/orders -H "authorization: Bearer $GUEST" -H "$J" \
  -d '{"name":"Jamshid","phone":"+998 90 555 00 11","note":"Oat milk please"}'
```

```json
201
{
  "id": "1122", "branchId": "mill-lane", "branchName": "Mill Lane", "status": "new",
  "lines": [
    { "menuItemId": "espresso", "name": "Espresso", "qty": 2, "price": 3, "lineTotal": 6 },
    { "menuItemId": "almond-croissant", "name": "Almond Croissant", "qty": 1, "price": 4.25, "lineTotal": 4.25 }
  ],
  "total": 10.25, "note": "Oat milk please",
  "placedAt": "2026-09-23T18:18:34.368Z", "readyAt": null, "completedAt": null
}
```

The cart is emptied on success. Errors:

| Status | Body | When |
| --- | --- | --- |
| 400 | `{ "error": "Tell us your name (2–80 characters) so the barista can call it.", "code": "NAME_REQUIRED" }` | Guest without `name` |
| 400 | `{ "error": "Your cart is empty.", "code": "CART_EMPTY" }` | Nothing in the cart (also when the order button is pressed twice) |
| 400 | `{ "error": "Choose the branch that should prepare your order.", "code": "BRANCH_REQUIRED" }` | No branch chosen in the cart |
| 409 | `code: "CART_CHANGED"`, plus `cart` | An item became unavailable. Show the returned cart and ask again |
| 409 | `code: "BRANCH_CLOSED"` | The branch is switched to closed in the staff app |
| 409 | `code: "BRANCH_UNAVAILABLE"` | The branch was archived |
| 429 | `Retry-After` header | Guest: more than 5 orders an hour |
| 403 | `code: "PROFILE_INCOMPLETE"` | Signed-in customer without name and date of birth |

### 4.2 `GET /orders?status=&page=&limit=`

```bash
curl -s "$API/orders?limit=5" -H "authorization: Bearer $GUEST"
```

```json
{ "docs": [ { "id": "1122", "status": "new", "total": 10.25, "…": "same shape as 4.1" } ],
  "page": 1, "limit": 5, "totalDocs": 1, "totalPages": 1, "hasPrevPage": false, "hasNextPage": false }
```

`status` filter: `new`, `ready`, `completed`, `cancelled`. Newest first.

### 4.3 `GET /orders/:id`

```bash
curl -s $API/orders/1122 -H "authorization: Bearer $GUEST"
```

It returns one order in the same shape as 4.1. Poll it every 10–15 s while the tracking screen is open. `status` goes
`new → ready → completed`, or `cancelled`. Someone else's order returns `404`.

## 5. Sign up / sign in (phone + OTP)

### 5.1 `POST /auth/otp/request`

```bash
PHONE="+998 97 700 12 34"
CODE=$(curl -s $API/auth/otp/request -H "$J" -d "{\"phone\":\"$PHONE\"}" | jq -r .devCode)
```

```json
{ "ok": true, "expiresInSeconds": 120, "resendAfterSeconds": 60, "devCode": "732249" }
```

`devCode` appears **on the dev server only**. Prefill the OTP field with it in debug builds. In production it is
absent and the code comes by SMS.

Asking again within 60 s:

```json
429 { "error": "Please wait before asking for another code.", "retryAfterSec": 60 }
```

### 5.2 `POST /auth/otp/verify`

Send the guest token as the Bearer header, so the guest's cart and orders move into the account.

```bash
TOKEN=$(curl -s $API/auth/otp/verify -H "authorization: Bearer $GUEST" -H "$J" \
  -d "{\"phone\":\"$PHONE\",\"code\":\"$CODE\"}" | jq -r .token)
```

```json
{
  "token": "eyJhbGciOi…", "tokenType": "Bearer", "expiresIn": 2592000,
  "isNewUser": true, "profileComplete": false,
  "profile": { "id": "796c92ee-6008-4988-85d8-b1bf81e18f96", "phone": "998977001234",
               "fullName": "", "birthDate": null, "profileComplete": false,
               "createdAt": "2026-09-23T18:18:34.600Z" }
}
```

Wrong code:

```json
400 { "error": "Incorrect code.", "code": "OTP_INCORRECT", "attemptsLeft": 4 }
```

`OTP_EXPIRED` (400) means the code is expired, already used, or used up its 5 guesses: ask for a new code.

**Check in the app:** replace the stored guest token with `token`. If `profileComplete` is `false`, open the profile screen.

Until the profile is complete, cart and order calls answer:

```json
403 { "error": "Complete your profile first.", "code": "PROFILE_INCOMPLETE" }
```

## 6. Profile

### 6.1 `PUT /me/profile` — name and date of birth, both required

```bash
curl -s -X PUT $API/me/profile -H "authorization: Bearer $TOKEN" -H "$J" \
  -d '{"fullName":"Aziza Karimova","birthDate":"1998-05-14"}'
```

```json
{ "id": "796c92ee-6008-4988-85d8-b1bf81e18f96", "phone": "998977001234",
  "fullName": "Aziza Karimova", "birthDate": "1998-05-14",
  "profileComplete": true, "createdAt": "2026-09-23T18:18:34.600Z" }
```

Without a birth date (or with a future one):

```json
400 { "error": "Birth date must be a past date written as YYYY-MM-DD." }
```

A name that is too short or too long returns `400 { "error": "Full name must be between 2 and 80 characters." }`.
Any other field (`email`, `gender`, `phone`, …) is ignored.

### 6.2 `GET /me` and `GET /session`

```bash
curl -s $API/me      -H "authorization: Bearer $TOKEN"
curl -s $API/session -H "authorization: Bearer $TOKEN"
```

```json
{ "id": "796c…", "phone": "998977001234", "fullName": "Aziza Karimova", "birthDate": "1998-05-14",
  "profileComplete": true, "createdAt": "2026-09-23T18:18:34.600Z" }
```

```json
{ "kind": "customer", "profile": { "…": "same object as /me" } }
```

### 6.3 Ordering as a signed-in customer

The name and phone come from the profile, so only `note` is sent. The guest's cart came along at sign-up.

```bash
curl -s $API/cart -H "authorization: Bearer $TOKEN"
curl -s -X POST $API/orders -H "authorization: Bearer $TOKEN" -H "$J" -d '{"note":"No sugar"}'
curl -s $API/orders -H "authorization: Bearer $TOKEN"
```

```json
201 { "id": "1123", "branchId": "mill-lane", "branchName": "Mill Lane", "status": "new",
      "lines": [ { "menuItemId": "matcha-cloud", "name": "Matcha Cloud", "qty": 1, "price": 6, "lineTotal": 6 } ],
      "total": 6, "note": "No sugar", "placedAt": "…", "readyAt": null, "completedAt": null }
```

`GET /orders` now lists both `1123` and `1122`, the order placed as a guest before signing up.

### 6.4 `POST /auth/logout`

```bash
curl -s -X POST $API/auth/logout -H "authorization: Bearer $TOKEN"   # { "ok": true }
curl -s $API/me -H "authorization: Bearer $TOKEN"                    # 401 { "error": "Not authenticated" }
```

This revokes every token of the account on all devices. After logout, get a new guest token.

### 6.5 `DELETE /me`

```bash
curl -s -X DELETE $API/me -H "authorization: Bearer $TOKEN"   # { "ok": true }
```

This deletes the account and its cart, and the token stops working at once (`401`). Placed orders stay with the branch.
The number can register again.

---

## Run everything at once

It needs `jq`. It uses a fresh phone number each run, so the OTP limits never get in the way.

```bash
#!/usr/bin/env bash
set -e
API=${API:-http://192.168.0.224:4100/api/app}
J='content-type: application/json'
PHONE="+99897$(date +%s | tail -c 8)"

echo "branches:"; curl -s $API/branches | jq -c '.docs[] | {id, name}'
echo "menu:";     curl -s "$API/menu?all=true" | jq -c '.docs[] | {id, price}'

GUEST=$(curl -s -X POST $API/auth/guest | jq -r .token)
curl -s -X PUT $API/cart -H "authorization: Bearer $GUEST" -H "$J" \
  -d '{"lines":[{"menuItemId":"espresso","qty":2}]}' | jq -c '{total}'
curl -s -X PUT $API/cart/branch -H "authorization: Bearer $GUEST" -H "$J" \
  -d '{"branchId":"mill-lane"}' | jq -c '{branch: .branch.name}'
curl -s -X POST $API/orders -H "authorization: Bearer $GUEST" -H "$J" -d '{"name":"Test Guest"}' | jq -c '{id, status}'

CODE=$(curl -s $API/auth/otp/request -H "$J" -d "{\"phone\":\"$PHONE\"}" | jq -r .devCode)
TOKEN=$(curl -s $API/auth/otp/verify -H "authorization: Bearer $GUEST" -H "$J" \
  -d "{\"phone\":\"$PHONE\",\"code\":\"$CODE\"}" | jq -r .token)
curl -s -X PUT $API/me/profile -H "authorization: Bearer $TOKEN" -H "$J" \
  -d '{"fullName":"Test Customer","birthDate":"1998-05-14"}' | jq -c '{fullName, birthDate, profileComplete}'
curl -s $API/orders -H "authorization: Bearer $TOKEN" | jq -c '{totalDocs}'
```

## App checklist

- [ ] Launch with no token: menu and branch (Mill Lane only) load without signing in
- [ ] First add-to-cart gets a guest token and the cart shows server totals
- [ ] Cart screen shows a branch picker. Ordering is blocked until a branch is chosen
- [ ] Guest checkout asks for a name. `NAME_REQUIRED` is shown on the form
- [ ] Order tracking polls `GET /orders/:id` and updates when staff mark it ready or completed
- [ ] Sign-up: phone → OTP (prefilled from `devCode` in debug) → profile screen
- [ ] Profile screen has only name and date of birth (phone read-only). No email, gender or branch fields
- [ ] Guest orders appear in history after signing up
- [ ] `403 PROFILE_INCOMPLETE` opens the profile screen
- [ ] `401` on any call drops the token and falls back to a guest token
- [ ] `429` disables the resend button until `retryAfterSec` has passed
- [ ] Logout and account deletion return the app to guest mode
