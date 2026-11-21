# Robusta: business and technical risks

**Date:** 2026-11-16 · **Scope:** the whole product: customer app (`robusta-mobile`), staff app
(`robusta-mobile-admin`), web panels and API (`robusta-web`), the VPS, and the coffee business
around them.

Items marked **(code)** were found in this repository. The rest are general risks for a coffee chain
selling through its own app in Uzbekistan. Treat the legal and tax notes as a checklist to confirm with
a local lawyer or accountant, not as legal advice.

---

## 1. Top 10, in priority order

| # | Risk | Severity | Effort to fix | Section |
| --- | --- | --- | --- | --- |
| 1 | No real SMS gateway. OTP login returns 503 in production, so customers can't sign up | 🔴 Blocker | S | [3.1](#31-sms--otp) |
| 2 | Android release build fails (Firebase config is for another package) | 🔴 Blocker | S | [3.2](#32-build--release) |
| 3 | Owner and staff login have no brute-force limit | 🔴 High | S | [4.1](#41-authentication) |
| 4 | One VPS, EOL OS and DB, manual backups: one disk failure loses all orders and customers | 🔴 High | M | [5](#5-infrastructure--data) |
| 5 | Any branch can change the **whole chain's** menu (names, prices, photos) | 🟠 High | M | [4.2](#42-permissions-inside-the-chain) |
| 6 | No online payment, so a no-show order is pure loss | 🟠 High | L | [6.1](#61-payments--no-shows) |
| 7 | Fiscal receipts and product codes (IKPU/MXIK) aren't handled yet | 🟠 High | M | [7.1](#71-tax--fiscalisation) |
| 8 | Staff can change loyalty points with no audit trail | 🟠 Medium | S | [4.3](#43-insider-abuse--loyalty) |
| 9 | No server tests or CI. A bad deploy reaches every branch at once | 🟡 Medium | M | [8](#8-engineering-process) |
| 10 | One developer holds all the knowledge and all the credentials | 🟡 Medium | S | [8](#8-engineering-process) |

Severity: 🔴 must fix before launch · 🟠 fix in the first month · 🟡 plan for it.

---

## 2. How the system can fail: quick map

```
Customer app ──► API (one VPS: Node + PM2 + MongoDB 4.4 + /uploads on disk) ◄── Staff app / web panels
     │                 │            │
     │                 │            └─ SMS gateway (not connected yet)          → nobody can log in
     │                 └─ Firebase FCM (push "order ready")                      → customers wait / leave
     └─ Google Maps (key, billing account)                                       → grey map
Single points of failure: the VPS, the MongoDB data directory, the uploads folder, the owner account.
```

---

## 3. Launch blockers

### 3.1 SMS / OTP

**(code)** `server/src/lib/sms.ts` only has a `console` provider, and it's refused in production. Every
OTP request there answers `503`. The app can't register real users.

**Solution**
- Add an `EskizProvider` (eskiz.uz) or `PlaymobileProvider` behind the existing `SmsProvider` interface,
  selected with `SMS_PROVIDER=eskiz`.
- Eskiz moderates SMS templates. Submit the OTP text (uz/ru/en) **before** launch. Approval can take
  days.
- Watch SMS cost: a bot requesting codes burns money. The per-IP limits (20 requests/hour) and per-phone
  limits are already there. Also add a **daily spend cap** and an alert when the provider balance is low.
- Fallback: if the gateway is down, let people use the app as a **guest** (already supported) and say
  "SMS is delayed, try again in a few minutes."

### 3.2 Build & release

**(code)** `android/app/google-services.json` is registered to `uz.devmaverick.robustamobile`, but the
app ID is `uz.robusta.app`, so `flutter build apk` fails.

**Solution**
- Add the `uz.robusta.app` Android app in the Firebase console and replace `google-services.json`.
  Do the same for iOS (`GoogleService-Info.plist`) if the bundle IDs differ.
- **(code)** The Android release is signed with **debug keys** (`build.gradle.kts`, `signingConfig =
  debug`). Create a release keystore, store it **outside** the repo with a backup in two places, and
  enrol in Play App Signing. A lost upload key means a painful reset, and a lost app-signing key means
  you can't update the app.
- Add the Google Maps keys (see `robusta-mobile/docs/mobile-map-section.md`). Without them the map is
  grey.
- Store review: Apple and Google check for a privacy policy (the web has one), in-app account deletion
  (the app has it), and a working demo login for reviewers. Prepare a **review test phone number** whose
  OTP is fixed and works only for that number.

---

## 4. Security

### 4.1 Authentication

| Finding | Where | Fix |
| --- | --- | --- |
| Owner and staff login have no rate limit, so passwords can be brute-forced | `controllers/auth.controller.ts` | Reuse `createWindowLimiter` per IP **and** per phone (for example 10 tries / 15 min), plus a lockout after 20 failures |
| The owner password is compared as plain text from `.env`, with no constant-time compare | `auth.controller.ts:23` | Store a bcrypt hash (`OWNER_PASSWORD_HASH`) and use `bcrypt.compare` |
| Only one owner account, and no second factor | `config/env.ts` | Add OTP to the owner's phone as a second step. Plan for more owner/manager accounts |
| No security headers | `server/src/index.ts` | Add `helmet`, `app.set('trust proxy', 1)` (behind Nginx, or every user shares one IP in the limiter), and `express.json({ limit: '100kb' })` |
| Cookie session without `secure` | `middleware/session.ts:42` | `secure: true` in production (the site is HTTPS) |
| Customer tokens last 30 days with no refresh | `customerSession.ts` | Fine for now. Logout bumps `tokenVersion`, which is good. Don't log tokens |

### 4.2 Permissions inside the chain

**(code)** The menu is **one chain-wide catalogue**, and `/api/admin/menu` (the branch panel) can
create, edit and delete chain items. Since 2026-11-16 the branch editor is the full form (photo,
ingredients, detail). One branch's staff can rename, reprice or archive a drink for **every** branch.

**Status (2026-11-17): option 1 is done**, see `robusta-web/docs/branch-menu.md`. A branch fully
edits only its own items. It can switch chain items, or one of their sizes, on or off for itself only.
Items stay unaudited (see 4.3).

**Solution (choose one)**
1. **Branch products:** add `ownerBranchId` to `MenuItem`. Items a branch creates are sold only there.
   Branch staff may edit only their own items. Chain items stay owner-only, and a branch can only switch
   them on or off or set a local price (that already exists as `BranchMenuItem`).
2. **Approval flow:** a branch's change becomes a *draft* the owner approves in the owner panel.
3. At minimum, add a per-worker permission `canEditMenu` (off by default) and an audit log (4.3).

### 4.3 Insider abuse / loyalty

**(code)** `POST /api/admin/customers/:id/points` lets any branch staff add or remove points with no
record of who did it or why.

**Solution**
- Add an `AuditLog` collection: `{ at, workerId, branchId, action, target, before, after, reason }`.
  Write to it for point changes, menu edits, price overrides, order cancellations and refunds.
- Make the reason required, and set a per-day limit per worker. Larger changes need the owner.
- An owner-panel report: "points given by staff, by worker, this week".
- Cancelled-after-accept orders per worker. This is a classic cash-skimming signal.

### 4.4 Uploads

Good: random file names, mime allow-list, 2 MB cap (`lib/upload.ts`). Remaining:
- Images are stored as uploaded. Re-encode them (for example with `sharp`) to strip EXIF/GPS and stop
  polyglot files.
- `/uploads` sits on the VPS disk only (see 5).

### 4.5 Secrets

- `.env`, the Firebase service account, the Maps keys and the GitHub token on the server
  (`~/.git-credentials`) are all plain files on one box. Restrict permissions (`chmod 600`), never commit
  them, and rotate them if the server or a laptop is lost.
- Keep a **password manager vault** (owner + one trusted person) with: VPS root, domain registrar,
  Eskiz, Firebase, Google Cloud, Apple and Google developer accounts, keystores.

---

## 5. Infrastructure & data

**(code/docs)** Per `robusta-web/docs/DEPLOYMENT-PM2.md`:
- One VPS runs Nginx, Node (PM2), MongoDB and the image files.
- Ubuntu **20.04** is end of life.
- MongoDB **4.4** is end of life (Feb 2024) and has no password.
- Backups are a manual `mongodump` command.

| Risk | Impact | Solution |
| --- | --- | --- |
| Disk or VPS loss | All orders, customers, loyalty points and photos gone | **Nightly automated backup** (cron: `mongodump` + `tar uploads`) copied **off the server** (a second provider or S3-compatible storage), keeping 14 daily + 8 weekly. **Test a restore** monthly |
| EOL OS / DB | Unpatched vulnerabilities | Move to Ubuntu 22.04/24.04 and MongoDB 7 (check the CPU has AVX), or a managed MongoDB located in Uzbekistan (see 7.2) |
| No DB auth | Anyone with shell access, or a misconfigured port, can read everything | Enable `authorization`, give the app its own user, keep `bindIp 127.0.0.1` |
| Single instance | A restart or deploy means downtime at peak hours | Deploy outside peak hours. PM2 `reload` (zero-downtime) with 2 instances once the in-memory rate limiter and SSE order stream are made multi-instance safe |
| Nobody notices outages | A branch sees "no orders", which looks like a quiet day | An uptime monitor on `/api/health` (UptimeRobot, free) alerting by Telegram. PM2 log rotation. Disk-space alert |
| In-memory rate limiter | Resets on restart. Per instance | Fine for one instance. Move to MongoDB/Redis if you scale out |
| Live order stream (SSE) through Nginx | Staff miss new orders if the proxy buffers or times out | `proxy_buffering off; proxy_read_timeout 1h;` for `/api/admin/orders/stream`, plus the app's sound and push as backup |

---

## 6. Operations at the café

### 6.1 Payments & no-shows

The app takes orders, but payment happens at the counter (the profile shows payment systems, but no
gateway is wired in). A customer can order 5 drinks and never come, and the branch loses the ingredients
and the barista's time.

**Solution**
- Short term: limit unpaid app orders (for example 1 active order and 3 items for new accounts). Mark
  repeat no-shows and require prepayment from them. A "Didn't collect" button in the staff app feeds this.
- Medium term: integrate **Payme / Click / Uzum** prepayment. Pay → then the order is offered to the
  branch. The order-acceptance flow (pending → accept within 2 min) already makes a natural point to
  capture the payment.
- Refunds: decline or timeout after payment must auto-refund. Define the policy text in the app.

### 6.2 Order acceptance

**(code)** Orders time out after **2 minutes** if staff don't press Accept.

- Risk: at rush hour, staff ignore the tablet, so orders time out and customers get angry. Or staff
  accept everything and the queue explodes.
- Solution: a loud repeating alert (already there), a per-branch **"pause app orders"** switch, and a
  **busy mode** that shows "~15 min" prep time to customers. Track the timeout rate per branch in
  analytics. If it's above 5%, it's a staffing or training problem.

### 6.3 Menu accuracy & allergens

- A wrong price in the app versus the counter means disputes. The owner sets the chain price, and branch
  overrides exist. Show the "prices may differ by branch" note (already there) and print the app price on
  the ticket.
- Ingredients are now entered per item. Add an **allergens** field (milk, nuts, gluten, soy, egg) and show
  it on the item page. Wrong allergen info is a health and legal risk, so make the owner the only one who
  can edit it.
- Sold out: staff must be able to mark an item unavailable in 2 taps (the staff app has this). Otherwise
  customers order drinks that can't be made.

### 6.4 Staff turnover

- When a worker leaves, deactivate their account the **same day** (owner panel → Workers). Shared or
  known passwords stay valid otherwise.
- Write a 1-page "how to use the tablet" guide per branch: accept orders, mark sold out, pause orders.

---

## 7. Legal & compliance (Uzbekistan)

> Confirm with a local lawyer or accountant. Laws and enforcement change.

### 7.1 Tax & fiscalisation

- Sales must go through an **online cash register / fiscal module (OFD)**, with a fiscal receipt for
  each sale, including app orders paid online.
- Online payment providers (Payme, Click, Uzum) require **IKPU (MXIK) product codes** and **package
  codes** per item to issue fiscal receipts.
- **Solution:** add `ikpuCode` and `packageCode` to `MenuItem` (owner-only fields). Decide whether the
  app order prints a fiscal receipt from the existing POS at handover, or whether the payment provider
  issues it. Keep the two from double-counting.

### 7.2 Personal data

- Uzbekistan's personal data law (ZRU-547, with the 2021 localisation amendment) requires personal
  data of Uzbek citizens to be **stored on servers physically in Uzbekistan**. Phone numbers, names and
  order history are personal data.
- **Solution:** keep the database and backups on Uzbek hosting (the current VPS provider appears to be
  local, so verify where it is). Check whether the off-site backup (section 5) is also allowed abroad. If
  not, use a second **local** provider. Register as a personal-data operator if required.
- Firebase (push tokens) and Google Maps process some data abroad. List them in the privacy policy.
- Account deletion exists in the app. Make sure it also removes or anonymises orders, push devices and
  the cart on the server, and document the retention period (for example, keep anonymised orders for
  tax).

### 7.3 Stores, brand, contracts

- Register the **"Robusta" trademark** (name + logo) in Uzbekistan (IMA / Intellectual Property Agency).
  "Robusta" is also a generic coffee term, so a distinctive logo matters.
- Publish customer terms: order cancellation, refunds, loyalty rules (points can expire or change).
- Staff contracts should cover the use of customer data and loyalty.

---

## 8. Engineering process

| Risk | Solution |
| --- | --- |
| **(code)** No server tests and no CI. Mobile has some widget tests | A GitHub Actions job: `tsc --noEmit` (client + server), `flutter analyze`, `flutter test`. Add API tests for the money paths: create order, accept/timeout, prices with branch overrides, loyalty points |
| **(code)** The project root isn't a git repo. Three separate repos, docs spread across them | Fine, but keep this file and cross-project docs in one place (a small `robusta-docs` repo, or this root as a repo) |
| Deploys go straight to production (`redeploy.sh`) | A staging server or at least a staging DB. Tag releases. Keep the last build for a 1-command rollback |
| **Bus factor = 1** (one developer knows everything and holds the keys) | The vault from 4.5, a README per repo on "how to run / deploy / restore", and a second person able to deploy |
| Mobile apps live in users' phones for months | Add a **minimum supported version** check (`GET /api/app/config` → `minVersion`) so old apps are forced to update when the API changes |
| Third-party dependencies (Firebase, Google Maps, Eskiz) | Each is behind a small interface (already true for SMS/push). Set budget alerts on Google Cloud and Firebase. Keep an Eskiz balance alert |

---

## 9. Business risks

| Risk | Why it matters | Suggestions |
| --- | --- | --- |
| **Low app adoption** | The app costs money to run. If 5% of customers use it, the ROI is negative | QR codes on cups and tables, "first drink −20% in the app", loyalty points **only** in the app, staff incentives per app sign-up. Measure the share of orders from the app weekly |
| **Competition from aggregators** (Yandex Eats, Uzum Tezkor, Wolt-style) | They own the delivery customer and take 20–30% commission | Use aggregators for delivery reach, and push **pickup + loyalty** in your own app (no commission). Never make app prices higher than aggregators |
| **Big chains / new entrants** | Price and brand pressure | Compete on speed (order ahead, skip the queue) and personal loyalty, not price alone |
| **UZS inflation & imported bean costs** | Margins shrink quietly | Review prices quarterly. Owner-panel bulk price update. Watch the gross margin per drink (add a `cost` field per item) |
| **Supply disruption** (beans, milk, cups) | Items sold out across branches | Sold-out toggles exist. Add a chain-wide "unavailable" switch for the owner, and keep 2 suppliers per key input |
| **Loyalty liability** | Unredeemed points are a future cost. Generous rules get abused | Points expire after 12 months. Cap points per day. Clear rules in the app. Owner report of outstanding points |
| **Branch quality varies** | One bad branch hurts the brand in reviews | Per-branch analytics already exist. Add ratings after pickup (1–5 stars) and timeout and cancel rates per branch |
| **Reputation / reviews** | Google Maps and 2GIS reviews drive foot traffic | Now that branches are on Google Maps, claim each branch's **Google Business Profile** and **Yandex Business**, keep the hours right, and reply to reviews |
| **Seasonality** (summer heat, Ramadan hours) | Demand moves to cold drinks. Opening hours shift | Seasonal categories and push campaigns. Branch hours are editable. Remember them before Ramadan |
| **Expansion too fast** | Each new branch adds staff, training and quality risk | The branch onboarding checklist: hours, coordinates, logo, cover, menu copy (`copy-from` exists), staff accounts, a test order |

---

## 10. Suggested plan

**Before public launch (1–2 weeks)**
1. Connect the Eskiz SMS provider and get the templates approved (3.1).
2. Fix the Firebase Android config. Create the release keystore and Maps keys (3.2).
3. Rate-limit owner and staff login. Hash the owner password. Add `helmet` and `trust proxy` (4.1).
4. Automated off-site nightly backups, plus one restore test (5).
5. Decide the menu permission model for branches (4.2). Until then, turn off menu editing for branch
   staff, or limit it to their own items.

**First month**
6. Audit log + loyalty limits (4.3).
7. Uptime monitor + Telegram alerts (5).
8. Pause/busy mode for branches. Timeout-rate report (6.2).
9. Fiscal and IKPU fields with the accountant (7.1). Confirm data localisation (7.2).
10. CI with typecheck, analyze and tests (8).

**Next quarter**
11. Payme/Click prepayment + refunds (6.1).
12. OS/MongoDB upgrade or managed DB in Uzbekistan (5).
13. Minimum-app-version check (8).
14. Allergens, cost per item, margin report (6.3, 9).
15. Adoption campaign + ratings + Google/Yandex business profiles (9).
