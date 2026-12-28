# Google Play release

What to upload and what to answer in Play Console for `uz.robusta.app`. Answers follow what the code does;
**TODO** marks what only the owner can fill in.

## Build

```bash
flutter build appbundle --release   # build/app/outputs/bundle/release/app-release.aab
```

Signed with the upload key named in `android/key.properties` (not in git). **Back up the keystore and its
passwords.** Raise the number after `+` in `pubspec.yaml` for every upload.

After the first upload, open Play Console → App integrity and copy the **app signing key** SHA-256. If the
Firebase or Yandex key is restricted to certain apps or fingerprints, add it there, or push or the map can fail
in the Play version only.

## Store listing

Images: `assets/store/play-store-icon.png` (512×512), `assets/store/play-feature-graphic.png` (1024×500),
`assets/store/play-screenshots/` (phone). Category: Food & Drink. Email: robustauz@gmail.com.
Privacy policy: https://robusta.uz/privacy-policy

### Русский

- **Name:** Robusta: кофе без очереди
- **Short:** Закажите кофе заранее и заберите в кофейне Robusta без очереди.
- **Full:**

> Robusta — приложение сети кофеен Robusta в Узбекистане. Закажите напиток или еду заранее, выберите филиал и
> время и заберите заказ у стойки.
>
> • Меню каждого филиала с ценами и часами работы
> • Выбор филиала на карте и маршрут до него
> • Самовывоз сразу или к удобному времени
> • Статус заказа и уведомление, когда он готов
> • Бонусные баллы за заказы с аккаунтом
> • История заказов
>
> Аккаунт не обязателен: смотреть меню и заказывать можно как гость. Оплата в филиале при получении.
>
> Приложение на русском, узбекском и английском языках.

### O'zbekcha

- **Name:** Robusta: navbatsiz qahva
- **Short:** Qahvani oldindan buyurtma qiling va Robusta'dan navbatsiz olib keting.
- **Full:**

> Robusta — O'zbekistondagi Robusta qahvaxonalari ilovasi. Ichimlik yoki taomni oldindan buyurtma qiling, filial
> va vaqtni tanlang, buyurtmani peshtaxtadan olib keting.
>
> • Har bir filialning menyusi, narxlari va ish vaqti
> • Xaritadan filial tanlash va unga yo'l ko'rsatish
> • Darhol yoki qulay vaqtga olib ketish
> • Buyurtma holati va tayyor bo'lgani haqida bildirishnoma
> • Akkaunt bilan berilgan buyurtmalar uchun bonus ballar
> • Buyurtmalar tarixi
>
> Akkaunt shart emas: menyuni ko'rish va buyurtma berish mehmon sifatida ham mumkin. To'lov filialda,
> buyurtmani olganda.
>
> Ilova o'zbek, rus va ingliz tillarida.

### English

- **Name:** Robusta: skip the queue
- **Short:** Order your coffee ahead and collect it at a Robusta coffee shop.
- **Full:**

> Robusta is the app of the Robusta coffee shops in Uzbekistan. Order a drink or food ahead, choose a branch and a
> time, and collect it at the counter.
>
> • Each branch's menu, prices and opening hours
> • Choose a branch on the map and get directions
> • Collect right away or at a time that suits you
> • Follow your order and get a notification when it is ready
> • Loyalty points for orders placed with an account
> • Order history
>
> No account needed: you can browse and order as a guest. You pay at the branch when you collect.
>
> The app is in Uzbek, Russian and English.

## App content

| Form | Answer |
| --- | --- |
| Privacy policy | https://robusta.uz/privacy-policy |
| Ads | No ads |
| App access | Some features need sign-in. Give the `REVIEW_PHONE` number and `REVIEW_CODE` from the live `server/.env`. Steps: Profile → Sign up or sign in → enter the number → Send code → enter the code. The menu, map and ordering also work without an account. |
| Content rating | Food ordering app: no violence, gambling, drugs or user-to-user communication. |
| Target audience | 13 and over. **TODO: confirm** |
| News, government, financial, health features | No |
| Advertising ID | Not used |

## Data safety

- Collects or shares user data: **Yes**. Encrypted in transit: **Yes**.
- Account creation: phone number with an SMS code.
- Account deletion page: https://robusta.uz/delete-account (also in the app, Profile → Delete account).

| Data type | Required? | Purpose |
| --- | --- | --- |
| Name | Required to order | App functionality |
| Phone number | Optional (guests can order without it) | App functionality, account management |
| Other info (date of birth) | Optional | Personalisation |
| User IDs (account id) | Optional | App functionality, account management |
| Purchase history (orders) | Required to order | App functionality |
| Other user-generated content (order note) | Optional | App functionality |
| Device or other IDs (push token, random device id) | Optional | App functionality |

None is processed only temporarily, and none is sold. The SMS provider and Firebase handle data on our behalf,
which Google does not count as sharing.

**Location:** the app's own code shows it on the phone's map only and never sends it to our server, so our code
does not "collect" it. Yandex publishes no Data safety guidance for MapKit.
**TODO: ask Yandex what MapKit itself collects** and add it here (location, device IDs, diagnostics) if it does.
