# Robusta Admin (mobile)

The branch staff panel on a phone: the same `/` panel as robusta-web, for one
filial. A worker signs in with their phone number and password and lands in
their own branch. There is no branch switcher, because the server takes the
branch from the session.

## Screens

- **Sign in**: phone and password. **Remember me** (on by default) keeps the
  session and the phone number on the device. With it off, the session is
  only held in memory: closing the app signs the worker out, which suits a
  shared phone.
- **Live**: today's figures, the New and Ready lanes, mark ready / complete /
  cancel, and **Counter order** to ring up a ticket at the till. Tickets arrive
  live over `GET /api/admin/orders/stream`, and a new one chimes and buzzes.
- **Pending app orders**: mobile-app orders waiting to be accepted appear over
  every tab with a 2-minute countdown (Accept, Decline, Accept all). The phone
  rings and vibrates until each one is answered.
- **History**: every ticket, paged, with search and filters by status,
  channel and dates.
- **Menu**: the chain items, which staff can switch to sold out and back (or
  switch a size off) for this branch, and the branch's own items, which staff
  add, edit, photograph and delete (docs/branch-menu.md in robusta-web).
- **Customers**: search, edit contact details, adjust loyalty points, and see a
  customer's tickets.
- **Shelf** (under More): stock per pack with Receive / Write off / Count,
  by hand or by scanning a barcode with the camera; the shelf's history; and,
  for managers, the Turnover and Statistics reports.
- **More**: Analytics (7/30/90 days, with shop products), Loyalty, Store settings (open/closed,
  hours), language (uz/ru/en), theme (as on the phone / light / dark),
  alerts on/off, log out.

## Running

```sh
flutter run                                    # talks to https://robusta.uz/api
flutter run --dart-define=API_BASE_URL=http://localhost:4100/api   # local server
```

On the Android emulator use `10.0.2.2` instead of `localhost`. On a phone, use
the Mac's LAN IP.

## How it talks to the server

It uses the existing staff routes (`/api/staff-auth`, `/api/admin`), so no
server changes are needed. Sign-in sets the `robusta_staff` cookie. The app
keeps that cookie in the keychain/keystore and sends it back on every call. A
401 signs the worker out.

## Tests

```sh
flutter test                                   # unit tests
# API layer against a seeded *scratch* server (it places tickets):
flutter test test/live_api_test.dart --dart-define=API_BASE_URL=http://localhost:4100/api \
  --dart-define=TEST_PHONE=998901112201 --dart-define=TEST_PASSWORD=parol123
# Screen walkthrough on a simulator (same defines, plus -d <device>):
flutter test integration_test -d <device> ...
```

## Notes

- Colours come from the theme: `context.colors.<role>` (`AppColors` in
  `lib/theme/app_theme.dart` has a light and a dark set). Don't hard-code a
  `Color` in a screen, or it won't follow dark mode.

- Icons are Phosphor glyphs declared as plain `IconData` in
  `lib/core/app_icons.dart`. Do not import `phosphor_flutter`'s classes: they no
  longer compile on current Flutter. The package is only there for its fonts.
- The live stream uses its own HTTP client. Sharing one with the regular calls
  stalls them while the stream is open.
