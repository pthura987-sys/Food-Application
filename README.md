# Food Ordering App

Flutter နှင့် Firebase အသုံးပြုထားသော food ordering application ဖြစ်ပါသည်။
Customer များသည် မီနူးကြည့်ခြင်း၊ အစားအသောက်ရှာဖွေခြင်း၊ cart ထဲသို့ထည့်ခြင်းနှင့်
order တင်ခြင်းများ ပြုလုပ်နိုင်ပြီး shop/admin များသည် order နှင့် payment များကို
စီမံနိုင်ပါသည်။

## အဓိက Features

### Authentication
- Email/password ဖြင့် sign up နှင့် sign in
- Firebase Authentication မှ auth state အလိုအလျောက် စစ်ဆေးခြင်း
- Login လုပ်ထားသူကို Home page သို့၊ မဟုတ်သူကို Login page သို့ ခွဲပေးခြင်း
- Username၊ email၊ password validation
- Sign out
- Customer အသစ်ကို `users` collection ထဲတွင် သိမ်းဆည်းခြင်း

### Home နှင့် Menu
- Home, Menu, Contact နှင့် About navigation
- Menu ကို Firestore မှ အချိန်နှင့်တစ်ပြေးညီ ဖတ်ရှုခြင်း
- Admin/Shop သည် menu item များကို ကြည့်ခြင်း၊ ထည့်ခြင်း၊ ပြင်ခြင်းနှင့် ဖျက်ခြင်း ပြုလုပ်နိုင်ခြင်း
- Admin/Shop အတွက် cart/order တင်ခြင်းကို ပိတ်ထားခြင်း
- အစားအသောက် category များ: Fast Food, Chicken, Asian Food, Dessert, Japanese Food
- အစားအသောက်အမည်၊ category သို့မဟုတ် description ဖြင့် search လုပ်ခြင်း
- Category တစ်ခုကို filter လုပ်ပြီး ရှာဖွေနိုင်ခြင်း
- Food detail page တွင် အမည်၊ category၊ price၊ description နှင့် emoji icon ပြသခြင်း
- Quantity တိုး/လျှော့ပြီး cart ထဲသို့ထည့်နိုင်ခြင်း

### Cart နှင့် Delivery
- အသုံးပြုသူတစ်ဦးချင်းစီ၏ cart ကို Firestore သို့ online သိမ်းဆည်းခြင်း
- Cart item quantity, unit price နှင့် total price အလိုအလျောက် တွက်ချက်ခြင်း
- Cart ထဲမှ item များကို ဖျက်နိုင်ခြင်း
- Phone number နှင့် delivery address ထည့်ပြီး order တင်နိုင်ခြင်း
- အသုံးပြုသူ၏ phone နှင့် address ကို နောက်တစ်ခါအတွက် Firestore တွင် သိမ်းဆည်းခြင်း
- Cart အိုင်တမ်များကို order တင်ပြီးနောက် batch ဖြင့် ဖျက်ခြင်း

### Order Management
- Customer များသည် မိမိ၏ order များသာကြည့်နိုင်ခြင်း
- Admin/Shop များသည် customer order အားလုံးကို ကြည့်နိုင်ခြင်း
- Shop အနေဖြင့် order အားလုံးကို accept လုပ်နိုင်ခြင်း
- Shop အနေဖြင့် item တစ်ခုချင်း reject/restored ပြုလုပ်နိုင်ခြင်း
- Rejected item များအတွက် reject reason ထည့်နိုင်ခြင်း
- Accepted item များ၏ စုစုပေါင်းနှင့် အခြေအနေကို အလိုအလျောက် ပြင်ဆင်ခြင်း
- Order အားလုံးကို ဖျက်နိုင်ခြင်း

### Payment
- Shop accept လုပ်ပြီးမှ customer သည် payment ရွေးချယ်နိုင်ခြင်း
- Customer app ဖွင့်ထားပြီး online ဖြစ်နေစဉ် order accept လုပ်ပါက payment ရွေးချယ်ရန် dialog အလိုအလျောက်ပေါ်ခြင်း
- Payment options:
  - KBZPay
  - WavePay
  - Cash on Delivery
- Admin သတ်မှတ်ထားသော KBZPay/WavePay account သို့ external wallet app မှ manual transfer ပြုလုပ်နိုင်ခြင်း
- Transaction note/last digits မှတ်တမ်းထည့်ခြင်း
- Customer သည် Home page မှ Payment History ကို တိုက်ရိုက်ကြည့်နိုင်ခြင်း
- Admin/Shop သည် payment history အားလုံးကို၊ customer သည် မိမိ၏ payment history ကိုသာ ကြည့်နိုင်ခြင်း
- Wallet transfer များကို Admin/Shop က ကိုယ်တိုင်စစ်ဆေးပြီးမှ Paid အဖြစ် အတည်ပြုခြင်း
- App ပိတ်ထားချိန် သို့မဟုတ် background တွင် push alert ပေးရန် Firebase Cloud Messaging/Functions ထပ်လိုအပ်ခြင်း
- Payment status: `Awaiting Admin Approval`, `Ready to Pay`,
  `Pending Verification`, `Unpaid (COD)` နှင့် `Paid`
- Admin/Shop အနေဖြင့် payment ကို `Paid` အဖြစ် mark လုပ်နိုင်ခြင်း
- Customer/admin အတွက် payment history ကြည့်ရှုနိုင်ခြင်း

## အသုံးပြုထားသော Packages

| Package | အသုံးပြုချက် |
| --- | --- |
| `android_intent_plus` | Android တွင် KBZPay/WavePay app ကို တိုက်ရိုက်ဖွင့်ခြင်း |
| `firebase_core` | Firebase project initialize လုပ်ခြင်း |
| `firebase_auth` | Email/password authentication |
| `cloud_firestore` | Users, cart, orders နှင့် payment data |
| `url_launcher` | KBZPay/WavePay app ဖွင့်ခြင်း |
| `material_ui` | Additional Material UI package |
| `cupertino_icons` | iOS-style icons |

## Project Structure

```text
lib/
├── main.dart                 # App initialization, theme နှင့် auth gate
├── firebase_options.dart     # FlutterFire-generated Firebase configuration
└── screens/
    ├── login_page.dart       # Sign up/sign in
    ├── home_page.dart        # Home, menu, search, cart နှင့် order placement
    ├── food_detail_page.dart # Food detail နှင့် quantity selection
    └── orders_page.dart      # Customer/admin orders နှင့် payment management
```

## လိုအပ်ချက်များ

- Flutter SDK
- Dart SDK
- Firebase project
- Android, iOS, Web, Windows သို့မဟုတ် Linux emulator/device
- Firebase Authentication တွင် Email/Password provider ဖွင့်ထားခြင်း
- Firestore database ဖွင့်ထားခြင်း

Project အတွက် Dart SDK constraint ကို `pubspec.yaml` တွင် `^3.14.0` အဖြစ် သတ်မှတ်ထားပါသည်။

## Firebase Setup

1. Firebase Console တွင် project တစ်ခု ဖန်တီးပါ။
2. Email/Password authentication ကို ဖွင့်ပါ။
3. Cloud Firestore database ကို ဖွင့်ပါ။
4. Android/iOS/Web app များကို Firebase project ထဲသို့ ထည့်ပါ။
5. FlutterFire CLI ကို အသုံးပြု၍ platform configuration ကို အပ်ဒိတ်လုပ်ပါ။

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Firebase configuration ကို `lib/firebase_options.dart` တွင် သိမ်းထားသည်။
Project ကို မိမိ Firebase project ထဲသို့ အသုံးပြုလိုပါက ထို configuration ကို
`flutterfire configure` ဖြင့် ပြန်ထုတ်ရမည်။

> ⚠️ Production app တွင် Firebase API keys များကို source ကိုယ်တိုင် မဖျောက်ထားနိုင်သော်လည်း
> Firebase Security Rules နှင့် Authentication rules ကို တင်းကျပ်စွာ သတ်မှတ်ထားရပါမည်။

## Firestore Data Structure

### `users/{uid}`

```text
uid
username
email
phone
deliveryAddress
role                 # customer / admin / shop
createdAt
lastLogin
```

### `users/{uid}/cart/{cartItemId}`

```text
name
category
price
unitPrice
quantity
totalPrice
icon
userId
addedAt
```

### `orders/{orderId}`

```text
userId
userEmail
phone
deliveryAddress
items
totalAmount
status
paymentMethod
paymentStatus
paymentNote
rejectReason
createdAt
updatedAt
paidAt
paymentSubmittedAt
```

### `menu/{menuItemId}`

```text
name
category
price
unitPrice
description
icon
createdAt
updatedAt
```

Menu collection ဗလာဖြစ်နေချိန် Admin/Shop ပထမဆုံးဝင်ပါက မူလ menu item များကို
`appSettings/menuInitialization` မှတ်တမ်းဖြင့် တစ်ကြိမ်သာ အလိုအလျောက်
စတင်ထည့်သွင်းပေးမည်။

### `appSettings/paymentAccounts`

```text
KBZPay.accountName
KBZPay.phone
WavePay.accountName
WavePay.phone
updatedAt
```

Admin/Shop သည် Menu စာမျက်နှာရှိ wallet icon မှ ဤ account အချက်အလက်များကို
သတ်မှတ်နိုင်သည်။ အချက်အလက်မသတ်မှတ်ရသေးသော wallet ကို customer payment ရွေးချယ်မှုတွင်
မပြပါ။ လက်ရှိ wallet integration သည် manual transfer နှင့် admin verification ဖြစ်ပြီး
အလိုအလျောက်ငွေလက်ခံအတည်ပြုသော payment gateway မဟုတ်ပါ။

`items` array တစ်ခုချင်းတွင် အောက်ပါ field များပါဝင်သည်။

```text
name
category
icon
unitPrice
quantity
totalPrice
rejected
rejectReason
```

## Admin/Shop Role သတ်မှတ်နည်း

Admin သို့မဟုတ် shop order နှင့် payment စီမံခန့်ခွဲရန်
Firestore မှ `users/{uid}` document တွင် အောက်ပါ role များထည့်ပါ။

```text
role: "admin"
```

သို့မဟုတ်

```text
role: "shop"
```

Role မရှိသော အသုံးပြုသူကို customer အဖြစ် ယူဆပါသည်။

## Dependencies Install နှင့် Run

```bash
cd food_ordering_app
flutter pub get
flutter run
```

Android emulator သို့မဟုတ် ချိတ်ဆက်ထားသော device ကို အသုံးပြုရန်:

```bash
flutter devices
flutter run -d <device-id>
```

## Build

```bash
# Android APK
flutter build apk

# Android App Bundle
flutter build appbundle

# Web
flutter build web
```

## Test

```bash
flutter test
flutter analyze
```
