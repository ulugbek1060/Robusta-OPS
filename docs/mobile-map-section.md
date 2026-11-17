# Mobile app: branches on a map

**Date:** 2026-11-16 · **Status:** implemented (needs the API keys, see Setup) · **API changes:** none (branches already carry `lat` / `lng`)

A full-screen Yandex map showing every branch as a pin. Tapping a pin shows the branch's card: name,
address and open/closed state, with **Open branch** and **Directions** actions.

Two ways in:

- **Home header:** the green round button at the top right (where the coffee cup used to be) is now a
  map button. Profile is still its own tab.
- **Profile:** a "Branches on the map" row under "Pickup store".

## Which map provider

| | Google Maps (`google_maps_flutter`) | Yandex MapKit (`yandex_mapkit`) | OpenStreetMap (`flutter_map`) |
| --- | --- | --- | --- |
| Cost on mobile | **Free, no usage limit** for native map loads *without a Map ID* (SKU "Mobile Native Dynamic Maps", $0) | Free tier is capped. Yandex's current pricing page says 1,000 daily users; older pages say 25,000 monthly users. Above that you pay per DAU (≈58,500 ₽ per 20k DAU) | Map is free, but the public OSM tile server forbids app traffic, so you need a paid or self-hosted tile provider |
| Free-tier conditions | API key restricted to the app; no Map ID; Street View is billed separately | Link to Yandex terms in the app's "About" screen; no real-time courier/transport tracking; regularly going over the limit gets **permanently blocked** | Attribution to OSM contributors |
| Flutter plugin | Official, maintained by the Flutter team | Community plugin; native SDK is heavy (adds roughly 30–60 MB) | Community, pure Dart |
| Uzbekistan map detail | Good for Tashkent and big cities | Usually best for CIS (house numbers, POIs) | Varies |

**Decision (updated 2026-11-16): Yandex MapKit.** It was Google Maps at first (free, no user cap,
official plugin). It's now Yandex for its better local detail in Uzbekistan and the built-in night
mode, which matches the app's dark theme. The trade-offs in the table still apply:

- The free tier is capped (see the pricing links below). Regularly going over it can get the key
  **permanently blocked**, which takes the map section down. Watch daily users in the Yandex developer
  dashboard, and move to a paid plan before the cap.
- Free use requires a link to the Yandex Maps terms in the app. It's in **Profile → Help → Yandex Maps
  terms of use** (`SupportInfo.mapTermsUrl`, https://yandex.ru/legal/maps_termsofuse/).
- The native SDK (the `lite` variant) makes the app bigger.

The **Directions** button is unchanged: it opens the Yandex Maps app when it's installed.

## Data

Nothing new on the server. `GET /api/app/branches` already returns `lat` and `lng` (nullable) for each
branch (`Branch` in `lib/data/models/menu.dart`), read through `branchesProvider`.

- Only branches with both `lat` and `lng` get a pin.
- If **no** branch has coordinates, the whole section is hidden.
- The owner sets coordinates in the owner panel (Branches → edit), which already has these fields.

## UI

### Pin

Each branch's pin is drawn in code (`lib/features/branches/branch_marker.dart`) and cached:

```
   ╭──────╮
  │ (logo) │   round logo (or the first letter on green) inside a coloured ring
   ╰──┬┬──╯
      \/       a small arrow under the circle; its tip is the branch's exact spot
```

- Ring: **green** when open, **grey** when closed (the logo is also washed out), **terracotta** and 20%
  larger when selected.
- `anchor` is set to the arrow tip, so the tip stays on the spot at every zoom.

### Map screen (`lib/features/branches/branches_map_screen.dart`)

- Top bar: back button, "Branches on the map" title, and a "show all" button when there's more than one
  pin.
- The camera fits all pins (`CameraUpdate.newGeometry` over their bounding box, with a margin so no
  pin sits under the top bar or the card). With one pin, zoom 15. `YandexMap` has no initial camera,
  so `onMapCreated` first centres on Tashkent (or the first branch).
- On open, the cart's branch is preselected if it has a location.
- Tap a pin: the camera centres on it and its card slides up. Tap the map to close the card.
- Card: logo, name, open until / opens at, address, **Directions** and **Open branch**
  (`openBranch(context, branch)`).
- **Directions:** opens `yandexmaps://maps.yandex.ru/?rtext=~{lat},{lng}&rtt=auto` when Yandex Maps is
  installed, otherwise `https://www.google.com/maps/dir/?api=1&destination={lat},{lng}`.
- Dark theme: `nightModeEnabled` follows `AppColors.isDark`, so the map is Yandex's own dark map.
- Pins are PNGs drawn at the screen's pixel density. Android shows a bitmap pixel for pixel and iOS
  takes it as points, so on iOS the icon `scale` is `1 / devicePixelRatio`.
- The Yandex logo (required) sits bottom left, lifted above the branch card.
- No location permission is requested. A "my location" button can come later.
- If no branch has coordinates, the screen shows "No branch has a location on the map yet."

Strings (`lib/core/i18n/strings.dart`): `branchesOnMap`, `branchesOnMapSubtitle`, `directions`,
`openBranchPage`, `mapNoBranches`, `showAllBranches`.
Icons (`lib/core/app_icons.dart`): `map`, `directions`, `fitAll`.

## Setup

The code reads the key from untracked files, so nothing secret goes into git. **Without a key, the map
shows no tiles.**

1. **Yandex developer dashboard** (https://developer.tech.yandex.ru/services/): create a
   **MapKit Mobile SDK** key.
2. **Android:** add to `android/local.properties` (already gitignored):
   ```
   YANDEX_MAPKIT_API_KEY=...
   ```
   On CI, pass `-PYANDEX_MAPKIT_API_KEY=...` instead. `build.gradle.kts` puts the key into the
   manifest (`uz.robusta.app.YANDEX_MAPKIT_API_KEY` meta-data), and `MainApplication.kt` passes it to
   `MapKitFactory.setApiKey` at startup.
3. **iOS:** `cp ios/Flutter/Secrets.xcconfig.example ios/Flutter/Secrets.xcconfig` (gitignored) and set
   `YANDEX_MAPKIT_API_KEY = ...`. `Info.plist` → `YandexMapKitApiKey` → `AppDelegate` calls
   `YMKMapKit.setApiKey(...)` and `YMKMapKit.sharedInstance()`.

Already done in the project:

- `yandex_mapkit` in `pubspec.yaml` (`lite` variant, the plugin's default), and
  `com.yandex.android:maps.mobile:4.39.1-lite` in `android/app/build.gradle.kts` for
  `MainApplication`. Keep that version in step with the plugin's when upgrading.
- Android `minSdk` is at least **26** (MapKit's minimum).
- iOS deployment target is **15.0** (app, Podfile, and every pod via `post_install`).
- `yandexmaps` / `https` in `LSApplicationQueriesSchemes` (iOS) and `<queries>` (Android), so the
  Directions check works.

## Files

| File | Change |
| --- | --- |
| `pubspec.yaml` | `yandex_mapkit` |
| `lib/features/branches/branch_marker.dart` | **new**: draws the avatar-with-arrow pins |
| `lib/features/branches/branches_map_screen.dart` | **new**: full-screen map, branch card, `openBranchesMap()` |
| `lib/features/home/home_screen.dart` | header coffee button → map button |
| `lib/features/profile/profile_screen.dart` | "Branches on the map" row |
| `lib/core/i18n/strings.dart`, `lib/core/app_icons.dart` | new strings and icons |
| `lib/core/support_info.dart`, `lib/features/profile/profile_sheets.dart` | Yandex Maps terms link in the Help sheet |
| `android/app/build.gradle.kts`, `AndroidManifest.xml`, `MainApplication.kt` | API key, MapKit dependency, minSdk 26, `<queries>` |
| `ios/Runner/AppDelegate.swift`, `Info.plist`, `Flutter/*.xcconfig`, `Podfile`, `project.pbxproj` | MapKit key, URL schemes, iOS 15 |

## Checks before release

- [ ] The map renders on a **release** build on both platforms (the key is set on CI too).
- [x] The app links to the Yandex Maps terms (Profile → Help), a condition of free use.
- [ ] Daily users are well under the free cap, or a paid plan is in place.
- [ ] Pins are the same size on Android and iOS, and the dark theme shows the night map.
- [ ] With no branch coordinates, the map screen shows the "no location yet" card.
- [ ] Directions opens Yandex Maps when it's installed, and Google Maps in the browser when it isn't.
- [ ] Location is never requested until "my location" is tapped.

## Sources

- Google: [Maps SDK for iOS usage and billing](https://developers.google.com/maps/documentation/ios-sdk/usage-and-billing),
  [Maps SDK for Android usage and billing](https://developers.google.cn/maps/documentation/android-sdk/usage-and-billing?hl=en),
  [SKU details](https://developers.google.com/maps/billing-and-pricing/sku-details)
- Yandex: [MapKit SDK terms](https://yandex.com/dev/commercial/doc/en/concepts/mapkit),
  [MapKit prices](https://yandex.com/dev/tariffs/doc/en/mapkit/prices),
  [Free-use terms](https://yandex.com/dev/commercial/doc/en/), [FAQ](https://yandex.com/maps-api/faq)
