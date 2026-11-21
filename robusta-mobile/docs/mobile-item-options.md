# Mobile app: drink sizes, options, per-drink notes and "usual" orders

**Date:** 2026-11-13 · **New:** item `sizes` and `optionGroups`, line `sizeId` / `options` / `note`, `GET/PUT/DELETE /me/usuals`
**Changed:** `GET /menu`, `GET /menu/:id`, `PUT /cart`, the cart response, `POST /orders`, `GET /orders`, `GET /orders/:id`
**Backend status:** **sizes are built** (2026-11-14, see [Sizes: what is built](#sizes-what-is-built)); option groups,
per-line notes and `/me/usuals` are not built yet. This file is the spec for the backend. The app already sends and reads these fields
and keeps working against the current backend (see [How the app behaves until this ships](#how-the-app-behaves-until-this-ships)).

The product page (design: `docs/ui/photo_2026-11-13_22-38-01.jpg`) lets the customer choose, per drink:

- a **size** (M / L, with its volume and its own price);
- **options** in groups, such as sugar level (None / Less / Regular / More), each optionally costing extra;
- a **note for the barista** that belongs to that drink, not to the whole order;
- **"Save as my usual"**: remember these choices so the drink can be ordered again with one tap.

Base path: `/api/app`. Full reference: [`mobile-api.md`](mobile-api.md).

## Summary of changes

| What | Now | After this change |
| --- | --- | --- |
| Menu item | one `price` | `price` (the default size's price) **plus** `sizes` and `optionGroups` |
| Cart line | `{ menuItemId, qty }` | `{ menuItemId, qty, sizeId?, options?, note? }` |
| Same drink twice | merged by `menuItemId` | merged only when size, options **and** note are all equal; otherwise two lines |
| Line identity | `menuItemId` | new `lineId` in responses |
| Line price | menu price | price of the chosen size + option extras, worked out by the server |
| Note | one per order (`POST /orders { note }`) | still one per order, **plus** one per line |
| Usuals | – | new `GET/PUT/DELETE /me/usuals` (signed-in customers) |

Old clients keep working: a line with only `menuItemId` and `qty` gets the default size and default options, as today.

## 1. Menu item

`GET /menu` and `GET /menu/:id` return two new fields on every item. Both are `[]` when the item has none
(pastries, food), and the app then hides those sections.

```json
{
  "id": "raspberry-tea",
  "name": "Malinali choy",
  "category": "Tea",
  "price": 25000,
  "prepMinutes": 5,
  "imageUrl": "/uploads/raspberry-tea.jpg",
  "sizes": [
    { "id": "m", "label": "M", "volumeMl": 350, "price": 25000, "default": true },
    { "id": "l", "label": "L", "volumeMl": 450, "price": 30000 }
  ],
  "optionGroups": [
    {
      "id": "sugar",
      "name": "Shakar",
      "type": "single",
      "required": true,
      "options": [
        { "id": "none", "name": "Shakarsiz", "priceDelta": 0 },
        { "id": "less", "name": "Kam", "priceDelta": 0 },
        { "id": "regular", "name": "Oddiy", "priceDelta": 0, "default": true },
        { "id": "more", "name": "Ko'p", "priceDelta": 0 }
      ]
    },
    {
      "id": "milk",
      "name": "Sut",
      "type": "single",
      "required": false,
      "options": [
        { "id": "oat", "name": "Suli suti", "priceDelta": 5000 },
        { "id": "almond", "name": "Bodom suti", "priceDelta": 6000 }
      ]
    },
    {
      "id": "extras",
      "name": "Qo'shimchalar",
      "type": "multi",
      "required": false,
      "max": 3,
      "options": [
        { "id": "extra-shot", "name": "Qo'shimcha shot", "priceDelta": 6000 },
        { "id": "syrup-vanilla", "name": "Vanil siropi", "priceDelta": 4000 }
      ]
    }
  ]
}
```

| Field | Rule |
| --- | --- |
| `price` | Price of the **default** size (or the only price when `sizes` is `[]`). Lists keep showing this. |
| `sizes[].id` | Stable across renames. Unique within the item. |
| `sizes[].label` | Short label for the toggle: `S`, `M`, `L`. Not translated. |
| `sizes[].volumeMl` | Optional, shown as "M · 350 ml". |
| `sizes[].price` | The **full** price of that size, not a difference. |
| `sizes[].default` | Exactly one size is the default when `sizes` is not empty. |
| `optionGroups[].type` | `single` (pick at most one; exactly one if `required`) or `multi` (pick 0..`max`). |
| `optionGroups[].required` | `single` + `required`: one option must be chosen; the `default` option is preselected. |
| `optionGroups[].name`, `options[].name` | **Translated by the server** from `Accept-Language`, like the rest of the menu. |
| `options[].priceDelta` | Added to the size price, per unit. `0` for free options such as sugar. |
| `options[].default` | Optional. Preselected option of a group. |

Owner side (CRM menu editor): sizes and option groups are edited per item. Option groups that many items share
(sugar, milk) should be reusable templates in the CRM, attached to items; the API above only shows the result.

## 2. Cart

### `PUT /cart`

Each line may now carry a size, options and a note:

```json
{
  "lines": [
    {
      "menuItemId": "raspberry-tea",
      "qty": 1,
      "sizeId": "m",
      "options": { "sugar": ["less"] },
      "note": "Not too hot please"
    },
    {
      "menuItemId": "raspberry-tea",
      "qty": 2,
      "sizeId": "l",
      "options": { "sugar": ["regular"] }
    }
  ]
}
```

| Field | Rule | Error |
| --- | --- | --- |
| `sizeId` | Optional. Must be one of the item's `sizes[].id`. Left out: the default size. Ignored for items without sizes. | `400 INVALID_SIZE` |
| `options` | Optional. Object of `groupId → [optionId, …]`. Left out groups get their default (if any). | `400 INVALID_OPTION` |
| | `single` groups take at most one id; `required` ones exactly one (after defaults). `multi` groups at most `max`. | `400 INVALID_OPTION` |
| `note` | Optional, trimmed, up to 140 characters. Empty string = no note. | `400 NOTE_TOO_LONG` |

**Merging:** two lines are merged (their `qty` added) only when `menuItemId`, the resolved `sizeId`, the resolved
`options` (order inside a group does not matter) **and** `note` are all equal. Otherwise they stay separate lines.
The 99-per-line and 50-lines limits stay.

Errors carry the offending line's index: `{ "error": "…", "code": "INVALID_OPTION", "lineIndex": 1 }`.

### Cart response

`GET /cart`, `PUT /cart`, `PUT /cart/branch`, `DELETE /cart`. Each line gains:

```json
{
  "lineId": "c3f1…",
  "menuItemId": "raspberry-tea",
  "name": "Malinali choy",
  "qty": 1,
  "sizeId": "m",
  "size": { "id": "m", "label": "M", "volumeMl": 350 },
  "options": [
    { "groupId": "sugar", "groupName": "Shakar", "optionId": "less", "name": "Kam", "priceDelta": 0 }
  ],
  "note": "Not too hot please",
  "price": 25000,
  "lineTotal": 25000,
  "imageUrl": "/uploads/raspberry-tea.jpg"
}
```

- `lineId` is stable while the line exists (a hash of item + size + options + note is fine). The app uses it as the key
  for animations and quantity changes.
- `price` is the unit price: the size price plus every chosen option's `priceDelta`, read from the live menu.
- `options` lists only what is chosen, in group order, with translated names, ready to print as
  "M · Kam shakar".
- If a stored size or option no longer exists on the item, the line falls back to the default and the response
  adds it to `adjusted`:
  ```json
  "adjusted": [ { "lineId": "c3f1…", "menuItemId": "raspberry-tea", "reason": "option_removed" } ]
  ```
  (`size_removed` / `option_removed`). The app shows "Some choices changed" on the cart. `removed` is unchanged.

## 3. Orders

`POST /orders` takes the same body as today. The order-level `note` stays (up to 300 characters).

Order lines (in the `POST /orders` response, `GET /orders`, `GET /orders/:id`) gain the same `sizeId`, `size`,
`options` and `note` as cart lines. `price` is the unit price that was charged.

The **staff ticket** (CRM order queue, printed ticket, push to the branch) must show, under each drink:

```
1 × Malinali choy · M
    Shakar: Kam
    "Not too hot please"
```

`409 CART_CHANGED` also covers: a chosen size or option became unavailable between the cart and the order.

## 4. Usuals — `"Save as my usual"`

Signed-in customers only (`401` for guests; the app keeps guests' usuals on the device). One usual per menu item.

### `GET /me/usuals`

```json
{ "docs": [
  { "menuItemId": "raspberry-tea", "sizeId": "m", "options": { "sugar": ["less"] }, "note": "Not too hot please",
    "updatedAt": "2026-11-13T17:40:00.000Z" }
] }
```

Usuals whose item is gone are left out. Stale sizes/options are returned as stored; the cart rules above resolve them.

### `PUT /me/usuals/:menuItemId`

```json
{ "sizeId": "m", "options": { "sugar": ["less"] }, "note": "Not too hot please" }
```

Same validation as a cart line (`INVALID_SIZE`, `INVALID_OPTION`, `NOTE_TOO_LONG`). Creates or replaces. Returns the usual.
`404` when the item does not exist.

### `DELETE /me/usuals/:menuItemId`

`204`. Deleting a usual that does not exist is also `204`.

When a guest signs up (`POST /auth/otp/verify` with the guest token), the app uploads its device usuals with `PUT`.

## 5. New error codes

| Status | `code` | When |
| --- | --- | --- |
| 400 | `INVALID_SIZE` | `sizeId` is not one of the item's sizes |
| 400 | `INVALID_OPTION` | unknown group/option, too many in a group, or a required group left empty |
| 400 | `NOTE_TOO_LONG` | line note over 140 characters |

## 6. Backend checklist

- [ ] `MenuItem` model: `sizes[]`, `optionGroups[]` (or references to reusable option-group templates).
- [ ] CRM menu editor: edit sizes and option groups; translations for group and option names.
- [ ] `GET /menu`, `GET /menu/:id`: return `sizes`, `optionGroups` (translated).
- [ ] Cart storage: store `sizeId`, `options`, `note` per line; merge rule above; `lineId`.
- [ ] Cart pricing: size price + option deltas, from the live menu; `adjusted` for stale choices.
- [ ] Orders: copy size/options/note into order lines; show them on the staff ticket and CRM queue.
- [ ] `409 CART_CHANGED` when a chosen size/option disappears at checkout.
- [ ] `GET/PUT/DELETE /me/usuals` with the validation above.
- [ ] Update `mobile-api.md` and `mobile-api-testing.md`.

## Sizes: what is built

- Sizes are the fixed set **S, M, L**. Each item stores all three as `{ id, enabled, price, volumeMl? }`; the owner
  panel (item editor) sets prices/volumes and switches them on or off, and both the owner panel and the branch panel
  (web and the staff mobile app) have quick S/M/L switches: `PATCH /owner|admin/menu/:id/sizes/:sizeId { enabled }`.
  A size cannot be switched on without a price (`400 SIZE_PRICE_REQUIRED`). A switched-off size keeps its price.
- Default size: **M** when it is on, otherwise the smallest size that is on. With any size on, the item's `price`
  always equals the default size's price. An item with no size on is a one-price item (`sizes: []` in the app API).
- `GET /menu`, `GET /menu/:id` return only the sizes that are on, as in section 1.
- Cart lines store `sizeId`, merge by item + size, and return `lineId`, `sizeId`, `size`. A size switched off later
  falls back to the default and is listed in `adjusted` (`size_removed`); `POST /orders` then answers
  `409 CART_CHANGED` once, with the cart already moved to the default size.
- Order lines keep a `size` snapshot (`{ id, label, volumeMl? }`); staff tickets show "Latte (M)". Counter tickets
  take `sizeId` per line (`400 INVALID_SIZE` for a size that is off).
- The app keeps options/notes on the device as before; it now takes the size from the server's cart line.

## How the app behaves until this ships

The app already reads and sends everything above, so nothing has to change in the app when the backend ships. Until then:

- Items come back without `sizes`/`optionGroups`, so the **size** toggle is hidden and the price is the item price.
- **Sugar** is offered for coffee and tea anyway, as an app-side group (`sugar`: none / less / regular / more; all free).
- The current server merges lines by `menuItemId` and ignores `sizeId`/`options`/`note`, so the app keeps one set of
  choices per drink on the device and, when the order is placed, **writes them into the order note** so the barista
  sees them, e.g. `Malinali choy: Kam shakar — "Not too hot please"`. Once the server returns line `options`, the app
  stops doing this.
- **Usuals** are kept on the device for everyone until `/me/usuals` exists.
