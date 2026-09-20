# Customer mobile app API

Base path: `/api/app` (local: `http://localhost:4100/api/app`). JSON in, JSON out. Errors are
`{ "error": "message" }`, with an extra machine-readable `"code"` where the app needs to react
(listed per endpoint).

**Scope.** This API is for customers only. Everything the app needs is under `/api/app` and is listed
below; the app must not call anything else on the server. Owner, branch-management and staff endpoints
are separate systems with their own sign-in and are deliberately not part of this document. A customer
token is refused by all of them, and their credentials are refused here.

## Endpoints at a glance

| Method | Path | Auth | Purpose |
| --- | --- | --- | --- |
| POST | `/auth/otp/request` | – | Send a 6-digit code by SMS |
| POST | `/auth/otp/verify` | – | Trade the code for a token (creates the account on first use) |
| POST | `/auth/logout` | token | Revoke all tokens for this account |
| GET | `/me` | token | Current profile |
| PUT | `/me/profile` | token | Save full name and other details |
| DELETE | `/me` | token | Delete the account |
| GET | `/branches` | – | Active branches |
| GET | `/menu` | – | Menu list (`category`, `search`, paging) |
| GET | `/menu/:id` | – | One menu item |
| GET | `/cart` | token + profile | Priced cart |
| PUT | `/cart` | token + profile | Replace the cart |
| DELETE | `/cart` | token + profile | Empty the cart |
| POST | `/orders` | token + profile | Place the order from the cart |
| GET | `/orders` | token + profile | My orders (paged) |
| GET | `/orders/:id` | token + profile | One order and its status |

## Recommended app flow

1. **Launch:** if a token is stored, call `GET /me`. A `401` means signed out — go to step 2. Otherwise
   go to step 4 (or step 3 if `profileComplete` is `false`).
2. **Phone screen:** `POST /auth/otp/request`, then the code screen: `POST /auth/otp/verify`. Store the
   `token`. Handle `429` (show a resend countdown from `retryAfterSec`) and `OTP_INCORRECT` (show
   `attemptsLeft`).
3. **Profile screen:** shown while `profileComplete` is `false`. `PUT /me/profile` with at least
   `fullName`.
4. **Home / menu:** `GET /branches` and `GET /menu` (no token needed). The user picks a branch.
5. **Cart:** every add/remove/change sends the whole cart with `PUT /cart`; show the returned
   `lines`/`total`, and warn about anything in `removed`.
6. **Checkout:** `POST /orders`. On `CART_CHANGED`, show the returned `cart` and let the user confirm again.
7. **Tracking:** poll `GET /orders/:id` (every 10–15 s while the screen is open) for `new → ready → completed`.
   `GET /orders` is the history screen.

Any request that returns `401` after sign-in means the token expired or was revoked: clear it and
return to step 2.

## Quick start with curl

```bash
API=http://localhost:4100/api/app

# 1. Ask for a code (in dev the code is printed in the server console)
curl -s $API/auth/otp/request -H 'content-type: application/json' \
  -d '{"phone":"+998 91 777 88 99"}'

# 2. Verify it — keep the token
TOKEN=$(curl -s $API/auth/otp/verify -H 'content-type: application/json' \
  -d '{"phone":"+998 91 777 88 99","code":"123456"}' | jq -r .token)

# 3. Fill in the profile
curl -s -X PUT $API/me/profile -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"fullName":"Aziza Karimova","birthDate":"1998-05-14","gender":"female"}'

# 4. Browse (no token needed)
curl -s $API/branches
curl -s "$API/menu?category=Coffee"

# 5. Fill the cart and order
curl -s -X PUT $API/cart -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"branchId":"old-town","lines":[{"menuItemId":"<item id from /menu>","qty":2}]}'
curl -s -X POST $API/orders -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"note":"Oat milk please"}'

# 6. Follow it
curl -s $API/orders -H "authorization: Bearer $TOKEN"
```

## Status codes

| Status | Meaning |
| --- | --- |
| 400 | Bad input, or an OTP problem |
| 401 | Missing, invalid, expired or revoked token |
| 403 | `PROFILE_INCOMPLETE` — fill in the profile first |
| 404 | Not found (also: someone else's order) |
| 409 | The request is fine but the state is not — see `code` |
| 429 | Rate limited; `Retry-After` header and `retryAfterSec` say when |
| 503 | SMS delivery is not configured |

## Authentication

Send `Authorization: Bearer <token>` (no cookies). The token is a JWT valid for **30 days**
(`expiresIn` is in seconds). There is no refresh token: when it expires, or after logout, the
app signs in again with a new OTP.

| Needs | Endpoints |
| --- | --- |
| Nothing | `auth/otp/*`, `branches`, `menu`, `menu/:id` |
| Token | `me`, `me/profile`, `auth/logout` |
| Token **and** completed profile | `cart`, `orders` |

Phone numbers are accepted in any format (`+998 90 123 45 67`, `998901234567`) and stored as digits.
Phones are always returned as digits only.

## 1. Registration and sign-in (phone + OTP)

Registration and sign-in are the same flow: the first successful verification of a number creates the account.

### `POST /auth/otp/request`
```json
{ "phone": "+998 91 777 88 99" }
```
```json
{ "ok": true, "expiresInSeconds": 120, "resendAfterSeconds": 60 }
```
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
  "profile": { "id": "…", "phone": "998917778899", "fullName": "", "birthDate": null, "gender": null,
               "email": null, "preferredBranchId": null, "profileComplete": false, "createdAt": "…" }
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
A **full replacement** of these fields: `fullName` is required, and an optional field that is left out is cleared.
```json
{ "fullName": "Aziza Karimova", "birthDate": "1998-05-14", "gender": "female",
  "email": "aziza@example.com", "preferredBranchId": "old-town" }
```
| Field | Rule |
| --- | --- |
| `fullName` | required, 2–80 characters |
| `birthDate` | optional, `YYYY-MM-DD`, a real past date |
| `gender` | optional, `male` / `female` / `other` |
| `email` | optional, valid address |
| `preferredBranchId` | optional, an existing branch id |

The phone number cannot be changed here; a `phone` in the body is ignored.

### `DELETE /me`
Deletes the account and its cart; the token stops working immediately. Tickets already placed are kept by
the branch as its sales record, and the number can register again later.

## 3. Menu (public, read-only)

The menu is chain-wide — every branch serves the same items at the same prices, so nothing here takes a branch.
Only items that are available and not archived are returned.

### `GET /branches`
```json
{ "docs": [ { "id": "old-town", "name": "Old Town", "address": "…", "phone": "…", "lat": 41.3265, "lng": 69.2375,
              "opensAt": "08:00", "closesAt": "22:00", "isOpen": true } ] }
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
One cart per customer, stored on the server, for **one branch**. Only ids and quantities are stored; names, prices
and availability are read from the live menu every time, and any price the client sends is ignored.

`GET /cart`, `PUT /cart` and `DELETE /cart` all return:
```json
{
  "branchId": "old-town",
  "lines": [ { "menuItemId": "flat-white", "name": "Flat White", "price": 4.75, "qty": 2, "lineTotal": 9.5, "imageUrl": "…" } ],
  "total": 9.5,
  "removed": [ { "menuItemId": "cold-brew", "name": "Cold Brew", "reason": "unavailable" } ]
}
```
`removed` lists lines that can no longer be sold (`unavailable`: switched off or archived; `not_found`: gone).
They are left out of `lines` and `total`, but stay in the stored cart, so an item that returns to the menu returns to the cart.

`PUT /cart` replaces the whole cart:
```json
{ "branchId": "old-town", "lines": [ { "menuItemId": "flat-white", "qty": 2 } ] }
```
`qty` is a whole number 1–99, at most 50 different items, repeated ids are merged, an unknown id or branch is `400`.
An empty `lines` list empties the cart.

### `POST /orders`
```json
{ "note": "Oat milk please" }
```
Turns the cart into a ticket at the cart's branch (channel `app`). The branch receives it in its order queue, and
loyalty points are earned at that branch when the order is completed. Returns `201`:
```json
{ "id": "1271", "branchId": "old-town", "branchName": "Old Town", "status": "new",
  "lines": [ { "menuItemId": "flat-white", "name": "Flat White", "qty": 2, "price": 4.75, "lineTotal": 9.5 } ],
  "total": 9.5, "note": "Oat milk please", "placedAt": "…", "readyAt": null, "completedAt": null }
```
`note` is optional, up to 300 characters. The cart is emptied on success. Failures:

| Status | `code` | When |
| --- | --- | --- |
| 400 | `CART_EMPTY` | nothing in the cart |
| 409 | `CART_CHANGED` | an item became unavailable (response includes `cart`), or the cart was edited at the same moment. Show the cart and let the customer decide — the order is never placed without an item they asked for |
| 409 | `BRANCH_CLOSED` | the branch is switched to closed |
| 409 | `BRANCH_UNAVAILABLE` | the branch was archived |

Pressing the button twice cannot create two tickets: exactly one request takes the cart, the others get `CART_CHANGED`/`CART_EMPTY`.

### `GET /orders?status=&page=&limit=`
The customer's own tickets across all branches, newest first, paginated like the menu. `status` is `new`, `ready`, `completed` or `cancelled`.

### `GET /orders/:id`
One ticket, same shape. `404` for a ticket that is not theirs. Poll this to follow `new → ready → completed` (or `cancelled`).

## Going live

- **SMS gateway.** Only a development provider is built in: it prints the code to the server console, and it is *refused* when `NODE_ENV=production`
  (the request endpoint answers `503`, so real codes can never land in a log). Add a provider — one `send(phone, text)` method — in
  `server/src/lib/sms.ts` and select it with `SMS_PROVIDER`.
- **Behind a proxy or load balancer**, set `app.set('trust proxy', …)`; otherwise the per-IP limit sees the proxy's address for everyone.
  The per-IP counters are in process memory (per instance, reset on restart); the per-phone limits are in the database.
- **Prices** are whatever the menu says at the moment of the order; a ticket keeps a snapshot, so later price changes never alter it.


-------------------------------------------

## Mobile Design

Use the claude_design MCP (https://api.anthropic.com/v1/design/mcp, auth via /design-login) to import this project:
https://claude.ai/design/p/a09f3402-9e22-415f-be35-1fb9367c0e51?file=CoffeeApp.dc.html

Focus on these files (the whole project is readable):
- `CoffeeApp.dc.html`

Also read these files the selection imports:
- `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/_ds_bundle.js`
- `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/styles.css`
- `image-slot.js`
- `ios-frame.jsx`
- `support.js`

Implement: `CoffeeApp.dc.html`