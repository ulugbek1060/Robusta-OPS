# Mobile app: choose the branch in the cart

**Date:** 2026-09-23 · **New:** `PUT /cart/branch` · **Changed:** `PUT /cart`, the cart response, `POST /orders`

The customer now picks the branch that prepares the order **on the cart screen**, not before browsing. Items can be
added with no branch chosen. The branch is chosen (or changed) with one call, and an order can't be placed until
one is chosen.

Base path: `/api/app`. Dev base URLs and setup are in [`mobile-api-testing.md`](mobile-api-testing.md). The
full reference is [`mobile-api.md`](mobile-api.md).

## Summary of changes

| What | Before | Now |
| --- | --- | --- |
| `PUT /cart` | `branchId` required | `branchId` optional. If left out, the branch already chosen is kept |
| Choosing the branch | Only by resending the whole cart with `branchId` | **New** `PUT /cart/branch` `{ "branchId" }`. The items stay as they are |
| Cart response | `branchId` | `branchId` **plus** `branch` (name, address, hours, `isOpen`), or `null` when none is chosen |
| `POST /orders` with no branch | – | `400 BRANCH_REQUIRED` |
| Unknown branch | `400` without a code | `400 BRANCH_NOT_FOUND` |

Old clients keep working: `PUT /cart` with `branchId` still sets the branch.

## Cart screen flow

```mermaid
sequenceDiagram
    participant App
    participant API
    App->>API: PUT /cart {lines}
    API-->>App: cart (branch: null)
    App->>API: GET /branches
    API-->>App: branches (name, address, hours, isOpen)
    Note over App: User picks a branch in the cart
    App->>API: PUT /cart/branch {branchId}
    API-->>App: cart (branch: {...})
    App->>API: POST /orders
    API-->>App: 201 order (branchId, branchName)
```

1. Adding items works exactly as before, just without `branchId`.
2. On the cart screen, show a **"Prepared at"** picker filled from `GET /branches`.
    - If `cart.branch` is set, show it as selected.
    - If `cart.branch` is `null`, show "Choose a branch" and disable the order button.
    - If there is only one branch (currently `mill-lane`), the app can call `PUT /cart/branch` for it automatically.
3. When the user picks a branch, call `PUT /cart/branch` and redraw from the returned cart.
4. When `branch.isOpen` is `false`, show the branch as closed with its hours and disable ordering.
5. Place the order with `POST /orders`. The ticket goes to the chosen branch's queue, and the response carries
   `branchId` and `branchName` for the confirmation screen.

The server remembers the branch with the cart. It survives app restarts and moves with the cart when a guest
signs up. After an order is placed the cart is emptied, and the next order chooses again. Emptying the cart
(`DELETE /cart`, or `PUT /cart` with no lines) also clears the branch.

## API

### `GET /branches` (no token)

The list for the picker. Only active branches are returned.

```json
{
  "docs": [
    { "id": "mill-lane", "name": "Mill Lane", "address": "14 Mill Lane, Riverside", "phone": "+998 71 200 10 14",
      "lat": 41.31128, "lng": 69.27968, "opensAt": "07:00", "closesAt": "21:00", "isOpen": true }
  ]
}
```

`lat`/`lng` can be used to sort by distance or show a map. `isOpen` is set by staff and is what ordering checks.
`opensAt`/`closesAt` are for display only.

### `PUT /cart` — items (branch optional)

```bash
curl -s -X PUT $API/cart -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"lines":[{"menuItemId":"espresso","qty":1}]}'
```

```json
{
  "branchId": null,
  "branch": null,
  "lines": [ { "menuItemId": "espresso", "name": "Espresso", "price": 3, "qty": 1, "lineTotal": 3, "imageUrl": "" } ],
  "total": 3,
  "removed": []
}
```

### `PUT /cart/branch` — choose or change the branch

Token: guest, or a signed-in customer with a complete profile.

```bash
curl -s -X PUT $API/cart/branch -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"branchId":"mill-lane"}'
```

`200`, the whole cart:

```json
{
  "branchId": "mill-lane",
  "branch": { "id": "mill-lane", "name": "Mill Lane", "address": "14 Mill Lane, Riverside",
              "opensAt": "07:00", "closesAt": "21:00", "isOpen": true },
  "lines": [ { "menuItemId": "espresso", "name": "Espresso", "price": 3, "qty": 1, "lineTotal": 3, "imageUrl": "" } ],
  "total": 3,
  "removed": []
}
```

| Status | Body | When | App |
| --- | --- | --- | --- |
| 400 | `{ "error": "Choose a branch that exists.", "code": "BRANCH_NOT_FOUND" }` | Unknown or archived branch id | Reload `GET /branches` and ask again |
| 400 | `{ "error": "Your cart is empty.", "code": "CART_EMPTY" }` | The cart has no items | Choose the branch after adding an item |
| 401 / 403 | `Not authenticated` / `PROFILE_INCOMPLETE` | Same as every other cart call | As elsewhere |

A **closed** branch can be chosen: the response has `branch.isOpen: false`. This lets the user see why they can't
order yet. Ordering there fails with `409 BRANCH_CLOSED`.

### `GET /cart`

Same shape. `branch` is `null` when no branch is chosen, or when the chosen branch has been archived since. In that case,
ask the user to choose again.

### `POST /orders` — new error

```json
400 { "error": "Choose the branch that should prepare your order.", "code": "BRANCH_REQUIRED" }
```

On this error, open the branch picker, call `PUT /cart/branch`, then retry the order. The other branch errors are unchanged:

| Status | `code` | When |
| --- | --- | --- |
| 400 | `BRANCH_REQUIRED` | No branch chosen in the cart |
| 409 | `BRANCH_CLOSED` | The chosen branch is closed right now |
| 409 | `BRANCH_UNAVAILABLE` | The chosen branch was archived after being chosen |
| 409 | `CART_CHANGED` | The cart (items or branch) changed at the same moment as the order. Show the cart and confirm again |

## Models

```kotlin
@Serializable
data class CartBranch(
    val id: String, val name: String, val address: String,
    val opensAt: String, val closesAt: String, val isOpen: Boolean,
)

@Serializable
data class Cart(
    val branchId: String? = null,
    val branch: CartBranch? = null,   // null = not chosen yet
    val lines: List<CartLine>,
    val total: Double,
    val removed: List<RemovedLine>,
)

// PUT /cart/branch
@Serializable data class SetCartBranch(val branchId: String)
```

```swift
struct CartBranch: Decodable { let id, name, address, opensAt, closesAt: String; let isOpen: Bool }
struct Cart: Decodable {
    let branchId: String?
    let branch: CartBranch?   // nil = not chosen yet
    let lines: [CartLine]
    let total: Double
    let removed: [RemovedLine]
}
```

```dart
// canOrder: at least one line, a branch chosen, and that branch open
bool canOrder(Cart c) => c.lines.isNotEmpty && c.branch != null && c.branch!.isOpen;
```

## Try it

```bash
API=http://192.168.0.224:4100/api/app
J='content-type: application/json'
GUEST=$(curl -s -X POST $API/auth/guest | jq -r .token)
A="authorization: Bearer $GUEST"

curl -s -X PUT $API/cart -H "$A" -H "$J" -d '{"lines":[{"menuItemId":"espresso","qty":1}]}' | jq -c '{branch, total}'
curl -s -X POST $API/orders -H "$A" -H "$J" -d '{"name":"Test"}'                     # 400 BRANCH_REQUIRED
curl -s -X PUT $API/cart/branch -H "$A" -H "$J" -d '{"branchId":"old-town"}'         # 400 BRANCH_NOT_FOUND
curl -s -X PUT $API/cart/branch -H "$A" -H "$J" -d '{"branchId":"mill-lane"}' | jq -c '.branch'
curl -s -X POST $API/orders -H "$A" -H "$J" -d '{"name":"Test"}' | jq -c '{id, branchName}'   # 201
```

## Checklist

- [ ] Adding to the cart no longer sends `branchId` and works before a branch is chosen
- [ ] Cart screen shows a "Prepared at" picker from `GET /branches`, with the selected branch from `cart.branch`
- [ ] Order button is disabled while `cart.branch` is `null` or `branch.isOpen` is `false`
- [ ] Changing the branch calls `PUT /cart/branch` and redraws from the response
- [ ] `BRANCH_REQUIRED`, `BRANCH_NOT_FOUND`, `BRANCH_CLOSED` and `BRANCH_UNAVAILABLE` each lead back to the picker with a message
- [ ] Order confirmation shows `branchName` from the order response
- [ ] With a single branch, it is chosen automatically
