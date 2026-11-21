# Branches: profile and own menu — plan

Status: built (steps 1–6 of §10). Open questions in §9 were answered with the
suggested answers; Q3 (staff "sold out today") is left for a later step. Covers the server (`robusta-web/server`), the
owner panel (`robusta-web/client`), the branch panel, the customer app
(`robusta-mobile`) and the staff app (`robusta-mobile-admin`).

## 1. Goal

Each branch becomes its own shop with its own face and its own menu, all
managed from the owner panel:

| What | Notes |
|---|---|
| **Name** | Already exists (`Branch.name`). |
| **Background photo** | Wide cover image shown at the top of the branch page. |
| **Logo** | Square image, shown round in lists, cards and on the branch page. |
| **Bio** | Short text about the branch (up to ~500 characters). |
| **Products with prices** | Which menu items this branch sells, and at what price (per size S/M/L). |

## 2. Where we start from

- `models/Branch.ts` has `id, name, address, phone, lat, lng, opensAt,
  closesAt, isOpen, archived`. No images, no bio.
- The menu is **chain-wide**: `MenuItem` has no `branchId`; every branch sells
  every item at the same price (`price` + `sizes[]`).
- The owner panel already has Branches (`OwnerBranches.tsx`,
  `BranchFormDialog.tsx`) with create / edit / archive.
- Image upload exists for menu items (`lib/upload.ts`, `uploadImage`, field
  `image`, JPEG/PNG/WebP, 2 MB, files under `/uploads`).
- The app's cart picks its branch on the cart screen, after items are added
  (`PUT /cart/branch`). The cart is priced on the server.

## 3. Key decision: a chain catalogue + per-branch overrides

We keep the chain menu as the **catalogue** (name, photo, recipe, category,
default prices) and add a small **branch menu** layer on top. The branch menu
only stores what differs at that branch.

Why not copy every item into every branch:

- one place to fix a name, photo or recipe;
- a new item doesn't have to be added branch by branch;
- old orders and carts keep resolving by the same `menuItemId`.

### Rules

1. An item is **sold at a branch** when it is sold chain-wide (`available`,
   not archived) **and** the branch has not switched it off.
2. **Price at a branch** = the branch's own price if set, else the chain
   price. The same applies to each size S/M/L.
3. A size is on at a branch when it is on chain-wide and the branch has not
   switched it off. A branch can't turn on a size the chain has off, because
   the chain size may have no price.
4. **New chain items** go to every branch automatically, at chain prices. The
   owner can choose otherwise per item (see §9, Q1).

## 4. Data model

### 4.1 `Branch` — new fields

```ts
logoUrl:       { type: String, default: '' },   // /uploads/…, square
coverUrl:      { type: String, default: '' },   // /uploads/…, wide (16:9)
bio:           { type: String, default: '', maxlength: 500 },
```

No migration needed: missing fields read as `''`.

### 4.2 New collection `BranchMenuItem`

One document per (branch, item) **only when the branch differs** from the
chain.

```ts
{
  branchId:   String, required, index
  menuItemId: String, required
  listed:     Boolean, default true    // false = not sold at this branch
  price:      Number | null            // one-price items; null = chain price
  sizes: [{ id: 's'|'m'|'l', enabled: Boolean, price: Number | null }]
                                       // null price = chain price for that size
  updatedAt:  Date
}
unique index: { branchId: 1, menuItemId: 1 }
```

A document with nothing different (listed, no prices, no switched-off sizes)
is deleted, so "back to chain price" is just removing the override.

### 4.3 One resolver used everywhere

New `server/src/lib/branchMenu.ts`:

```ts
/** The item as sold at [branchId]: listed?, effective price, effective sizes. */
resolveItem(item, override | null) → { listed, price, sizes: StoredSize[] }

/** Loads overrides for many items at once (one query). */
loadOverrides(branchId, menuItemIds) → Map<menuItemId, override>
```

`chooseSize`, `priceIn` and `defaultSize` (`lib/sizes.ts`) then work on the
resolved item without changes. Every place that prices something calls the
resolver: app menu, cart view, place order, counter tickets, order acceptance.

## 5. API

### 5.1 Owner (`/owner`, owner only)

| Method | Path | What it does |
|---|---|---|
| `PATCH` | `/branches/:id` | Existing; also accepts `bio`. |
| `POST` | `/branches/:id/logo` | Upload logo (`image` field) → `{ logoUrl }`. |
| `DELETE` | `/branches/:id/logo` | Remove logo. |
| `POST` | `/branches/:id/cover` | Upload background photo → `{ coverUrl }`. |
| `DELETE` | `/branches/:id/cover` | Remove background photo. |
| `GET` | `/branches/:id/menu` | The whole catalogue as this branch sells it: each item with chain price, branch price, `listed`, sizes (chain/branch price, on/off), and `overridden: true/false`. Paged + search + category, like `/menu`. |
| `PATCH` | `/branches/:id/menu/:itemId` | Set `listed`, `price`, `sizes[]` for this branch. Sending `null` for a price returns it to the chain price. |
| `DELETE` | `/branches/:id/menu/:itemId` | Reset the item to chain settings (deletes the override). |
| `POST` | `/branches/:id/menu/copy-from/:otherId` | Optional: copy another branch's overrides (useful when opening a new branch). |

Validation: prices are whole sums `> 0`; a size that is on needs a price
(branch or chain); unknown item → 404; archived branch → 404.
Old image files are deleted when replaced (same as menu images).

### 5.2 Branch panel (`/admin`, staff of one branch)

| Method | Path | What it does |
|---|---|---|
| `GET` | `/menu` | Now returns branch-resolved items (price/sizes as sold here). |
| `PATCH` | `/menu/:id/availability` | Optional "sold out today" switch, branch-only (see §9, Q3). |

Staff **don't** change branch prices — only the owner does (see §9, Q2).

### 5.3 Customer app (`/app`)

| Method | Path | Change |
|---|---|---|
| `GET` | `/branches` | Adds `logoUrl`, `coverUrl`, `bio`. |
| `GET` | `/branches/:id` | **New**: one branch with its profile. |
| `GET` | `/menu?branchId=…` | **New param**: with it, only items listed at that branch and at its prices. Without it, chain catalogue at chain prices (as today). |
| `GET` | `/menu/:id?branchId=…` | Same for one item. |
| `GET` / `PUT` `/cart` | Lines priced at the cart's branch when one is set. |
| `PUT` | `/cart/branch` | Re-prices the cart at the new branch; lines not sold there are moved to `removed: [{menuItemId, reason: 'not_at_branch'}]`; sizes off there fall back to the default with `adjusted` (same as today's `size_removed`). |
| `POST` | `/orders` | Prices from the branch; `409 CART_CHANGED` if a price or listing changed since the cart was shown (existing flow). |

## 6. Owner panel (web)

### 6.1 Branch card (`OwnerBranches.tsx`)

- Background photo as the card header, logo in a circle over its bottom edge,
  then name, address, hours, open/closed, as now.
- Placeholder colour and the branch's first letter when there's no photo or logo.

### 6.2 Branch form (`BranchFormDialog.tsx`)

New **Profile** section above address/hours:

- **Logo**: square drop zone with preview, Replace / Remove.
- **Background photo**: wide drop zone with 16:9 preview, Replace / Remove.
- **Bio**: textarea with counter `0 / 500`.

On a new branch, images are uploaded right after the branch is created (it
needs an id), the same way menu images work.

### 6.3 New page: Branch → Menu & prices

Opened from a **Menu & prices** button on the branch card.

```
┌ Chilonzor · Menu & prices ───────────────── [Copy from branch ▾] ┐
│ Search… [All][Coffee][Tea][Pastry][Food]    [Only changed ☐]     │
├──────────────────────────────────────────────────────────────────┤
│ ☑ Latte        Coffee   S [22 000] M [25 000] L [28 000]  ↺      │
│                         chain:  20 000    25 000    28 000       │
│ ☐ Croissant    Pastry   [15 000]   chain: 14 000          ↺      │
│ ☑ Sencha       Tea      S [15 000] M — off here  L [22 000]      │
└──────────────────────────────────────────────────────────────────┘
```

- Checkbox = sold at this branch.
- Price boxes show the branch price; when empty, the chain price is shown as a
  placeholder (grey) and used.
- A price different from the chain is highlighted; `↺` resets the row.
- S/M/L chips switch a size off at this branch (reusing `SizeToggles`).
- Each change saves on its own (`PATCH`), with a small "Saved" flash; errors show
  inline on the row.
- **Only changed** filter lists rows with overrides.

### 6.4 Chain menu (`OwnerMenu`, `OwnerMenuDetail`)

- Item detail gets a **Branches** block: per branch, sold yes/no and its
  price(s), with a link to that branch's Menu & prices.
- The item editor's price is labelled **Chain price** so it's clear branches can
  override it.

### 6.5 i18n

New keys under `branches.profile.*` and `branchMenu.*` in `en`, `ru`, `uz`.

## 7. Branch panel (web) and staff app

- Menu list shows **this branch's** items and prices (read-only prices).
- Counter orders (`CounterOrderDialog`, staff app `counter_order_screen.dart`)
  use branch prices and only list items sold here.
- Header shows the branch logo next to the name.
- Staff app `MenuItem` reads the resolved price; nothing else changes because
  the server sends resolved items.

## 8. Customer app (`robusta-mobile`)

- `Branch` model: `logoUrl`, `coverUrl`, `bio` (images joined to the API base
  URL, like menu images).
- **Branch sheet** (`branches/branch_sheet.dart`): logo in each row.
- **New branch page**: cover photo header, logo, name, bio, address, hours,
  open/closed, map button, then **that branch's menu with its prices**
  (`GET /menu?branchId=`), with Add to cart.
- **Home**: when the cart has a branch, the menu and prices are that branch's;
  otherwise chain prices with a small "Prices may differ by branch" note
  (see §9, Q4).
- **Switching branch** in the cart: show what changed — "Croissant isn't sold
  at Chilonzor and was removed", "Latte price changed 25 000 → 27 000".
- Cache: menu provider keyed by `branchId`.

## 9. Open questions (with suggested answers)

1. **New chain item — on at every branch, or off until a branch turns it on?**
   Suggested: on everywhere (simplest; owner can switch off per branch).
2. **Who sets branch prices — only the owner, or branch managers too?**
   Suggested: owner only for now; a `canEditPrices` worker permission later.
3. **Should staff be able to mark an item "sold out today" at their branch?**
   Suggested: yes, a branch-only `available` flag that resets at closing time.
   Can be a separate step.
4. **Customer app without a chosen branch — chain prices, or ask for a branch
   first?** Suggested: chain prices plus the note; branch is still chosen in the
   cart (keeps today's flow).
5. **Loyalty/points**: per branch today; no change planned.

## 10. Build order

1. **Server — profile**: `Branch` fields, logo/cover upload routes, `bio` in
   create/update, app `/branches` and `/branches/:id`. Tests.
2. **Owner panel — profile**: form section, card with cover + logo. i18n.
3. **Server — branch menu**: `BranchMenuItem`, `lib/branchMenu.ts` resolver,
   owner routes, resolver wired into app menu, cart, orders, counter tickets,
   order acceptance. Tests, incl. switching branch with a cart.
4. **Owner panel — Menu & prices page** and the Branches block on item detail.
5. **Branch panel + staff app**: resolved prices, logo in header.
6. **Customer app**: branch model, branch page with its menu, branch-aware
   menu/prices, change messages on branch switch. Tests with `fake_api.dart`.
7. Seed: logos/covers/bios for demo branches and a few price overrides.

Each step ships on its own; until step 3 lands every branch sells the chain
menu exactly as today.

## 11. Checks before calling it done

- An item switched off at branch A is not in A's app menu, A's counter, or
  orderable at A, but still is at branch B.
- Branch price is charged in the cart, order total, receipt and analytics.
- Changing a chain price changes only branches without their own price.
- Switching the cart's branch re-prices it and reports removed/changed lines.
- Old orders keep their prices (prices are copied into the order, as now).
- Uploads: wrong type or over 2 MB → 400 with a readable message; replaced
  files are deleted.
- `tsc` (server + client), `flutter analyze` and tests pass in both apps.
