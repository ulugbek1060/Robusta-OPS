# Mobile app: waiting for the café to accept an order

**Date:** 2026-09-28 · **Affects:** `POST /orders`, `GET /orders/:id`, `GET /orders`, the cart, push notifications
**Backend status:** done and running. This file describes what the app has to build.

## What changed

Tapping **Place order** no longer puts the order straight into the café's queue. The order is **offered** to the
branch. Staff see it as an alert with a sound, and have **2 minutes** to press **Accept order** or **Cancel order**.

| What happens at the café | Order status | What the app shows |
| --- | --- | --- |
| Nobody has answered yet | `pending` | "Waiting for the café to accept your order…" and a countdown |
| Staff press **Accept order** | `new` | The normal tracking screen (`new → ready → completed`) |
| Staff press **Cancel order** | `cancelled`, `cancelReason: "declined"` | "The café couldn't accept your order." and **Try again** |
| Nobody answers in 2 minutes | `cancelled`, `cancelReason: "timeout"` | "The café didn't respond in time. Please try your order again." and **Try again** |

If the order is declined or times out, the backend **puts its items back in the cart** (same branch). **Try again**
just opens the cart. The customer checks it and taps Place order again.

## API changes

Base path and auth are unchanged. See [`mobile-api.md`](mobile-api.md).

### `POST /orders`

Same request, same errors. The response has `status: "pending"` and three new fields:

```json
{
  "id": "1271", "branchId": "mill-lane", "branchName": "Mill Lane",
  "status": "pending",
  "acceptBy": "2026-09-28T18:04:07.960Z",
  "acceptedAt": null,
  "cancelReason": null,
  "lines": [ { "menuItemId": "flat-white", "name": "Flat White", "qty": 2, "price": 4.75, "lineTotal": 9.5 } ],
  "total": 9.5, "note": "", "placedAt": "2026-09-28T18:02:07.960Z", "readyAt": null, "completedAt": null
}
```

The cart is emptied on success, as before.

### New fields on every order (`POST /orders`, `GET /orders`, `GET /orders/:id`)

| Field | Type | Meaning |
| --- | --- | --- |
| `status` | string | Can now also be **`pending`**: `pending → new → ready → completed`, or `cancelled` at any point |
| `acceptBy` | ISO time or `null` | While `pending`: when the café's 2 minutes run out. `null` in every other status |
| `acceptedAt` | ISO time or `null` | When staff accepted the order |
| `cancelReason` | `"declined"`, `"timeout"`, `"staff"` or `null` | Why a `cancelled` order was cancelled. `staff` means it was accepted first and cancelled later |

`GET /orders?status=pending` works as a filter too.

A `pending` order whose `acceptBy` has passed is always returned as `cancelled` + `timeout`, even if the server's
clean-up (every 10 s) has not run yet. So the app never needs to decide on its own that an order expired.

### Push notification when an order is declined or times out

It is sent on the same channel and in the same shape as the "ready" push
([`mobile-push-notifications.md`](mobile-push-notifications.md)), with the same tag `order-<id>`. It **replaces**
any earlier notification for that order.

| Field | Declined | Timed out |
| --- | --- | --- |
| `notification.title` | `Your order was declined` | `Your order was not accepted` |
| `notification.body` | `The café couldn't accept order #1271. Please try again.` | `The café didn't respond in time to order #1271. Please try your order again.` |
| `data.type` | `order_status` | `order_status` |
| `data.status` | `cancelled` | `cancelled` |
| `data.cancelReason` | `declined` | `timeout` |
| `data.orderId`, `data.branchId` | as usual | as usual |

Since 2026-09-30 accepting an order also sends a push ("Your order is confirmed"), and so do pickup and a staff
cancel. See [`mobile-order-status-push.md`](mobile-order-status-push.md).

## What to build

### 1. After Place order: the waiting screen

Open it straight from the `201` response of `POST /orders`, when `status == "pending"`.

- Title: **"Waiting for the café to accept your order…"**
- Show the order number, branch name, items and total, as the order screen already does.
- Show a **countdown** to `acceptBy` ("1:42"), as a ring or progress bar that empties over 2 minutes.
  - Compute it from `acceptBy`, not from when the screen opened, so leaving and coming back keeps the right time.
  - The phone's clock can be a little off from the server's. Treat the countdown as a display only. The
    status from the server decides what happens.
- **Poll `GET /orders/:id` every 5 seconds** while this screen is open. Stop polling when the screen is closed,
  and once the status is no longer `pending`.
- When the countdown reaches 0, keep showing "Still waiting…" and poll once more. The server answers `cancelled`
  + `timeout` within a few seconds.
- Back or close must not cancel the order. The customer can leave the screen; the order keeps waiting, and the
  orders list shows it as pending.

### 2. Result: accepted

`status` becomes `new` (or has already moved on to `ready`). Replace the waiting screen with the normal
order-tracking screen. Optional: a short "Accepted!" confirmation.

### 3. Result: declined or timed out

`status == "cancelled"` and `cancelReason` is `declined` or `timeout`. Show a result screen:

- `declined`: **"The café couldn't accept your order."**
- `timeout`: **"The café didn't respond in time. Please try your order again."**
- Primary button **Try again**: go to the cart screen and reload it (`GET /cart`). The items and branch are
  already back in it.
- Secondary button **Back to menu**.
- If the cart comes back empty (the customer started a new cart in the meantime; that cart is kept), **Try again**
  opens the menu instead.

Any other `cancelled` (`cancelReason: "staff"`, or `null` on old orders) keeps the existing "Order cancelled" screen.

### 4. Orders list and order details

- Add the `pending` status label: **"Waiting for café"**, with the same countdown in small text if there is room.
- `cancelled` + `declined` / `timeout`: show "Not accepted", with a **Try again** action that works as in step 3.
- A pending order in the list still polls through the details screen only. The list itself does not need to
  poll faster than it does now.

### 5. Push handling

- Handle `data.cancelReason` in the existing `order_status` handler:
  - **Foreground, on that order's screen:** do not show the notification. Refresh the order (the result
    screen appears).
  - **Foreground, elsewhere:** show an in-app banner with the body text. Tapping it opens the order.
  - **Background or killed:** the system shows it. Tapping it opens the order, which shows the result screen.
- Pushes can be late or lost, so the waiting screen must not depend on them. Polling is what moves the screen along.

### 6. Placing another order while one is pending

This is allowed; the backend does not block it. The cart is emptied when an order is placed, so the customer
builds a new cart as usual.

## Edge cases

| Case | What the app does |
| --- | --- |
| App killed while waiting, reopened later | Opening the order shows its current status. Whatever happened in the meantime is already decided on the server |
| No network while waiting | Keep the countdown running, show "Reconnecting…", and retry the poll. When it comes back the status decides |
| Staff accept a second before the timeout | The order is `new`. The server decides who was first; the app just shows the status |
| Countdown shows 0:00 but the status is still `pending` | Keep polling. It flips to `cancelled` + `timeout` within ~10 s. Never show "timed out" before the server does |
| `POST /orders` itself fails | Unchanged: the existing error handling for `CART_EMPTY`, `BRANCH_CLOSED`, etc. |
| Guest user | Same flow. Guest orders use the same statuses, and the guest's cart is restored the same way |

## Testing it (local backend)

Staff side: sign in to the staff app at `http://localhost:5183` (seed account `+998 90 111 22 01` / `parol123`).
The alert grid appears on any tab as soon as an app order is pending.

```bash
API=http://localhost:4100/api/app
G=$(curl -s -X POST $API/auth/guest | jq -r .token)
curl -s -X PUT $API/cart -H "authorization: Bearer $G" -H 'content-type: application/json' \
  -d '{"lines":[{"menuItemId":"espresso","qty":2}]}'
curl -s -X PUT $API/cart/branch -H "authorization: Bearer $G" -H 'content-type: application/json' \
  -d '{"branchId":"mill-lane"}'
ID=$(curl -s -X POST $API/orders -H "authorization: Bearer $G" -H 'content-type: application/json' \
  -d '{"name":"Test"}' | jq -r .id)

# Poll — then press Accept order / Cancel order in the staff app, or wait 2 minutes
curl -s $API/orders/$ID -H "authorization: Bearer $G" | jq '{status, acceptBy, cancelReason}'
# After a decline or timeout the items are back:
curl -s $API/cart -H "authorization: Bearer $G" | jq '.lines'
```

Check all three endings: **accepted**, **declined** and **timed out** (leave the staff alert alone for 2 minutes).

## Done when

- Place order leads to the waiting screen with a countdown, and it reacts to all three endings without the
  user doing anything.
- Try again after a decline or timeout opens a cart that already has the items and branch.
- The declined and timed-out pushes open the right order. In the foreground on that order they do not show twice.
- The orders list shows `pending` ("Waiting for café") and "Not accepted" correctly.
- Leaving and coming back to the waiting screen keeps the right countdown and result.
