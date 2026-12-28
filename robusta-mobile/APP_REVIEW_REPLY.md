# Reply to App Review: Robusta App 1.0.0 (5)

Guideline 2.1, Information Needed (New App Submission).

> Before sending: replace every **TODO**, and delete this note and the notes in *italics*.

---

Hello,

Thank you for reviewing Robusta App. The information you asked for is below, and a screen recording from a
physical iPhone is attached.

- Recording: **TODO: attach the file or a link**
- Device and iOS version used: **TODO**

## 1. Screen recording: shot list

*Record on a real iPhone with build 5, newly installed. Switch the app to English first (step 2). Record while
a branch is staffed, so an employee can accept the order within 2 minutes.*

1. Tap the app icon and let the launch animation finish.
2. On the welcome screen, open the language menu (top right) and choose **English**.
3. Tap **Terms** and **Privacy policy** to show that they open, returning to the app each time.
4. Tap **Look around without an account**. The home screen opens with no sign-in.
5. Scroll the menu, open a drink, choose its options and add it to the order.
6. Tap the map button (top right on home), choose a branch, show its hours, address and **Directions**,
   then tap **My location** and show the iOS location permission request.
7. Open **Cart**, choose the pickup branch and pickup time, enter a name, and show **Pay at the branch**.
8. Swipe **Place order**. Show the "waiting for the café" screen.
9. Tap **Notify me** and show the iOS notification permission request.
10. Show the order being accepted, then ready.
11. Open **Profile → Sign up or sign in**. Enter the demo phone number and code.
12. If the profile screen appears, enter a name, leave the optional date of birth empty, and continue.
13. Show **Profile → Order history**, **Payment**, **Language** and **Help**.
14. Tap **Profile → Delete account**, confirm, and show that the app returns to guest mode.

## 2. Purpose, audience and value

Robusta App is the ordering app of Robusta, a chain of coffee shops in Uzbekistan.

- **Purpose:** customers browse the menu, order drinks and food ahead, choose a branch and pickup time, and
  collect the order at the counter.
- **Target audience:** customers of Robusta coffee shops in Uzbekistan. The app is not directed at children
  under 13.
- **Problem solved:** customers do not have to queue to order, and can see each branch's menu, prices and
  opening hours before they go.
- **Value:** order ahead, choose when to collect, follow the order's status, and see past orders. Orders placed
  with an account earn loyalty points at the branch.

## 3. How to access the main features

The app opens in Russian. To switch to English, use the language menu at the top right of the welcome screen, or
**Profile → Language** (Профиль → Язык).

**Without an account.** Tap **Look around without an account**. The menu, branch map, cart, ordering and order
tracking all work as a guest.

**With an account.** Accounts use a phone number and a 6-digit SMS code. Because these SMS messages may not
reach phone numbers outside Uzbekistan, we provide a demo account that uses a fixed code. No SMS is sent for it.

- Demo phone number: **TODO**
- Demo code: **TODO**
- Steps: **Profile → Sign up or sign in**, enter the number, tap **Send code**, enter the code. A code is valid
  for 2 minutes after tapping **Send code**; a new one can be requested after 60 seconds, up to 5 times an hour.

**Placing an order.** Orders go to a real coffee shop, where an employee has 2 minutes to accept them. If nobody
accepts in time, the order is cancelled, the app says so, and the items return to the cart. This is the intended
behaviour. Branches are staffed at these times (Tashkent, UTC+5): **TODO: confirm hours for each branch**.
Arrangement for accepting orders during review: **TODO**.

**Deleting an account.** **Profile → Delete account**. This deletes the account on our server, along with the
cart and notification registrations, and signs the user out on all devices. Order records and the branch's
loyalty record are kept by the store, as the confirmation message and our privacy policy explain.

## 4. External services

| Service | Used for |
| --- | --- |
| Robusta server (robusta.uz) | Our own backend: menu, branches, cart, orders and accounts |
| Eskiz (eskiz.uz) | Sending SMS sign-in codes. **TODO: confirm it is active in production** |
| Google Firebase Cloud Messaging | Order-status push notifications |
| Yandex MapKit | The map of coffee shops |
| Google Fonts | Downloading the app's fonts |

**Directions** opens Yandex Maps if installed, otherwise Google Maps, outside the app.

The app has no payment processor, no third-party sign-in, no analytics or advertising SDK, no tracking and no AI
features. If the user taps **My location** on the branch map and allows it, the app shows their position on the map.
The position is used on the device only and is never sent to our server or stored.

## 5. Regional differences

The app has the same features and content in every region. There is no region-specific behaviour. It is available
in Uzbek, Russian and English. All coffee shops are in Uzbekistan and prices are in Uzbek soʻm, so orders can
only be collected there. Menus and prices can differ between branches.

App Store availability: **TODO: list the countries selected in App Store Connect**

## 6. Regulated industry and third-party material

The app does not offer services in a regulated field such as banking, health, gambling or cryptocurrency. It sells
coffee, tea, food and packaged coffee from our own shops.

- Business registration or food-service permits, if requested: **TODO**
- Right to use the Robusta name and logo: **TODO: confirm**
- Rights to the menu photos and the welcome-screen video: **TODO: confirm**
- Maps are shown through the official Yandex MapKit SDK.

## 7. In-App Purchases

There are no In-App Purchases, subscriptions, or paid digital content or features. Everything sold is a physical
product. Customers pay at the branch when they collect the order. The app does not take payments.

Please let us know if you need anything else.

Kind regards,
**TODO: name and contact details**
