# Customer mobile app API

Base path: `/api/app` (local: `http://localhost:4100/api/app`). JSON in, JSON out. Errors are
`{ "error": "message" }`, with an extra machine-readable `"code"` where the app needs to react
(listed per endpoint).

**Scope.** This API is for customers only. Everything the app needs is under `/api/app` and is listed
below; the app must not call anything else on the server. Owner, branch-management and staff endpoints
are separate systems with their own sign-in and are deliberately not part of this document. A customer
token is refused by all of them, and their credentials are refused here.

**Guest mode.** No account is needed to use the app. The menu and branches need no token at all, and
one call (`POST /auth/guest`, no credentials) gives a guest token that unlocks the cart, ordering and
order tracking. Signing up is optional and only adds a profile, loyalty points and a history that
follows the person across devices. See [Guest mode](#guest-mode).

## Endpoints at a glance

| Method | Path | Auth | Purpose |
| --- | --- | --- | --- |
| POST | `/auth/guest` | – | Get a guest token — no sign-in |
| GET | `/session` | guest or customer | Who am I: `guest` or `customer` |
| POST | `/auth/otp/request` | – | Send a 6-digit code by SMS |
| POST | `/auth/otp/verify` | – | Trade the code for a token (creates the account on first use) |
| POST | `/auth/logout` | customer | Revoke all tokens for this account |
| GET | `/me` | customer | Current profile |
| PUT | `/me/profile` | customer | Save full name and other details |
| DELETE | `/me` | customer | Delete the account |
| GET | `/branches` | – | Active branches |
| GET | `/menu` | – | Menu list (`category`, `search`, paging) |
| GET | `/menu/:id` | – | One menu item |
| GET | `/cart` | guest, or customer with profile | Priced cart |
| PUT | `/cart` | guest, or customer with profile | Replace the cart's items |
| PUT | `/cart/branch` | guest, or customer with profile | Choose which branch prepares the order |
| DELETE | `/cart` | guest, or customer with profile | Empty the cart |
| POST | `/orders` | guest, or customer with profile | Place the order from the cart |
| GET | `/orders` | guest, or customer with profile | My orders (paged) |
| GET | `/orders/:id` | guest, or customer with profile | One order and its status |
| PUT | `/push/token` | guest or customer | Register this device's FCM token (see [`mobile-push-notifications.md`](mobile-push-notifications.md)) |
| DELETE | `/push/token` | guest or customer | Stop push notifications to this device |

## Recommended app flow

1. **Launch:** if a token is stored, call `GET /session`. `kind` tells you whether it is a `guest` or a
   `customer`. A `401` means the token expired: forget it and carry on as if there were none.
   With no token, you can already show the menu (step 3) — you only need one once something is added to the cart.
2. **Get a guest token** (once, when there is no valid token): `POST /auth/guest`, store the `token`.
   You do not need to ask the user for anything.
3. **Home / menu:** `GET /menu` (no token needed). The menu is the same at every branch, so no branch is needed yet.
4. **Cart:** every add/remove/change sends all items with `PUT /cart`; show the returned
   `lines`/`total`, and warn about anything in `removed`.
5. **Branch:** on the cart screen the user picks the branch that prepares the order, from `GET /branches`,
   with `PUT /cart/branch`. The cart remembers it; `branch` in the cart response says which one is chosen.
6. **Checkout:** `POST /orders`. A guest sends `name` (and optionally `phone`); a signed-in customer
   sends nothing extra. On `CART_CHANGED`, show the returned `cart` and let the user confirm again.
7. **Tracking:** while the order is `pending`, poll `GET /orders/:id` every 5 s until the café accepts, declines or times out
   (see [`mobile-order-acceptance.md`](mobile-order-acceptance.md)). After that, poll every 10–15 s while the screen is open for `new → ready → completed`.
   `GET /orders` is the history screen.
8. **Sign up / sign in (optional, any time):** `POST /auth/otp/request`, then `POST /auth/otp/verify` — **send the
   guest token as the Bearer header on the verify call**, so the guest's cart and past orders move into the
   account. Replace the stored guest token with the returned customer token. If `profileComplete` is `false`,
   show the profile screen (`PUT /me/profile`). Offer this after an order ("Sign up to earn points") or from a
   profile tab, not as a wall in front of the menu.

Any `401` on a cart/order call means the token expired or was revoked: get a new guest token (or sign in
again) and retry. A guest cart survives 30 days without being touched.

## Quick start with curl

Guest — no sign-in at all:
```bash
API=http://localhost:4100/api/app

# 1. Browse (no token needed)
curl -s $API/branches
curl -s "$API/menu?category=Coffee"

# 2. Get a guest token
GUEST=$(curl -s -X POST $API/auth/guest | jq -r .token)

# 3. Fill the cart, choose the branch, and order (a guest gives a name at checkout)
curl -s -X PUT $API/cart -H "authorization: Bearer $GUEST" -H 'content-type: application/json' \
  -d '{"lines":[{"menuItemId":"<item id from /menu>","qty":2}]}'
curl -s -X PUT $API/cart/branch -H "authorization: Bearer $GUEST" -H 'content-type: application/json' \
  -d '{"branchId":"mill-lane"}'
curl -s -X POST $API/orders -H "authorization: Bearer $GUEST" -H 'content-type: application/json' \
  -d '{"name":"Jamshid","phone":"+998 90 555 00 11","note":"Oat milk please"}'

# 4. Follow it
curl -s $API/orders -H "authorization: Bearer $GUEST"
```

Signing up (optional) — keeps the guest's cart and orders:
```bash
# Ask for a code (in dev it comes back as devCode, and is also printed in the server console)
curl -s $API/auth/otp/request -H 'content-type: application/json' -d '{"phone":"+998 91 777 88 99"}'

# Verify it, sending the guest token so its cart and orders come along
TOKEN=$(curl -s $API/auth/otp/verify -H "authorization: Bearer $GUEST" -H 'content-type: application/json' \
  -d '{"phone":"+998 91 777 88 99","code":"123456"}' | jq -r .token)

# Fill in the profile — after this, orders use your verified name and phone and earn loyalty points
curl -s -X PUT $API/me/profile -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"fullName":"Aziza Karimova","birthDate":"1998-05-14"}'
```

## Status codes

| Status | Meaning |
| --- | --- |
| 400 | Bad input, or an OTP problem |
| 401 | Missing, invalid, expired or revoked token. `SIGN_IN_REQUIRED` means a guest token was used on an account-only endpoint |
| 403 | `PROFILE_INCOMPLETE` — a signed-in customer must fill in the profile first (guests are never asked) |
| 404 | Not found (also: someone else's order) |
| 409 | The request is fine but the state is not — see `code` |
| 429 | Rate limited; `Retry-After` header and `retryAfterSec` say when |
| 503 | SMS delivery is not configured |

## Authentication

Send `Authorization: Bearer <token>` (no cookies). There are two kinds of token, both JWTs valid for
**30 days** (`expiresIn` is in seconds), with no refresh token: when one expires, get a new guest token or
sign in again with an OTP.

| Token | How you get it | Can do |
| --- | --- | --- |
| none | – | menu, branches |
| **guest** | `POST /auth/guest` | the above, plus cart, orders, order tracking, `/session` |
| **customer** | `POST /auth/otp/verify` | everything a guest can, plus profile (`/me…`), logout, loyalty points |

| Needs | Endpoints |
| --- | --- |
| Nothing | `auth/guest`, `auth/otp/*`, `branches`, `menu`, `menu/:id` |
| Guest **or** customer token | `session`, `cart`, `orders` (a customer must have completed the profile) |
| Customer token only | `me`, `me/profile`, `auth/logout` |

Phone numbers are accepted in any format (`+998 90 123 45 67`, `998901234567`) and stored as digits.
Phones are always returned as digits only.

## Guest mode

### `POST /auth/guest`
No body, no credentials.
```json
{ "token": "eyJ…", "tokenType": "Bearer", "expiresIn": 2592000, "kind": "guest", "guestId": "0b6f…" }
```
Request it once and store it. Limited to 30 per hour per IP address → `429`.

### `GET /session`
Works with either token: `{ "kind": "guest" }`, or `{ "kind": "customer", "profile": { … } }`.

### How a guest differs from a customer
- **Ordering.** A guest sends `name` (2–80 characters, required, else `400 NAME_REQUIRED`) and optionally
  `phone` when placing an order. Nothing about it is verified.
- **No loyalty.** A guest's ticket is not tied to any loyalty record, so it earns no points. The phone number
  is only shown to the branch. Points come from signing up, where the phone number is verified.
- **Limits.** A guest can place 5 orders per hour (and 20 per hour per IP address) → `429` with `Retry-After`.
  Signed-in customers have no such limit.
- **Cart.** Stored on the server like a customer's, and deleted if untouched for 30 days.
- **Not available:** the profile (`/me…`), logout and account deletion answer `401` with code `SIGN_IN_REQUIRED`.
- **Order history.** A guest sees only the orders placed with their own token. Losing the token (uninstalling
  the app) loses access to them — signing up is what makes the history permanent.

### Signing up later
Call `POST /auth/otp/verify` with the guest token as the Bearer header. On success the guest's cart and past
orders move into the account: the cart is adopted only if the account does not already have one (the account's
own cart wins), and past orders appear in `GET /orders`. The old guest token then owns nothing and should be
discarded. Orders made as a guest stay without loyalty points; only orders placed after signing up earn them.
A missing or invalid guest token on that call is simply ignored.

## 1. Registration and sign-in (phone + OTP)

Registration and sign-in are the same flow: the first successful verification of a number creates the account.

### `POST /auth/otp/request`
```json
{ "phone": "+998 91 777 88 99" }
```
```json
{ "ok": true, "expiresInSeconds": 120, "resendAfterSeconds": 60, "devCode": "482913" }
```
- `devCode` is **for testing only**: it is present only while the development SMS provider (`SMS_PROVIDER=console`)
  is in use, which is refused in production. With a real gateway the field is absent and the code arrives by SMS —
  the app must not rely on it.
- The answer is identical whether or not the number is registered.
- Limits: 1 code per 60 s and 5 per hour per phone, 20 requests per hour per IP → `429`.
- `503` when no SMS gateway is configured (see *Going live* below).

### `POST /auth/otp/verify`
```json
{ "phone": "+998 91 777 88 99", "code": "482913" }
```
```json
{
  "token": "eyJ…",
  "tokenType": "Bearer",
  "expiresIn": 2592000,
  "isNewUser": true,
  "profileComplete": false,
  "profile": { "id": "…", "phone": "998917778899", "fullName": "", "birthDate": null,
               "profileComplete": false, "createdAt": "…" }
}
```
Send the person to the profile screen whenever `profileComplete` is `false` — not only when `isNewUser`
is `true` (someone may have verified and quit before filling it in).

Failures (all `400`): `OTP_INCORRECT` (with `attemptsLeft`), `OTP_EXPIRED` (expired, already used, or
5 guesses spent — request a new code). A code is valid for 2 minutes, 5 guesses, once.

### `POST /auth/logout`
Revokes **every** token issued for this account, on all devices. → `{ "ok": true }`

## 2. Profile

### `GET /me`
Returns the profile object shown above.

### `PUT /me/profile`
The profile is the name and date of birth, both required. `profileComplete` is `true` once both are set.
```json
{ "fullName": "Aziza Karimova", "birthDate": "1998-05-14" }
```
| Field | Rule |
| --- | --- |
| `fullName` | required, 2–80 characters. Shown as the name on the order ticket |
| `birthDate` | required, `YYYY-MM-DD`, a real past date (1900 or later) |

The phone number cannot be changed here; a `phone` in the body is ignored, as is any other field.

### `DELETE /me`
Deletes the account and its cart; the token stops working immediately. Tickets already placed are kept by
the branch as its sales record, and the number can register again later.

## 3. Menu (public, read-only)

The menu is chain-wide — every branch serves the same items at the same prices, so nothing here takes a branch.
Only items that are available and not archived are returned.

### `GET /branches`
```json
{ "docs": [ { "id": "mill-lane", "name": "Mill Lane", "address": "…", "phone": "…", "lat": 41.31128, "lng": 69.27968,
              "opensAt": "07:00", "closesAt": "21:00", "isOpen": true } ] }
```

### `GET /menu?category=&search=&page=&limit=`
`category` is one of `Coffee`, `Tea`, `Pastry`, `Food`, `Other`. `search` matches name, category and origin.
Paginated: `{ docs, page, limit, totalDocs, totalPages, hasPrevPage, hasNextPage }` (default 25 per page, max 200).
Add `all=true` to get everything in one response.
```json
{ "id": "flat-white", "name": "Flat White", "category": "Coffee", "price": 4.75, "description": "…",
  "roast": "Medium", "origin": "Ethiopia", "caffeineMg": 130, "calories": 120, "prepMinutes": 4,
  "ingredients": [ { "name": "Espresso", "amount": "2 shots" } ], "imageUrl": "/uploads/abc123.jpg" }
```
`imageUrl` is a path on this API: prepend the API's base URL. It is `""` when there is no photo.

### `GET /menu/:id`
One item, same shape. `404` if it does not exist or is not orderable.

## 4. Cart and orders

### The cart
One cart per guest or customer, stored on the server, for **one branch**, chosen on the cart screen. Only ids and
quantities are stored; names, prices and availability are read from the live menu every time, and any price the client
sends is ignored.

`GET /cart`, `PUT /cart`, `PUT /cart/branch` and `DELETE /cart` all return:
```json
{
  "branchId": "mill-lane",
  "branch": { "id": "mill-lane", "name": "Mill Lane", "address": "14 Mill Lane, Riverside",
              "opensAt": "07:00", "closesAt": "21:00", "isOpen": true },
  "lines": [ { "menuItemId": "flat-white", "name": "Flat White", "price": 4.75, "qty": 2, "lineTotal": 9.5, "imageUrl": "…" } ],
  "total": 9.5,
  "removed": [ { "menuItemId": "cold-brew", "name": "Cold Brew", "reason": "unavailable" } ]
}
```
`removed` lists lines that can no longer be sold (`unavailable`: switched off or archived; `not_found`: gone).
They are left out of `lines` and `total`, but stay in the stored cart, so an item that returns to the menu returns to the cart.
`branchId` and `branch` are `null` until a branch is chosen. `branch` is also `null` if the chosen branch was archived since.

`PUT /cart` replaces the cart's items:
```json
{ "lines": [ { "menuItemId": "flat-white", "qty": 2 } ] }
```
`qty` is a whole number 1–99, at most 50 different items, repeated ids are merged, an unknown id is `400`.
An empty `lines` list empties the cart (and forgets the branch). `branchId` is optional here: when sent, it also sets
the branch; when left out, the branch already chosen is kept.

### `PUT /cart/branch`
Chooses the branch that prepares the order. Only the branch changes; the items stay.
```json
{ "branchId": "mill-lane" }
```
Returns the cart. `400 BRANCH_NOT_FOUND` for an unknown or archived branch, `400 CART_EMPTY` when the cart has no items.
A closed branch can be chosen (show `branch.isOpen`), but ordering there answers `409 BRANCH_CLOSED` until it opens.

### `POST /orders`
Signed-in customer:
```json
{ "note": "Oat milk please" }
```
Guest:
```json
{ "name": "Jamshid", "phone": "+998 90 555 00 11", "note": "Oat milk please" }
```
Turns the cart into a ticket at the cart's branch (channel `app`). The ticket starts **`pending`**: the branch has
2 minutes to accept it (→ `new`) or decline it. If nobody answers, it is cancelled with `cancelReason: "timeout"`. A
declined or timed-out order puts its items back in the cart. The screens are in
[`mobile-order-acceptance.md`](mobile-order-acceptance.md).
For a customer the ticket carries the profile name and verified phone (any `name`/`phone` in the body is ignored)
and loyalty points are earned at that branch when the order is completed. For a guest, see
[Guest mode](#guest-mode) — no points. Returns `201`:
```json
{ "id": "1271", "branchId": "mill-lane", "branchName": "Mill Lane", "status": "pending",
  "acceptBy": "…", "acceptedAt": null, "cancelReason": null,
  "lines": [ { "menuItemId": "flat-white", "name": "Flat White", "qty": 2, "price": 4.75, "lineTotal": 9.5 } ],
  "total": 9.5, "note": "Oat milk please", "placedAt": "…", "readyAt": null, "completedAt": null }
```
`note` is optional, up to 300 characters. The cart is emptied on success. Failures:

| Status | `code` | When |
| --- | --- | --- |
| 400 | `CART_EMPTY` | nothing in the cart |
| 400 | `BRANCH_REQUIRED` | no branch chosen yet — ask for one, `PUT /cart/branch`, then retry |
| 400 | `NAME_REQUIRED` | guest only: no usable `name` |
| 429 | – | guest only: too many orders in the last hour (`Retry-After` says when) |
| 409 | `CART_CHANGED` | an item became unavailable (response includes `cart`), or the cart was edited at the same moment. Show the cart and let the customer decide — the order is never placed without an item they asked for |
| 409 | `BRANCH_CLOSED` | the branch is switched to closed |
| 409 | `BRANCH_UNAVAILABLE` | the branch was archived |

Pressing the button twice cannot create two tickets: exactly one request takes the cart, the others get `CART_CHANGED`/`CART_EMPTY`.

### `GET /orders?status=&page=&limit=`
The shopper's own tickets across all branches, newest first, paginated like the menu. `status` is `pending`, `new`, `ready`, `completed` or `cancelled`.

### `GET /orders/:id`
One ticket, same shape. `404` for a ticket that is not theirs (a guest can only see tickets placed with their own token). Poll this to follow `pending → new → ready → completed`, or `cancelled`. `cancelReason` says why: `declined` or
`timeout` (the café did not take it; offer Try again), or `staff` (cancelled after it was accepted). `acceptBy` is
set only while `pending`.

## Going live

- **SMS gateway.** Only a development provider is built in: it prints the code to the server console, and it is *refused* when `NODE_ENV=production`
  (the request endpoint answers `503`, so real codes can never land in a log). Add a provider — one `send(phone, text)` method — in
  `server/src/lib/sms.ts` and select it with `SMS_PROVIDER`.
- **Push notifications.** `PUSH_PROVIDER=console` (the default) only logs, and is off when `NODE_ENV=production`. Set
  `PUSH_PROVIDER=fcm` plus `FIREBASE_SERVICE_ACCOUNT` (the key as JSON) or `GOOGLE_APPLICATION_CREDENTIALS` (a path). A push
  failure never fails the staff action that triggered it.
- **Behind a proxy or load balancer**, set `app.set('trust proxy', …)`; otherwise the per-IP limit sees the proxy's address for everyone.
  The per-IP counters are in process memory (per instance, reset on restart); the per-phone limits are in the database.
- **Guest tokens are stateless**: they cannot be revoked, only expire (30 days). They hold no personal data, and the per-guest and per-IP
  limits are what stop them being used to flood a branch with orders. Those limits are in process memory, like the OTP per-IP ones.
