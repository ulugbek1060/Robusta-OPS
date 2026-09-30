# Mobile app: order status push notifications

**Date:** 2026-09-30 · **Backend status:** done and live on Firebase (project `robustauz-ecc16`).

After a customer places an order, the backend now sends a push notification at **every step**: confirmed, ready,
picked up, or cancelled. This file lists every API involved, with its request body and responses, and every
notification the app will receive.

Base URL: `/api/app` · Auth: `Authorization: Bearer <token>` (guest or customer token).

## What changed

| Item | Before | Now |
| --- | --- | --- |
| Push when staff **accept** the order | none | **"Your order is confirmed"** |
| Push when the order is **ready** | yes | unchanged |
| Push when the order is **picked up** | none | **"Enjoy your order"** |
| Push when staff **cancel an accepted** order | none | **"Your order was cancelled"** |
| Push when staff **decline** / nobody answers (**timeout**) | yes | unchanged |
| `data.cancelReason` in the push | only on declined / timeout | **on every push** (`""` when not cancelled) |
| Order and push-token APIs | — | **unchanged**: same URLs, bodies and responses as below |

The app needs no new endpoints. It must register its FCM token (section 1) and handle the new notifications
(section 2).

---

## 1. Push token APIs

The server sends a notification only to devices that registered an FCM token. The token is attached to whoever owns
the bearer token: a guest or a signed-in customer.

### 1.1 Get a bearer token first — `POST /auth/guest`

Needed only if the app has no token yet (first launch, or after logout). A signed-in customer uses the token from
`POST /auth/otp/verify` instead.

Request body: none.

Response `200`:

```json
{
  "token": "eyJhbGciOi…",
  "tokenType": "Bearer",
  "expiresIn": 2592000,
  "kind": "guest",
  "guestId": "8ea6f0e8-d40b-43da-b89b-26893f1a1811"
}
```

### 1.2 Register the device — `PUT /push/token`

**This is where the app sends its FCM token.**

Headers: `Authorization: Bearer <guest or customer token>` · `Content-Type: application/json`

Request body:

```json
{
  "deviceId": "3f0c9a52-6d1e-4c1b-9b8e-2f7a1d0c4e11",
  "token": "<FCM registration token>",
  "platform": "android"
}
```

| Field | Required | Rule |
| --- | --- | --- |
| `deviceId` | yes | A random UUID the app creates on first launch and keeps for the whole install. 8–200 characters: letters, digits, `.` `_` `:` `-`. Do not use the Android ID or anything from the hardware |
| `token` | yes | The FCM registration token from Firebase Messaging. At most 4096 characters |
| `platform` | yes | `"android"` or `"ios"` |

Responses:

| Status | Body | Meaning |
| --- | --- | --- |
| `200` | `{ "ok": true }` | Saved. Sending the same values again is harmless |
| `400` | `{ "error": "Send deviceId, token and platform (\"android\" or \"ios\")." }` | A field is missing or invalid |
| `401` | `{ "error": "Not authenticated" }` | No bearer token, or it expired. Get a new one (1.1), then register again |

**When to call it**

| Moment | Why |
| --- | --- |
| Every app start, once a bearer token exists | Keeps the token current on the server |
| Firebase reports a new token (`onNewToken`) | The old token stops working |
| Right after sign-in (`POST /auth/otp/verify`) | Attaches the device to the account |
| Right after logout or account deletion, **with the new guest token** | Logout removes the account's devices, so this device would get nothing until it registers again |

The server keeps one token per `deviceId`, and at most 10 devices per person (the oldest are dropped). If
registration fails, just try again on the next launch; do not show an error to the user.

### 1.3 Stop notifications — `DELETE /push/token`

Only needed if the app has a "notifications off" switch. Logout and account deletion already clear devices on the
server.

Headers: `Authorization: Bearer <token>` · `Content-Type: application/json`

Request body:

```json
{ "deviceId": "3f0c9a52-6d1e-4c1b-9b8e-2f7a1d0c4e11" }
```

| Status | Body | Meaning |
| --- | --- | --- |
| `200` | `{ "ok": true }` | This device gets no more pushes (also when it was not registered) |
| `400` | `{ "error": "Send the deviceId." }` | `deviceId` missing or invalid |
| `401` | `{ "error": "Not authenticated" }` | No bearer token, or it expired |

---

## 2. Notifications the app receives

Every order notification has the same shape: a `notification` block (title and body, shown by the system when the
app is in the background) and a `data` block for the app.

| Field | Value |
| --- | --- |
| `notification.title` | See the table below |
| `notification.body` | See the table below |
| `data.type` | Always `"order_status"` |
| `data.orderId` | The order id, e.g. `"1271"` |
| `data.status` | `"new"`, `"ready"`, `"completed"` or `"cancelled"` |
| `data.cancelReason` | `"declined"`, `"timeout"` or `"staff"` when cancelled, otherwise `""` |
| `data.branchId` | e.g. `"mill-lane"` |

Delivery settings:

- **Android:** high priority, channel id **`order_status`** (the app must create a channel with exactly this id),
  default sound, tag `order-<orderId>`.
- **iOS:** default sound, `apns-collapse-id` `order-<orderId>`.
- All notifications for one order share that tag, so each new step **replaces** the previous one in the
  notification tray.

### All six notifications

| # | When | `data.status` | `data.cancelReason` | Title | Body |
| --- | --- | --- | --- | --- | --- |
| 1 | Staff accept the order | `new` | `""` | Your order is confirmed | Order #1271 was accepted by Mill Lane and is being prepared. |
| 2 | Staff mark it ready | `ready` | `""` | Your order is ready | Order #1271 is ready for pickup at Mill Lane. |
| 3 | Staff hand it over | `completed` | `""` | Enjoy your order | Order #1271 has been picked up. Thanks for visiting Mill Lane! |
| 4 | Staff decline it while it is pending | `cancelled` | `declined` | Your order was declined | The café couldn't accept order #1271. Please try again. |
| 5 | Nobody answers within 2 minutes | `cancelled` | `timeout` | Your order was not accepted | The café didn't respond in time to order #1271. Please try your order again. |
| 6 | Staff cancel it after accepting | `cancelled` | `staff` | Your order was cancelled | Order #1271 was cancelled by Mill Lane. Sorry for the inconvenience. |

Full examples:

**1 — confirmed**

```json
{
  "notification": { "title": "Your order is confirmed", "body": "Order #1271 was accepted by Mill Lane and is being prepared." },
  "data": { "type": "order_status", "orderId": "1271", "status": "new", "cancelReason": "", "branchId": "mill-lane" }
}
```

**2 — ready**

```json
{
  "notification": { "title": "Your order is ready", "body": "Order #1271 is ready for pickup at Mill Lane." },
  "data": { "type": "order_status", "orderId": "1271", "status": "ready", "cancelReason": "", "branchId": "mill-lane" }
}
```

**3 — picked up**

```json
{
  "notification": { "title": "Enjoy your order", "body": "Order #1271 has been picked up. Thanks for visiting Mill Lane!" },
  "data": { "type": "order_status", "orderId": "1271", "status": "completed", "cancelReason": "", "branchId": "mill-lane" }
}
```

**4 — declined**

```json
{
  "notification": { "title": "Your order was declined", "body": "The café couldn't accept order #1271. Please try again." },
  "data": { "type": "order_status", "orderId": "1271", "status": "cancelled", "cancelReason": "declined", "branchId": "mill-lane" }
}
```

**5 — timed out**

```json
{
  "notification": { "title": "Your order was not accepted", "body": "The café didn't respond in time to order #1271. Please try your order again." },
  "data": { "type": "order_status", "orderId": "1271", "status": "cancelled", "cancelReason": "timeout", "branchId": "mill-lane" }
}
```

**6 — cancelled by staff**

```json
{
  "notification": { "title": "Your order was cancelled", "body": "Order #1271 was cancelled by Mill Lane. Sorry for the inconvenience." },
  "data": { "type": "order_status", "orderId": "1271", "status": "cancelled", "cancelReason": "staff", "branchId": "mill-lane" }
}
```

### Rules for the app

- **Show the server's title and body as they are.** Do not build your own text from `status`, so wording changes
  need no app release.
- **No push when the order is placed** (`pending`): the customer is already on the waiting screen.
- **The order of steps is not fixed.** A normal order gives 1 → 2 → 3, but staff may complete it without marking it
  ready (1 → 3), and a push can arrive late or twice. Handle each one on its own.
- **Ignore unknown values.** If `data.type` is not `order_status`, or `data.status` is a value the app does not
  know, ignore the push. The server may add statuses later.
- **App in the foreground on that order's screen:** do not show a banner; reload the order (section 3.1).
- **App in the foreground elsewhere:** show an in-app banner or local notification with the same title and body and
  tag `order-<orderId>`. Tapping it opens the order.
- **App in the background or killed:** the system shows the notification. Tapping it opens the app with the `data`
  fields as intent extras (`type`, `orderId`, …); open that order.
- **Declined (4) and timed out (5)** put the items back in the cart, so the order screen offers **Try again**
  (opens the cart). **Cancelled by staff (6)** does not restore the cart: no Try again.
- Only orders placed from the app are notified. Counter orders are not.

---

## 3. Order APIs (unchanged, for reading the status)

A push is only a hint. After any push, and whenever an order screen is open, the app loads the real state from
these endpoints.

### 3.1 One order — `GET /orders/:id`

Headers: `Authorization: Bearer <token>`. Request body: none.

Response `200`:

```json
{
  "id": "1271",
  "branchId": "mill-lane",
  "branchName": "Mill Lane",
  "status": "ready",
  "lines": [
    { "menuItemId": "flat-white", "name": "Flat White", "qty": 2, "price": 4.75, "lineTotal": 9.5 }
  ],
  "total": 9.5,
  "note": "",
  "placedAt": "2026-09-30T09:02:07.960Z",
  "acceptBy": null,
  "acceptedAt": "2026-09-30T09:02:41.120Z",
  "cancelReason": null,
  "readyAt": "2026-09-30T09:06:15.004Z",
  "completedAt": null
}
```

| Status | Body | Meaning |
| --- | --- | --- |
| `200` | The order, as above | — |
| `401` | `{ "error": "Not authenticated" }` | No bearer token, or it expired |
| `403` | `{ "error": "Complete your profile first.", "code": "PROFILE_INCOMPLETE" }` | Signed-in customer without a name yet |
| `404` | `{ "error": "Order not found" }` | Not this token's order (e.g. after signing out). Show the orders list instead |

How the fields look at each step:

| Step (push #) | `status` | `acceptBy` | `acceptedAt` | `readyAt` | `completedAt` | `cancelReason` |
| --- | --- | --- | --- | --- | --- | --- |
| Placed, waiting | `pending` | time | `null` | `null` | `null` | `null` |
| Confirmed (1) | `new` | `null` | time | `null` | `null` | `null` |
| Ready (2) | `ready` | `null` | time | time | `null` | `null` |
| Picked up (3) | `completed` | `null` | time | time or `null`* | time | `null` |
| Declined (4) | `cancelled` | `null` | `null` | `null` | `null` | `"declined"` |
| Timed out (5) | `cancelled` | `null` | `null` | `null` | `null` | `"timeout"` |
| Cancelled by staff (6) | `cancelled` | `null` | time | time or `null` | `null` | `"staff"` |

\* `null` when staff completed the order without marking it ready.

What the order screen shows for each:

| `status` | `cancelReason` | Screen |
| --- | --- | --- |
| `pending` | — | "Waiting for the café to accept your order…" with a countdown to `acceptBy` |
| `new` | — | "Confirmed — being prepared" |
| `ready` | — | "Ready for pickup at {branchName}" |
| `completed` | — | "Picked up — enjoy your order", with the time from `completedAt` |
| `cancelled` | `declined` / `timeout` | "Not accepted" and **Try again** |
| `cancelled` | `staff` or `null` | "Order cancelled", no Try again |

### 3.2 Order history — `GET /orders`

Headers: `Authorization: Bearer <token>`. Request body: none.

Query parameters (all optional):

| Parameter | Values |
| --- | --- |
| `status` | `pending`, `new`, `ready`, `completed` or `cancelled` |
| `page` | Page number, from 1 |
| `limit` | Orders per page (default 25, max 200) |

Response `200`: newest first, each order in the same shape as 3.1.

```json
{
  "docs": [ { "id": "1271", "status": "completed", "…": "same fields as GET /orders/:id" } ],
  "page": 1,
  "limit": 25,
  "totalDocs": 34,
  "totalPages": 2,
  "hasPrevPage": false,
  "hasNextPage": true
}
```

After a push arrives in the foreground, reload this list if it is on screen.

### 3.3 Place an order — `POST /orders`

Unchanged. The response is the order with `"status": "pending"` and `acceptBy` set, and no push is sent for it. See
[`mobile-order-acceptance.md`](mobile-order-acceptance.md) for the request body and errors.

---

## 4. Android notification channel

Create the channel at app start. **The id must be exactly `order_status`**, or Android 8+ puts the notifications in a
fallback channel.

| Setting | Value |
| --- | --- |
| Channel id | `order_status` (unchanged) |
| Name | `Order updates` (was "Order status") |
| Description | `Confirmed, ready for pickup, picked up or cancelled` |
| Importance | High |

Creating a channel again with the same id updates its name and description on existing installs.

On Android 13+ ask for `POST_NOTIFICATIONS`, e.g. right after the first order is placed. If the user says no, the
order screens still work by reloading from the API.

---

## 5. Testing against the local backend

Staff app: `http://localhost:5183`, seed account `+998 90 111 22 01` / `parol123`.

1. Launch the app. Check that `PUT /push/token` returns `200`.
2. Place an order, then in the staff app:
   - **Accept** → notification 1, "Your order is confirmed"
   - **Mark ready** → notification 2 (replaces 1 in the tray)
   - **Complete** → notification 3
3. New order, **Accept**, then **Cancel** → notification 6 (no Try again).
4. New order, **Cancel** while it is pending → notification 4 (Try again opens the restored cart).
5. New order, do nothing for 2 minutes → notification 5.
6. Repeat with the app in the foreground on that order (no banner, the screen updates), in the foreground elsewhere
   (banner, tap opens the order), and in the background or killed (system notification, tap opens the order).

When the backend runs with `PUSH_PROVIDER=console`, it prints each push instead of sending it:

```
[push:dev] to 1 device(s): Your order is confirmed — Order #1158 was accepted by Mill Lane and is being prepared.
  { type: 'order_status', orderId: '1158', status: 'new', cancelReason: '', branchId: 'mill-lane' }
```

`to 0 device(s)` means the app did not register its token.

## Done when

- [ ] The app calls `PUT /push/token` on start, on token refresh, after sign-in, and after logout with the new guest token
- [ ] All six notifications appear with the server's title and body, and each replaces the previous one for that order
- [ ] Foreground on that order: no banner, the screen updates. Foreground elsewhere: banner. Background: system notification
- [ ] Tapping any of them opens that order
- [ ] The order screen has a state for every `status` and `cancelReason` in section 3.1
- [ ] Channel id is still `order_status`, renamed to "Order updates"
- [ ] Order screens still reload from `GET /orders/:id`, so they are correct even if a push never arrives
