# Mobile app — "order ready" push notifications

When a barista marks an app order **ready** in the staff app, the backend sends a push notification to every
device of the person who placed it — signed-in customer or guest. This guide is what the app has to build.
Endpoints are listed in [`mobile-api.md`](mobile-api.md).

## What the app receives

A normal FCM notification (title and body) with a data payload:

| Field | Value |
| --- | --- |
| `notification.title` | `Your order is ready` |
| `notification.body` | `Order #1121 is ready for pickup at Mill Lane.` |
| `data.type` | `order_status` |
| `data.orderId` | `1121` |
| `data.status` | `ready` |
| `data.branchId` | `mill-lane` |

- Android: high priority, notification channel **`order_status`**, tag `order-<id>`.
- iOS: default sound, `apns-collapse-id` `order-<id>`.

It carries a `notification` block, so when the app is in the background or killed, the **system shows it by itself**.
The app only handles it itself when it is in the foreground, and when the user taps it.

The push is a hint. The order screen still loads the truth from `GET /orders/:id`, and keeps polling while it is open,
because a push can be late or lost.

## 1. Firebase setup

1. Add the Android app (and iOS app, if any) to the Robusta Firebase project and put `google-services.json` in `app/`.
2. Gradle:

```kotlin
// app/build.gradle.kts
plugins { id("com.google.gms.google-services") }
dependencies {
    implementation(platform("com.google.firebase:firebase-bom:<latest>"))
    implementation("com.google.firebase:firebase-messaging")
}
```

3. The backend needs that project's service-account key. Send it to the backend developer out of band (never in a repo
   or chat log); it goes in the server's `FIREBASE_SERVICE_ACCOUNT` env var.

## 2. Device id

Generate a random UUID on first launch and keep it for as long as the app is installed. It is how the server
knows "this phone", and it must not be guessable, so do not use the Android ID or anything derived from the hardware.

```kotlin
object DeviceId {
    fun get(context: Context): String {
        val prefs = context.getSharedPreferences("robusta", Context.MODE_PRIVATE)
        return prefs.getString("device_id", null)
            ?: UUID.randomUUID().toString().also { prefs.edit().putString("device_id", it).apply() }
    }
}
```

## 3. Register the token — `PUT /push/token`

```
PUT /api/app/push/token
Authorization: Bearer <guest or customer token>
{ "deviceId": "3f0c…", "token": "<FCM token>", "platform": "android" }

→ 200 { "ok": true }
```

| Status | Meaning |
| --- | --- |
| 200 | Saved. Calling it again with the same values is harmless |
| 400 | `deviceId` (8–200 chars: letters, digits, `. _ : -`), `token` or `platform` (`android` / `ios`) missing or wrong |
| 401 | No token or an expired one: get a guest token, then register again |

The server keeps **one FCM token per device** and attaches it to whoever's bearer token sent it. So call it:

| When | Why |
| --- | --- |
| On app start, once a bearer token exists | Keeps the token fresh |
| In `onNewToken` | Firebase rotated the token |
| Right after `POST /auth/otp/verify` | Not strictly needed (the server moves the guest's devices to the account), but harmless and keeps things simple |
| Right after logout or account deletion, with the **new guest token** | Logout removes the account's devices on the server, so this device would get nothing until it registers again |

```kotlin
@Serializable
data class PushTokenBody(val deviceId: String, val token: String, val platform: String = "android")

interface RobustaApi {
    @PUT("push/token") suspend fun registerPush(@Body body: PushTokenBody)
    @HTTP(method = "DELETE", path = "push/token", hasBody = true)
    suspend fun unregisterPush(@Body body: Map<String, String>)
}

class PushRegistrar(private val api: RobustaApi, private val context: Context) {
    suspend fun register(fcmToken: String? = null) {
        val token = fcmToken ?: FirebaseMessaging.getInstance().token.await()
        runCatching { api.registerPush(PushTokenBody(DeviceId.get(context), token)) }
            .onFailure { Log.w("push", "register failed, will retry next launch", it) }
    }
}
```

Register only when a bearer token exists. On first launch that means after `POST /auth/guest`.
A failed registration is not an error for the user: try again next launch.

## 4. Stop notifications — `DELETE /push/token`

```
DELETE /api/app/push/token
Authorization: Bearer <token>
{ "deviceId": "3f0c…" }
→ 200 { "ok": true }
```

Use it if the app has a "notifications off" switch. Nothing else needs it: logout and account deletion already clear
the account's devices on the server.

## 5. Notification permission and channel

- Android 13+: ask for `POST_NOTIFICATIONS` at a moment that makes sense, e.g. right after the first order is placed
  ("Get a notification when your coffee is ready?"). If the user declines, polling still shows the status.
- Create the channel at app start. The id must be exactly `order_status`, or Android 8+ drops the notification into a
  fallback channel:

```kotlin
val channel = NotificationChannel("order_status", "Order status", NotificationManager.IMPORTANCE_HIGH)
    .apply { description = "Tells you when your order is ready" }
context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
```

## 6. Receive it

```kotlin
class RobustaMessagingService : FirebaseMessagingService() {

    override fun onNewToken(token: String) {
        // Only if signed in or holding a guest token; otherwise register after POST /auth/guest.
        if (session.hasToken()) appScope.launch { pushRegistrar.register(token) }
    }

    // Called only while the app is in the foreground (a notification message in the background
    // is shown by the system and never reaches here).
    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["type"] != "order_status") return
        val orderId = message.data["orderId"] ?: return
        orderEvents.tryEmit(orderId)          // refresh the order/history screens if they are open
        if (!orderScreen.isShowing(orderId)) {
            showNotification(message.notification?.title, message.notification?.body, orderId)
        }
    }
}
```

```xml
<!-- AndroidManifest.xml -->
<service android:name=".push.RobustaMessagingService" android:exported="false">
    <intent-filter><action android:name="com.google.firebase.MESSAGING_EVENT" /></intent-filter>
</service>
<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id"
           android:value="order_status" />
```

When showing it yourself in the foreground, use `order-<orderId>` as the notification tag so a repeat replaces the
first one instead of stacking.

## 7. Tapping it

When the system shows the notification in the background, a tap opens the launcher activity with the `data` fields as
intent extras. Read them there and go to the order:

```kotlin
override fun onCreate(savedInstanceState: Bundle?) {
    super.onCreate(savedInstanceState)
    intent.getStringExtra("orderId")?.takeIf { intent.getStringExtra("type") == "order_status" }
        ?.let { navigator.openOrder(it) }
}
override fun onNewIntent(intent: Intent) { super.onNewIntent(intent); /* same as above */ }
```

Open the order with `GET /orders/:id`. A `404` means the order is not this token's (for example, after signing out):
show the orders list instead.

## iOS (if/when built)

Enable Push Notifications + Background Modes → Remote notifications, upload the APNs key to Firebase, set
`Messaging.messaging().delegate`, and register with `"platform": "ios"`. The payload above already has the APNs
sound and collapse id; tap handling goes in `userNotificationCenter(_:didReceive:)`.

## Testing against the dev server

The dev server does not talk to Firebase (`PUSH_PROVIDER=console`); it prints the push it would send:

```
[push:dev] to 1 device(s): Your order is ready — Order #1121 is ready for pickup at Mill Lane. { type: 'order_status', orderId: '1121', status: 'ready', branchId: 'mill-lane' }
```

1. Launch the app → check the device registered (`PUT /push/token` → 200).
2. Place an order.
3. Staff app (`http://localhost:5183`, `+998 90 111 22 01` / `parol123`) → mark the ticket **Ready**.
4. The server log shows the line above, `1 device(s)`. `0 device(s)` or no line means the app did not register.

To get a real notification on the phone, the backend runs with `PUSH_PROVIDER=fcm` and the service-account key.
You can also send a test message from Firebase Console → Messaging using the device's FCM token, with the data fields
from the table at the top, to check the display and the tap handling on their own.

## Where this lives in the app

The app is Flutter, so the Kotlin above maps onto `firebase_messaging` +
`flutter_local_notifications`. No `FirebaseMessagingService` is declared: the plugin brings its own, and
`main.dart` registers `firebaseMessagingBackgroundHandler` before `runApp`.

| Step | Here |
| --- | --- |
| Device id | `lib/core/notifications/device_id.dart` — 32 random hex characters in `SharedPreferences` |
| The payload | `lib/core/notifications/order_push.dart` — `OrderPush.parse` drops anything that is not `order_status` |
| Channel, permission, token, foreground notification | `lib/core/notifications/notification_service.dart` |
| `PUT`/`DELETE /push/token` | `lib/data/repositories/push_repository.dart` |
| When to register, and what an arriving or tapped push does | `lib/state/push_state.dart` (`PushController`) |
| Opening the order a tap asked for | `lib/features/shell/main_shell.dart` |
| Asking for permission after the first order, 404 → history | `lib/features/orders/order_detail_screen.dart` |
| The "off" switch | `lib/features/profile/profile_screen.dart` (Profile → Order ready alerts) |

Two things worth knowing:

- **Registration follows the session, not the screen.** `PushController` watches the session status and
  re-registers on every change of hands (first guest token, sign-in, the fresh guest token after
  logout or deletion), so no call site has to remember to.
- **iOS shows its own foreground banner** (`setForegroundNotificationPresentationOptions`), so the app only
  builds the notification itself on Android. That is also why "don't notify over the open order screen"
  is Android-only.

Widget tests cover all of it in `test/push_test.dart`; `test/fake_push.dart` stands in for Firebase and the
notification plugin, and `FakeApi` serves both endpoints with the server's own validation.

## Checklist

- [x] `google-services.json` added, `firebase-messaging` dependency, service declared in the manifest
- [x] Random device id stored on first launch
- [x] `PUT /push/token` after getting a guest token, on each start, in `onNewToken`, after sign-in, and after logout/delete with the new guest token
- [x] `order_status` channel created; default channel set in the manifest
- [x] `POST_NOTIFICATIONS` asked for at a sensible moment on Android 13+
- [x] Background: the system notification appears; tapping opens that order
- [x] Foreground: the open order screen updates; otherwise a local notification is shown
- [x] Order screen still polls `GET /orders/:id`; push is not the only source of status

The last three are ticked for the app's side of them, which the widget tests cover. What only a phone can
show — the OS actually drawing the notification, and the tap arriving from a killed app — still wants the
run-through under [Testing against the dev server](#testing-against-the-dev-server).
