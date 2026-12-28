# Mobile app: profile and sign-up changes

> **Update 2026-12-28:** date of birth is **optional** again. `profileComplete` needs only `fullName`, and
> `birthDate` may be left out of `PUT /me/profile`. Where this page says it is required, this note wins.

**Date:** 2026-09-23 · **Affects:** `POST /auth/otp/request`, `POST /auth/otp/verify`, `GET /me`, `GET /session`,
`PUT /me/profile`, and the `PROFILE_INCOMPLETE` check on `/cart` and `/orders`.

The customer profile is now **phone number, name and date of birth**, and nothing else. Email, gender and
preferred branch are removed. Date of birth is now **required**. The OTP request also returns the code in the
response on the dev server so sign-up can be tested without SMS.

Full API reference: [`mobile-api.md`](mobile-api.md).

## What changed

| Area | Before | Now |
| --- | --- | --- |
| Profile fields | `fullName`, `birthDate`, `gender`, `email`, `preferredBranchId` | `fullName`, `birthDate` (phone comes from sign-in) |
| `fullName` | required | required (unchanged) |
| `birthDate` | optional | **required** |
| `profileComplete` | `true` once `fullName` is set | `true` once `fullName` **and** `birthDate` are set |
| `POST /auth/otp/request` response | `ok`, `expiresInSeconds`, `resendAfterSeconds` | same, plus `devCode` **on the dev server only** |

## 1. Profile object

Returned by `GET /me`, `PUT /me/profile`, `GET /session` (as `profile`) and `POST /auth/otp/verify` (as `profile`).

```json
{
  "id": "4a3a7a6f-f918-4363-ab45-ed037f0971c7",
  "phone": "998943210099",
  "fullName": "Aziza Karimova",
  "birthDate": "1998-05-14",
  "profileComplete": true,
  "createdAt": "2026-09-23T17:39:46.984Z"
}
```

- `gender`, `email` and `preferredBranchId` are **no longer returned**. Remove them from the app's model.
- `birthDate` is `null` until the profile is filled in.
- `phone` is digits only and cannot be changed.

## 2. Profile screen — `PUT /me/profile`

Request (both fields required):

```json
{ "fullName": "Aziza Karimova", "birthDate": "1998-05-14" }
```

| Field | Rule | App UI |
| --- | --- | --- |
| `fullName` | 2–80 characters, spaces collapsed | Text field labelled "Name". Printed on order tickets |
| `birthDate` | `YYYY-MM-DD`, a real date, not in the future, year ≥ 1900 | Date picker; send the date part only, no time or time zone |

The phone number is shown read-only (from sign-in). Any other field in the body is ignored. Saving also removes
email, gender and preferred branch from older accounts that had them.

Errors (`400`, show the message next to the form):

| Message | Cause |
| --- | --- |
| `Full name must be between 2 and 80 characters.` | Missing, too short or too long name |
| `Birth date must be a past date written as YYYY-MM-DD.` | Missing, badly formatted or future date |

Remove the email, gender and preferred-branch inputs from the sign-up and profile/edit screens.

## 3. When to show the profile screen

Show it whenever `profileComplete` is `false`, whether it comes from `POST /auth/otp/verify` or from `GET /session` / `GET /me`
at launch.

**Existing accounts:** anyone who saved a name before this change but never gave a birth date now has
`profileComplete: false`. On their next launch or order, the app must send them to the profile screen (prefill the
name they already have). Until they save it, `/cart` and `/orders` answer:

```json
403 { "error": "Complete your profile first.", "code": "PROFILE_INCOMPLETE" }
```

Handle this code on any cart/order call by opening the profile screen, then retrying.

## 4. OTP code in the response (testing only)

On the dev server, `POST /auth/otp/request` returns the code:

```json
{ "ok": true, "expiresInSeconds": 120, "resendAfterSeconds": 60, "devCode": "163549" }
```

- Model it as optional: `devCode: String?`.
- In **debug builds only**, prefill the OTP input with it. The user still taps "Verify".
- Release builds ignore it. In production the field is never sent and the code arrives by SMS.
- Do not log or store it.

```kotlin
if (BuildConfig.DEBUG && res.devCode != null) otpInput.setText(res.devCode)
```

```swift
#if DEBUG
if let code = res.devCode { otpCode = code }
#endif
```

```dart
if (kDebugMode && res.devCode != null) otpController.text = res.devCode!;
```

Rate limits still apply in dev: 1 code per 60 s and 5 per hour per phone, 20 requests per hour per IP.

## 5. Try it

Dev base URL: `http://192.168.0.224:4100/api/app` on a phone on the same Wi-Fi, `http://localhost:4100/api/app` on the iOS
Simulator, `http://10.0.2.2:4100/api/app` on the Android Emulator.

```bash
API=http://192.168.0.224:4100/api/app
PHONE="+998 94 321 00 99"

CODE=$(curl -s $API/auth/otp/request -H 'content-type: application/json' \
  -d "{\"phone\":\"$PHONE\"}" | jq -r .devCode)

TOKEN=$(curl -s $API/auth/otp/verify -H 'content-type: application/json' \
  -d "{\"phone\":\"$PHONE\",\"code\":\"$CODE\"}" | jq -r .token)

curl -s -X PUT $API/me/profile -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"fullName":"Aziza Karimova","birthDate":"1998-05-14"}'
```

## Checklist for the app

- [ ] Remove `gender`, `email`, `preferredBranchId` from the profile model and all screens
- [ ] Profile screen: name + date of birth, both required; phone read-only
- [ ] Date of birth sent as `YYYY-MM-DD`, no future dates in the picker
- [ ] Show the profile screen whenever `profileComplete` is `false`, including for existing accounts
- [ ] Handle `403 PROFILE_INCOMPLETE` on cart/order calls
- [ ] `devCode` optional, used only in debug builds
