# Mobile app: branches on a map

**Date:** 2026-11-16 · **Status:** implemented (needs the API keys, see Setup) · **API changes:** none (branches already carry `lat` / `lng`)

A full-screen Google map showing every branch as a pin. Tapping a pin shows the branch's card: name,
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

**Decision: Google Maps.** It costs nothing for this use (showing a few pins), has no user cap that
could block the app as it grows, and uses the official plugin. Yandex has somewhat better local detail,
but the free tier is small, and getting blocked for going over it would take the section down. We don't
need Yandex's map for directions either: the **Directions** button can open the Yandex Maps / Yandex Go
app if it's installed (see below), which is what many local users prefer anyway.

> Don't set a `cloudMapId` on the map. Maps loaded with a Map ID are billed per load (about $7 per 1,000).
> Style the map with a JSON style (`GoogleMap.style`) instead. That's free.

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
- The camera fits all pins (`newLatLngBounds`, 64 px padding). With one pin, zoom 15.
- On open, the cart's branch is preselected if it has a location.
- Tap a pin: the camera centres on it and its card slides up. Tap the map to close the card.
- Card: logo, name, open until / opens at, address, **Directions** and **Open branch**
  (`openBranch(context, branch)`).
- **Directions:** opens `yandexmaps://maps.yandex.ru/?rtext=~{lat},{lng}&rtt=auto` when Yandex Maps is
  installed, otherwise `https://www.google.com/maps/dir/?api=1&destination={lat},{lng}`.
- Map style: a small JSON style hides other businesses' POIs. It's free, unlike a cloud Map ID.
- No location permission is requested. A "my location" button can come later.
- If no branch has coordinates, the screen shows "No branch has a location on the map yet."

Strings (`lib/core/i18n/strings.dart`): `branchesOnMap`, `branchesOnMapSubtitle`, `directions`,
`openBranchPage`, `mapNoBranches`, `showAllBranches`.
Icons (`lib/core/app_icons.dart`): `map`, `directions`, `fitAll`.

## Setup

The code reads the keys from untracked files, so nothing secret goes into git. **Without a key, the map
is grey.**

1. **Google Cloud console:** create a project, enable **Maps SDK for Android** and **Maps SDK for iOS**.
   A billing account must be attached even though this usage is $0. Set a budget alert at $1.
2. **Create two API keys** and restrict them:
   - Android key → Android apps → package `uz.robusta.app` + the SHA-1 of the debug **and** release
     (Play App Signing) certificates (`cd android && ./gradlew signingReport`).
   - iOS key → iOS apps → bundle ID `uz.robusta.app`.
   Restrict each key to its one API.
3. **Android:** add to `android/local.properties` (already gitignored):
   ```
   MAPS_API_KEY=AIza...
   ```
   On CI, pass `-PMAPS_API_KEY=...` instead. `build.gradle.kts` feeds the key into the manifest's
   `com.google.android.geo.API_KEY`.
4. **iOS:** `cp ios/Flutter/Secrets.xcconfig.example ios/Flutter/Secrets.xcconfig` (gitignored) and set
   `MAPS_API_KEY = AIza...`. `Info.plist` → `GMSApiKey` → `AppDelegate` calls `GMSServices.provideAPIKey`.

Already done in the project:

- `google_maps_flutter` in `pubspec.yaml`.
- iOS deployment target raised to **15.0** (app, Podfile, and every pod via `post_install`). Current
  Xcode rejects anything lower.
- `yandexmaps` / `https` in `LSApplicationQueriesSchemes` (iOS) and `<queries>` (Android), so the
  Directions check works.

## Files

| File | Change |
| --- | --- |
| `pubspec.yaml` | `google_maps_flutter` |
| `lib/features/branches/branch_marker.dart` | **new**: draws the avatar-with-arrow pins |
| `lib/features/branches/branches_map_screen.dart` | **new**: full-screen map, branch card, `openBranchesMap()` |
| `lib/features/home/home_screen.dart` | header coffee button → map button |
| `lib/features/profile/profile_screen.dart` | "Branches on the map" row |
| `lib/core/i18n/strings.dart`, `lib/core/app_icons.dart` | new strings and icons |
| `android/app/build.gradle.kts`, `AndroidManifest.xml` | API key placeholder, `<queries>` |
| `ios/Runner/AppDelegate.swift`, `Info.plist`, `Flutter/*.xcconfig`, `Podfile`, `project.pbxproj` | API key, URL schemes, iOS 15 |

## Checks before release

- [ ] The map renders on a **release** build on Android (a wrong SHA-1 shows a grey map).
- [ ] No Map ID is set anywhere. Maps Platform billing shows $0 after a day of testing.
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
