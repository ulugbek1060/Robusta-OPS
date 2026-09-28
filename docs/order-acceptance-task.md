# Task — Staff accept or decline app orders (with a 2-minute timeout)

**Date:** 2026-09-28 · **Status:** implemented (mobile screens: [`mobile-order-acceptance.md`](mobile-order-acceptance.md)) · **Affects:** staff web app (Live orders), `/api/admin/orders`, `/api/app/orders`, `Order` model

## Goal

When a customer taps **Place order** in the mobile app, the order does not go straight into the queue.
The branch's Live orders page shows an **alert with a sound** and two buttons:

- **Accept order**: the order is accepted and joins the queue as a normal `new` ticket.
- **Cancel order**: the order is declined. It never reaches the queue.

If nobody presses either button within **2 minutes**, the order is **not accepted**. It expires on its
own, and the customer is shown a message asking them to **try the order again**.

Only mobile-app orders (`channel: 'app'`) need this. Orders rung up at the counter by staff skip it and
start as `new`, as they do today.

## Current behaviour (for reference)

- `POST /api/app/orders` (`server/src/controllers/appOrders.controller.ts`) creates the ticket with
  `status: 'new'` and calls `publishOrder()`, which pushes it to the Live orders board over SSE
  (`/api/admin/orders/stream`, `server/src/lib/orderEvents.ts`).
- The board (`client/src/pages/admin/AdminLiveOrders.tsx`) plays `playNewOrderChime()`
  (`client/src/lib/chime.ts`) once and shows the ticket in the "New" column.
- Statuses: `new → ready → completed`, or `cancelled` (`server/src/models/Order.ts`).

## 1. Data model: `server/src/models/Order.ts`

- Add a status **`pending`** that comes before `new`:
  `ORDER_STATUSES = ['pending', 'new', 'ready', 'completed', 'cancelled']`.
- Add the fields:
  - `acceptBy: Date`: `placedAt + 2 min`. Set only on `pending` tickets.
  - `acceptedAt: Date`
  - `cancelReason: 'declined' | 'timeout' | 'staff'`: why the ticket was cancelled. `'staff'` is the
    existing cancel button on an already-accepted ticket.
- Put the 2 minutes in one constant, `ORDER_ACCEPT_WINDOW_MS = 2 * 60 * 1000`, in `server/src/config/orders.ts`.

## 2. Backend

### Placing an order: `POST /api/app/orders`

- Create app tickets with `status: 'pending'` and `acceptBy`, and publish them to the board as today.
- The response is unchanged apart from `status: 'pending'` and the new `acceptBy`.

### Accept and decline: `PATCH /api/admin/orders/:id/status`

Reuse the existing status endpoint (`updateOrderStatus` in `orders.controller.ts`):

- **Accept:** `{ "status": "new" }` on a `pending` ticket. Sets `acceptedAt` and clears `acceptBy`.
- **Decline:** `{ "status": "cancelled" }` on a `pending` ticket. Sets `cancelReason: 'declined'`.
- Update `checkTransition`:
  - `pending` can only go to `new` or `cancelled`. `pending → ready` is refused, because staff must accept first.
  - Nothing can go back to `pending`.
  - If the ticket has **already expired** (`status` is `cancelled` with reason `timeout`, or `acceptBy` is in
    the past), return **409** with `{ "error": "This order timed out and was not accepted.", "code": "ORDER_EXPIRED" }`.
    The alert then closes and shows that message. This covers a barista who presses Accept one second too late.
- Do the pending check and the update as **one atomic update**:
  `findOneAndUpdate({ id, branchId, status: 'pending', acceptBy: { $gt: now } }, …)`.
  This way two screens (or a screen racing the timeout) cannot both win.
- Call `publishOrder()` after each change so every open board closes the alert.

### Timeout: new file `server/src/lib/orderExpiry.ts`

The server decides the timeout, not the browser. It must still happen when no board is open or the tab is closed.

- Every 10 s, run
  `updateMany({ status: 'pending', acceptBy: { $lte: now } }, { status: 'cancelled', cancelReason: 'timeout' })`.
  Then `publishOrder()` each expired ticket, so any open alert closes.
- Start the sweep in `server/src/index.ts` after the database connects.
- Because it reads `acceptBy` from the database, a server restart does not lose pending timeouts.
- When reading, treat a `pending` ticket whose `acceptBy` has passed as expired, even if the sweep has not
  run yet. This applies in `GET /api/app/orders/:id` and in the accept/decline guard above.

### Cart after a decline or timeout

So that "retry" is a single tap, **put the order's lines back in the customer's cart**. Use the same branch,
and do it only if their cart is empty now; the same "new cart wins" rule as the error path in `placeOrder`.
Put this in one helper, used by both decline and timeout.

### Customer side: `/api/app/orders`

- `orderView` also returns `acceptBy` and `cancelReason`.
- Push notification: reuse `server/src/lib/push.ts` and add `notifyOrderRejected(order)`. Send it on both
  `declined` and `timeout`. Do not send one for `pending → new`; the "ready" push that already exists is enough.

## 3. Staff web app: Live orders

### The alert grid

Every pending order gets its **own alert card**. All the cards are shown together in a **grid** in one
full-screen overlay on top of the board, so staff can see and accept several orders at once. It is never
one alert at a time.

**When it opens.** The overlay opens as soon as there is at least one `pending` ticket. That can be one
that arrives over the SSE stream, or one already waiting when the page loads. The overlay closes when the
last card is gone.

**One card per order.** Each card shows:

- the ticket number, customer name, and phone (if given)
- the items and quantities, the note, and the total
- a **countdown** to `acceptBy` (for example "1:42 left to accept"). Base it on the server's `acceptBy`,
  not on when the card appeared, so a reload does not reset it. Under 30 s the card border and countdown
  turn red.
- two buttons: **Cancel order** (secondary / danger) and **Accept order** (primary)

**Grid layout: 20 cards per page.**

- The overlay shows at most **20 alert cards per page**. On a wide screen that is a 5 × 4 grid.
  - Use `grid-template-columns: repeat(auto-fill, minmax(220px, 1fr))`, so the grid drops to fewer
    columns on a tablet or narrow screen: 4, then 3, then 2, then 1.
  - Keep the 20-per-page limit whatever the column count. On a small screen the page scrolls inside the
    overlay.
- Cards are sorted by `acceptBy`, so the one closest to expiring is always first (top-left).
- **More than 20 pending:** show page buttons under the grid ("1 2 3", "Next →") and a count in the header
  ("27 orders waiting · page 1 of 2").
  - A page badge shows how many orders on that page are under 30 s ("page 2 · 3 urgent"), so an
    expiring order on page 2 is not missed.
- **When a card is accepted, cancelled, or expires**, only that card is removed. The next card
  (from the next page, if there is one) moves up to fill the gap.
  - Cards do not shuffle while staff are working: new orders go into their sorted place, and the card
    under the pointer never jumps.

**Accepting multiple orders**

- Each card is accepted separately with its own **Accept order** button. Staff can press Accept on several
  cards one after another without waiting. Each button shows its own spinner while its request runs.
- **Accept all on this page** button in the header, with a confirmation inside the overlay
  ("Accept 20 orders?"). It accepts every card on the current page, up to 20, and nothing on the
  other pages.
  - It sends the accepts one by one.
  - A card that fails (for example 409 because it expired) stays in the grid with its error shown
    on the card. All the others are removed.
  - Flash "18 accepted, 2 expired".
- There is deliberately **no "Cancel all"**, because declining is the costly mistake.

**Sound**

- Play the chime when the first card appears and **repeat it every ~5 s** while **any** card is in the
  grid. Add `startPendingAlarm()` / `stopPendingAlarm()` to `client/src/lib/chime.ts`.
- A new card arriving restarts the alarm once. It never plays one sound per card, so 10 orders do not
  mean 10 overlapping chimes.
- Keep the rules that already exist: mute respects the Sound toggle, and the page shows "Enable sound"
  while the browser blocks audio.

**Actions on a single card**

- **Accept order:** `PATCH …/status { status: 'new' }`. The card leaves the grid and the ticket appears in
  the New column. Flash "#1042 accepted".
- **Cancel order:** the card flips to a confirmation ("Decline this order? The customer will be told." —
  **Back** / **Decline**). This happens inside the card, **not** with `window.confirm`. On **Decline**, send
  `PATCH …/status { status: 'cancelled' }` and flash "#1042 declined".
- **Timeout:** when a card's countdown reaches 0, or an SSE update says `cancelReason: 'timeout'`, remove
  that card and flash "#1042 expired: not accepted in 2 minutes".
- On **409 `ORDER_EXPIRED`**, remove the card and show the same "expired" message.
- If another screen of the same branch accepts or declines an order, the SSE update removes that card here too.

`pending` tickets are **not** shown in the New / Ready columns. They exist only in the alert grid.

## 4. Mobile app (for the app team: add to `docs/mobile-api.md`)

- After `POST /orders` returns `status: 'pending'`, show a waiting screen: "Waiting for the café to accept
  your order…" with a countdown to `acceptBy`. Poll `GET /orders/:id` every 5 s.
- `status: 'new'`: accepted. Show the normal tracking screen.
- `status: 'cancelled'` + `cancelReason: 'declined'`: "The café couldn't accept your order." with a **Try again** button.
- `status: 'cancelled'` + `cancelReason: 'timeout'`: "The café didn't respond in time. Please try your order
  again." with a **Try again** button. The cart has already been restored, so Try again opens the cart.
- The push notification from section 2 shows the same text when the app is in the background.

## 5. Edge cases

| Case | Expected |
|---|---|
| Accept pressed after the 2 minutes (or just as the sweep runs) | 409 `ORDER_EXPIRED`; the alert shows "expired"; the ticket stays cancelled |
| Two staff screens press Accept / Cancel at the same time | The first wins, and the second gets the new state via SSE (a 400 "cannot go from …" is fine) |
| No board open at all | The order still expires after 2 min, and the customer gets the timeout message |
| Server restarts while an order is pending | The sweep picks it up from `acceptBy` after the restart |
| Sound is blocked or muted | The alert still shows; only the audio is missing |
| Branch closes while an order is pending | No special handling; staff accept or decline it |
| Guest rate limit (5/hour) | Declined or expired orders still count, as they do now |
| 10+ orders placed in the same second | All 10 get a ticket number and show as 10 cards in the alert grid. Today `insertTicket` retries a clashing number only 5 times, so a burst can fail some orders with "Could not allocate a ticket number". Fix it as part of this task: use an atomic counter (`findOneAndUpdate` on a `counters` document with `$inc`) instead of `countDocuments() + 1` |
| 10 orders expire together | The sweep's single `updateMany` cancels them all, and each is published so its card disappears |

## Done when

- A mobile order shows on the staff Live orders page as an alert card with a repeating sound and a
  countdown, with **Accept order** and **Cancel order** buttons.
- Several pending orders show together as a grid of alert cards, 20 per page, most urgent first. Each card
  can be accepted on its own, and **Accept all on this page** accepts up to 20 at once.
- Accept moves it to the New column. Cancel removes it, and the customer sees "declined" with Try again.
- Pressing nothing for 2 minutes cancels it with `cancelReason: 'timeout'`. The alert closes, and the
  customer sees the "please try again" message with their cart restored.
- Accept or Cancel after the timeout returns 409 `ORDER_EXPIRED` and does not accept the order.
- Counter orders are unchanged (no alert, status `new`).
- `npm run typecheck` passes, and `docs/mobile-api.md` / `docs/mobile-api-testing.md` describe `pending`,
  `acceptBy`, `cancelReason` and the new push.
