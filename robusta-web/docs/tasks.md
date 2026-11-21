1. Task
    Owner panelini yarat u barcha filiallarni (branches) boshqarish qobilyatiga ega bolishi kerak, Owener panelida filal (Branch) qo'shiladi, ishchilar qoshiladi va filiallarga ishchilar biriktiriladi va branchlar boshqariladi, har bir branch alohida bo'lishi kerak, yani individula bolishi kerak.

    Owner paneli: 
    Use the claude_design MCP (https://api.anthropic.com/v1/design/mcp, auth via /design-login) to import this project:
    https://claude.ai/design/p/a09f3402-9e22-415f-be35-1fb9367c0e51?file=Owner+Panel.dc.html

    Focus on these files (the whole project is readable):
    - `Owner Panel.dc.html`

    Also read these files the selection imports:
    - `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/_ds_bundle.js`
    - `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/styles.css`
    - `support.js`

    Implement: `Owner Panel.dc.html`

2. Task
    Landing page qismida kirish tugmasini bosganda va ishchi numer va parol kiritganda oziga tegishli filial ni ochishi kerak.

    Landing page:
    Use the claude_design MCP (https://api.anthropic.com/v1/design/mcp, auth via /design-login) to import this project:
    https://claude.ai/design/p/a09f3402-9e22-415f-be35-1fb9367c0e51?file=Landing+Page.dc.html

    Focus on these files (the whole project is readable):
    - `Landing Page.dc.html`

    Also read these files the selection imports:
    - `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/_ds_bundle.js`
    - `_ds/organic-5bab448c-7841-47fc-83bd-047bc7692fe2/styles.css`
    - `support.js`

    Implement: `Landing Page.dc.html`

3. Task
    Owner panelida menu qismini yarat, menu barcha filiallar da korinishi kerak, menuda barcha coffee malumotlarini kiritish qismi bolsin, va menu mobil qurilmalarda ham korinishi kerak.

    UI:https://claude.ai/design/p/a09f3402-9e22-415f-be35-1fb9367c0e51?file=Owner+Panel.dc.html


4. Task — Customer mobile app API
    Build a new server section, a REST API for the customer mobile app. It lives in the
    existing Express server under `/api/app/*` and sits beside `/api/owner` and `/api/admin`.
    It covers four areas: registration (phone + OTP), profile, menu, and cart → order.

    Auth
    - The mobile app cannot rely on cookies. Use `Authorization: Bearer <token>` (JWT signed
      with JWT_SECRET, role: 'customer'). Add a `requireCustomer` middleware in its own file,
      `middleware/customerSession.ts`, sharing no code with the owner/staff session in `session.ts`.
    - The mobile API is customers-only: nothing under `/api/app` exposes owner, admin or staff
      functionality, and the app code imports nothing from the admin controllers.
    - Access token: 30 days, no refresh token (the app signs in again with an OTP). Logout bumps a
      per-account token version, which revokes every token issued before it.

    4.1 Registration / login (phone + OTP)
    - POST /api/app/auth/otp/request   { phone }
        Normalise with `normalizePhone` and validate with `isValidPhone`.
        Generate a 6-digit code, store only its hash with a 2-minute expiry, and send it by SMS.
        Put the SMS provider behind a small interface. In dev, log the code to the console
        instead of sending it.
        Rate limit: at most 1 request per 60 s and 5 per hour per phone, plus a per-IP limit.
    - POST /api/app/auth/otp/verify    { phone, code }
        At most 5 wrong attempts per code, then the code is invalidated.
        On success, return { token, isNewUser, profile }.
        If this phone has no account yet, create one with an empty profile (isNewUser: true).
    - POST /api/app/auth/logout

    4.2 Profile (filled in right after the first verification)
    - GET   /api/app/me
    - PUT   /api/app/me/profile   { fullName (required), birthDate?, gender?, email?, preferredBranchId? }
        The app must send the user to this screen while `profile.fullName` is empty.
        Every other /api/app route except menu and branches returns 403 PROFILE_INCOMPLETE until then.
    - The phone number cannot be edited here. Changing it needs a new OTP flow (out of scope).
    - DELETE /api/app/me   (account deletion; required by the app stores)

    4.3 Menu (read-only, chain-wide; see branch scoping decisions)
    - GET /api/app/branches                    active, non-archived branches (id, name, address, hours)
    - GET /api/app/menu?category=&search=      only items that are available and not archived
    - GET /api/app/menu/:id                    item detail (description, roast, origin, caffeine,
                                               calories, ingredients, imageUrl)
    - Public, no token needed, so a guest can browse before registering.

    4.4 Cart and checkout
    - The cart is stored on the server per customer, so it survives reinstall and syncs across devices.
      GET    /api/app/cart
      PUT    /api/app/cart           { branchId, lines: [{ menuItemId, qty }] }   (replace whole cart)
      DELETE /api/app/cart
    - Recompute prices from MenuItem on every read. Never trust prices sent by the client.
      Drop items that are unavailable or archived and report them in the response.
    - POST /api/app/orders   { note? }
        Turns the cart into an Order with channel 'app', for the cart's branchId, with
        customerName and customerPhone taken from the profile. The order goes into the
        existing staff queue unchanged. Clear the cart afterwards.
    - GET /api/app/orders           the customer's own order history (paginated)
    - GET /api/app/orders/:id       status: new → ready → completed / cancelled

    Data model
    - New `AppCustomer` (chain-wide account): id, phone (unique), fullName, birthDate, gender,
      email, preferredBranchId, tokenVersion, createdAt. Deleting an account removes it outright.
    - New `OtpCode`: one row per phone — phone, codeHash, expiresAt, attempts, sentAt[] (the
      resend-limit history), purgeAt (TTL index).
    - New `Cart`: customerId (unique), branchId, lines.
    - Link to loyalty: branch `Customer` records stay per-branch (current rule). When an app
      order is placed at a branch, find or create that branch's Customer by phone and set
      `Order.customerId` to it, so points are credited exactly as they are today.

    4.5 Guest mode (added later: "it should work without authentication")
    - The app works with no account. `POST /api/app/auth/guest` (no credentials) returns a
      `role: 'guest'` token; cart, orders and tracking accept it, and `GET /api/app/session` says
      whether a token is a guest or a customer. Menu and branches stay fully open.
    - A guest gives `name` (+ optional `phone`) at checkout. Unverified, so guest tickets earn no
      branch loyalty; guests are rate limited (5 orders/hour, 20/hour per IP) and guest carts expire.
    - Signing up while holding a guest token carries the guest's cart and orders into the account.
    - Profile, logout and account deletion stay customer-only (401 SIGN_IN_REQUIRED for a guest).

    Out of scope for this task: online payment, push notifications, and the mobile app UI itself.

    Done when
    - All endpoints above exist, validate their input, and return `{ error }` with the correct
      status codes (400 / 401 / 403 / 404 / 429).
    - Guest mode works end to end with no sign-in: guest token → cart → order (name only) → tracking.
    - The full flow works with curl or Postman: request OTP → verify → fill profile → browse
      menu → fill cart → place order → the order appears in the branch's staff panel.
    - `npm run typecheck` passes.
    - Endpoints are documented in docs/mobile-api.md with request/response examples.

    Status: implemented. See docs/mobile-api.md. Not done: a real SMS gateway (only the dev
    console provider exists; it is refused in production).

5. Task — Owner panel
  On the owner panel, show all registered users, like customers and can manage the all users