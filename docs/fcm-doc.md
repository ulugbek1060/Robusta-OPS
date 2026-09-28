# FCM push-wake — backend quick checklist

Short version of `docs/fcm-push-wake-spec.md` — read that one for the reasoning, this one for
"what to build." Client side is already done and waiting on this.

## 0. Prerequisites (do first, nothing below works without these)

- [ ] **Service-account key** — already generated for the `quadrix-trucker` Firebase project
  (`firebase-adminsdk-fbsvc@quadrix-trucker.iam.gserviceaccount.com`). It will be handed to you
  **out of band** (Slack DM / secret manager — never as a repo file). Load it into your Admin SDK
  via a secret, not a path inside this repo.
- [ ] **Confirm Cloud Messaging API (V1) is enabled** for `quadrix-trucker` in Google Cloud
  Console → APIs & Services.

## 1. Build: token registration endpoint

```
POST /api/tablet/push/register-token/
Authorization: Bearer <access-token>

{ "device_id": "...", "fcm_token": "..." }

→ { "status": "success", "data": null, "message": "Push token registered.", "errors": null }
```

- One `fcm_token` per `device_id`, overwrite on every call (no history).
- App calls this at sign-in and on every token rotation — nothing else to coordinate.

## 2. Build: staleness job (runs every 5–10 min)

Select devices where: `fcm_token` is set, `tracking_enabled` true, last accepted
`POST /api/tablet/location/` is **> 45 minutes ago**. Don't re-push a device more than once every
45 minutes.

**45, not 20:** the app's cadence is adaptive — 5 minutes while moving, backing off to 30 while
parked. A tablet reporting every 30 minutes is healthy; a 20-minute threshold would page every
parked vehicle in the fleet. See `fcm-push-wake-spec.md` §5.

## 3. Build: the push itself

Data-only, high priority, via Admin SDK:

```python
messaging.send(messaging.Message(
    token=device.fcm_token,
    data={
        "type": "wake_tracking",
        "device_id": device.device_id,
        "sent_at": now_iso,
    },
    android=messaging.AndroidConfig(priority="high"),
))
```

No `notification` field — must stay `data`-only or the app never sees it while backgrounded.

## 3b. Build: force-logout push (separate from the staleness job)

Same send call, different `type`, fired on demand from whatever admin action ends a device's
session (removing/reassigning a tablet) — not from the periodic job:

```python
messaging.send(messaging.Message(
    token=device.fcm_token,
    data={"type": "force_logout", "device_id": device.device_id, "sent_at": now_iso},
    android=messaging.AndroidConfig(priority="high"),
))
```

The client wipes the session and shows a one-time sign-out notice, no repeating reminder. If you
want the user to *not* be paged, this is already how it works — nothing extra needed on your end.

## 4. Build: dead-token cleanup

On `messaging.UnregisteredError` (or equivalent for your SDK), set that device's `fcm_token` to
null immediately. The app re-registers on its own next time it starts — nothing else to do.

## Open decisions (your call, ping app side if it affects the endpoint)

- Where `fcm_token` lives (new column vs. separate table).
- Whether logout should clear the token or leave it.
