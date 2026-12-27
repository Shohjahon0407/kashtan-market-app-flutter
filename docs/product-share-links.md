# Mahsulotni ulashish havolalari

Havola ko‘rinishi: `https://api.beshkashtan.uz/p/<mahsulot-uuid>`.

## Qanday ishlaydi

| Holat | Nima bo‘ladi |
| --- | --- |
| Android, ilova o‘rnatilgan | App Link ilovani ochadi → mahsulot sahifasi joriy ekran ustiga ochiladi |
| Android, ilova yo‘q | Brauzerda mahsulot sahifasi (rasm, nom, narx) → Play (`referrer=share_product=<uuid>`) → birinchi ochilishda shu mahsulot |
| iPhone (hozircha) | Mahsulot sahifasi → App Store. Ilova o‘zi ochilmaydi (pastga qarang) |
| Telegram/WhatsApp | Havola rasm, nom va narx bilan ko‘rinadi (OG teglar) |

## Qayerda nima

- **Backend** `apps/common/product_share.py`: `/p/<uuid>` sahifasi,
  `/.well-known/assetlinks.json`, `/.well-known/apple-app-site-association`.
  Imzo kalitlari `TELEGRAM_OIDC_ANDROID_APPS` sozlamasidan olinadi — yangi kalit
  qo‘shilsa ikkala joy (Telegram login va App Link) birga yangilanadi.
- **Android** `ProductLinkActivity` (manifestda `autoVerify`, faqat `/p/` yo‘li) →
  `MainActivity` → `product_link` kanallari. Install Referrer bir marta o‘qiladi.
- **Dart** `core/platform/product_link_bridge.dart`,
  `features/catalog/domain/product_share.dart`,
  `features/catalog/presentation/shared_product_bootstrap.dart` (`app.dart` da),
  tugma — `widgets/product_share_button.dart`.

Havola hosti uch joyda bir xil bo‘lishi shart: `AppConfig.productShareOrigin`,
manifestdagi `android:host`, backend domeni.

## Chiqarish tartibi

1. Backend deploy (havola sahifasi va `assetlinks.json` paydo bo‘ladi).
2. Ilovaning yangi versiyasi Play’ga. Eski versiyada havola faqat sahifani ochadi.

## Tekshirish (Android)

```
adb shell pm verify-app-links --re-verify uz.beshkashtan.customer
adb shell pm get-app-links uz.beshkashtan.customer      # api.beshkashtan.uz: verified
adb shell am start -a android.intent.action.VIEW \
  -d "https://api.beshkashtan.uz/p/<uuid>" uz.beshkashtan.customer
```

Android 11 va undan eskida tizim havolani ochishdan oldin «qaysi ilova bilan?» deb
so‘rashi mumkin (u yerda barcha `autoVerify` domenlari birga tekshiriladi, Telegram
login domenlari esa har biri faqat bitta kalitni tasdiqlaydi). Android 12+ da
har domen alohida tekshiriladi.

Install Referrer faqat Play orqali o‘rnatishda keladi — APK’ni qo‘lda o‘rnatib
sinab bo‘lmaydi (ichki test treki kerak).

## iOS — qolgan ish

Apple’da Associated Domains yoqilib, yangi provisioning profil GitHub secret’ga
yuklangach (`docs/ios-telegram-login-apple-setup.md`, 1–3-qadamlar):

1. `ios/Runner/Runner.entitlements` → `applinks:api.beshkashtan.uz`.
2. `AppDelegate`da universal link’ni `product_link` kanallariga uzatish va
   `main.dart` da iOS ko‘prigini ulash.
3. O‘rnatilgandan keyin ochish: iOS’da Install Referrer yo‘q — serverda qisqa
   muddatli moslashtirish (havola bosilgan qurilma ↔ birinchi ochilish) kerak.

`apple-app-site-association` fayli backendda allaqachon bor.
