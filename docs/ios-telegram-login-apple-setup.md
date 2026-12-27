# iPhone’da «Telegram orqali kirish» — Apple va BotFather sozlamalari

Bu hujjat iPhone ilovasida «Telegram orqali kirish» ishlashi uchun **Apple Developer
akkauntida** va **@BotFather**’da qo‘lda bajariladigan ishlarni tushuntiradi. Har
qadamda **nima qilinadi** va **nima uchun kerakligi** yozilgan.

Kod tomoni (ilova, backend) alohida qilinadi. U yerda kerak bo‘ladigan ikkita
qiymat shu hujjatdagi qadamlardan chiqadi:

1. BotFather beradigan **App URL** (`https://app…-login.tg.dev`).
2. Qayta yaratilgan **App Store provisioning profili** (`.mobileprovision` fayl).

> Bu jarayonda Apple’dan **yangi kalit, parol yoki sertifikat olinmaydi**. Mavjud
> Distribution sertifikati va App Store Connect API kaliti o‘zgarmaydi.
> Telegram’ning Client Secret’i ham kerak emas.

---

## 0. Umumiy tushuncha: nega bularning hammasi kerak?

Telegram orqali kirish oqimi:

1. Mijoz ilovada «Telegram orqali kirish»ni bosadi → Telegram ilovasi ochiladi.
2. Telegram’da «Log In» bosiladi.
3. Telegram mijozni **havola orqali** bizning ilovaga qaytaradi:
   `https://app…-login.tg.dev/...?code=...`
4. Ilova shu `code`ni serverga beradi, server Telegram’dan tasdiqlatib, mijozni kiritadi.

3-qadam eng muhim joy. Bu oddiy `https://` havola. iPhone uni **brauzerda emas,
aynan bizning ilovada** ochishi uchun Apple’ning **Universal Links** mexanizmi kerak.
U uch tomonning kelishuvi bilan ishlaydi:

| Tomon | Nima beradi | Kim sozlaydi |
|---|---|---|
| Domen (`app…-login.tg.dev`) | `apple-app-site-association` fayli: «bu domen havolalarini `BWGMNHC5FG.uz.beshkashtan.customer` ilovasi ochadi» | **Telegram** o‘zi joylaydi (BotFather’da Bundle ID + Team ID berilgach) |
| Ilova | «men shu domen havolalarini ochaman» degan yozuv (entitlement) | **Kod** (`Runner.entitlements`) |
| Apple | ilovaga bu yozuvni qo‘yishga ruxsat (App ID’dagi imkoniyat + imzo profili) | **Apple Developer akkaunti** — shu hujjat |

Uchalasidan biri yetishmasa, Telegram’dan qaytish havolasi Safari’da ochiladi va
ilova kirish kodini ololmaydi.

Bu xavfsizlik uchun ham muhim. Faqat bizning imzomiz bilan imzolangan ilova shu
havolani qabul qiladi. Boshqa ilova o‘zini «Besh Kashtan» deb ko‘rsatib, kirish kodini
tutib ololmaydi.

---

## 1. Apple Developer: App ID’da «Associated Domains» imkoniyatini yoqish

### Nima uchun

Apple ilovaga Universal Links ishlatishni (`com.apple.developer.associated-domains`
entitlement) faqat App ID’da **Associated Domains** imkoniyati yoqilgan bo‘lsa
ruxsat beradi. Yoqilmagan bo‘lsa, entitlement qo‘shilgan ilova imzolanmaydi: CI
build’i «Provisioning profile doesn’t include the Associated Domains entitlement»
xatosi bilan yiqiladi.

Bu yerda **domen yozilmaydi**. Domen ro‘yxati ilova kodida (entitlements faylida)
turadi. Apple’da faqat «bu ilova umuman Associated Domains ishlatishi mumkin»
degan ruxsat yoqiladi.

### Qadamlar

1. <https://developer.apple.com/account> ga **Account Holder** yoki **Admin** huquqli
   Apple ID bilan kiring.
2. **Certificates, IDs & Profiles** → chap menyuda **Identifiers**.
3. Ro‘yxatdan **`uz.beshkashtan.customer`** (Besh Kashtan) App ID’ni oching.
   - `uz.beshkashtan.customer.RunnerTests` yoki boshqa ID’larni **emas**.
4. **Capabilities** ro‘yxatidan **Associated Domains**ni toping va belgilang (☑).
   - Yonida «Configure» tugmasi yo‘q, sozlanadigan narsa yo‘q.
5. **Push Notifications** va boshqa **mavjud belgilarga tegmang**. Ilova push
   bildirishnomalarini ishlatadi, belgini olib tashlash ularni buzadi.
6. Yuqori o‘ngdagi **Save** → «Modify App Capabilities» oynasida **Confirm**.

### Natija

App ID’da Associated Domains yoqildi. Shu daqiqadan boshlab shu App ID’ga bog‘langan
provisioning profillar **Invalid** holatiga o‘tadi. Bu normal holat, 2-qadamda
tuzatiladi.

---

## 2. Apple Developer: App Store provisioning profilini qayta yaratish

### Nima uchun

**Provisioning profile** — Apple imzolagan fayl. Unda quyidagilar yozilgan:

- qaysi ilova (Bundle ID);
- qaysi jamoa (Team ID);
- qaysi sertifikat bilan imzolash mumkinligi;
- ilova **qaysi imkoniyatlardan** (entitlements) foydalanishi mumkinligi.

Profil yaratilgan paytdagi imkoniyatlar ro‘yxatini «muzlatib» saqlaydi. Eski
profilda Associated Domains yo‘q. Shuning uchun App ID o‘zgargach u bekor bo‘ladi va
**yangisi yaratilishi shart**. Yangi profilga Associated Domains ruxsati kiradi.

Bizning App Store’ga chiqarish jarayoni (GitHub Actions → fastlane) avtomatik imzolash
ishlatmaydi. U profilni **GitHub secret’dan** (`IOS_PROFILE_BASE64`) oladi va nomi
bo‘yicha qidiradi: **`Besh Kashtan CI AppStore`** ([Fastfile](../ios/fastlane/Fastfile)).
Shuning uchun:

- profil **shu nom bilan** qolishi kerak;
- yangi profil **GitHub secret’ga** qo‘yilishi kerak, aks holda keyingi reliz yiqiladi.

### Qadamlar

1. **Certificates, IDs & Profiles** → **Profiles**.
2. **`Besh Kashtan CI AppStore`** profilini toping. 1-qadamdan keyin uning holati
   (Status) **Invalid** bo‘lishi mumkin.
   - Turi **App Store** (Distribution), App ID **uz.beshkashtan.customer** ekanini tekshiring.
3. Profilni oching → **Edit**.
4. Hech narsani o‘zgartirmang:
   - **Name** — `Besh Kashtan CI AppStore` (aynan shunday qolsin);
   - **App ID** — `uz.beshkashtan.customer`;
   - **Certificates** — hozirgi Apple Distribution sertifikati belgilangan bo‘lsin.
5. **Save** (ba’zi interfeyslarda **Generate**) → yangi profil yaratiladi.
6. **Download** → `Besh_Kashtan_CI_AppStore.mobileprovision` ga o‘xshash fayl yuklanadi.
7. Yangi profil sahifasida **Enabled Capabilities** ro‘yxatida **Associated Domains**
   borligini tekshiring.

> Agar ro‘yxatda `Besh Kashtan CI AppStore` umuman bo‘lmasa (o‘chirilgan bo‘lsa),
> **+** → **App Store Connect** (Distribution) → App ID `uz.beshkashtan.customer` →
> Apple Distribution sertifikati → nomini aynan `Besh Kashtan CI AppStore` deb
> yarating.

---

## 3. GitHub: yangi profilni CI secret’iga qo‘yish

### Nima uchun

CI har relizda profilni `IOS_PROFILE_BASE64` secret’idan oladi. Secret yangilanmasa,
CI eski (bekor) profil bilan imzolashga urinadi va build yiqiladi.

### Qadamlar

1. Profil faylini base64 matnga aylantirish (Linux):

   ```bash
   base64 -w0 ~/Downloads/Besh_Kashtan_CI_AppStore.mobileprovision > /tmp/profile.b64
   ```

2. GitHub → ilova repozitoriyasi → **Settings** → **Secrets and variables** →
   **Actions** → **`IOS_PROFILE_BASE64`** → **Update secret** → `/tmp/profile.b64`
   ichidagi matnni to‘liq qo‘ying → **Update**.
3. `/tmp/profile.b64` ni o‘chiring.

Quyidagi secret’lar **o‘zgarmaydi**: `IOS_DIST_P12_BASE64`, `IOS_DIST_P12_PASSWORD`,
`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8_BASE64`.

> Bu qadamni Claude ham bajarishi mumkin (`gh secret set`): faqat fayl manzilini ayting.

---

## 4. @BotFather: iOS ilovani Native Login’ga qo‘shish

### Nima uchun

Telegram mijozni qaytaradigan domenni (`app…-login.tg.dev`) **Telegram o‘zi
yaratadi** va unga Apple talab qiladigan `apple-app-site-association` faylini
joylaydi. Faylga qaysi ilova yozilishini u BotFather’ga berilgan **Team ID** va
**Bundle ID** dan biladi. Apple ilovani `TeamID.BundleID` ko‘rinishida taniydi:
`BWGMNHC5FG.uz.beshkashtan.customer`.

Android’da har imzo kaliti uchun alohida domen kerak bo‘lgandi. iOS’da imzo Apple
jamoasiga bog‘langan, shuning uchun **bitta domen** yetadi.

### Qadamlar

1. Telegram → **@BotFather** → mini ilovani oching → **@beshkashtan_bot**.
2. **Bot Settings** → **Login Widget** → **Native Login** (Android ilovalari turgan bo‘lim).
3. **iOS** ilova qo‘shing:
   - **Bundle ID:** `uz.beshkashtan.customer`
   - **Team ID:** `BWGMNHC5FG`
4. Saqlang. BotFather **App URL** ko‘rsatadi:
   `https://app<raqam>-login.tg.dev`.
5. **Shu App URL’ni Claude’ga yuboring.** Kodda u ikki joyga yoziladi: ilovaning
   entitlements fayli va backend’ning `TELEGRAM_OIDC_IOS_REDIRECT_URI` sozlamasi.

Team ID’ni tekshirish: Apple Developer → **Membership details** → **Team ID**
(`BWGMNHC5FG` bo‘lishi kerak).

---

## 5. Keyin nima bo‘ladi (kod tomoni — Claude qiladi)

- `ios/Runner/Runner.entitlements` → `applinks:app<raqam>-login.tg.dev`.
- `Info.plist` → `LSApplicationQueriesSchemes` ga `tg` qo‘shiladi, ilova Telegram
  o‘rnatilganini bila olishi uchun.
- iOS native qism Telegram’dan qaytgan havolani Dart tomoniga uzatadi.
- Kirish ekranida iPhone’da ham «Telegram orqali kirish» tugmasi chiqadi.
- Backend: `TELEGRAM_OIDC_IOS_REDIRECT_URI` sozlamasi.

Sinash tartibi:

1. Backend push (prod deploy).
2. Ilova teg bilan CI → TestFlight.
3. iPhone’da TestFlight orqali o‘rnatib, «Telegram orqali kirish»ni sinash.

---

## Tez-tez uchraydigan muammolar

| Belgi | Sabab | Yechim |
|---|---|---|
| CI: «Provisioning profile … doesn’t include the com.apple.developer.associated-domains entitlement» | 1-qadam qilinmagan yoki secret’da eski profil | 1–3-qadamlarni tekshiring |
| CI: «No profile matching 'Besh Kashtan CI AppStore'» | Profil boshqa nom bilan yaratilgan | Profil nomini aynan `Besh Kashtan CI AppStore` qiling |
| Telegram’dan keyin Safari ochiladi, ilova emas | Domen ilovaga bog‘lanmagan: entitlement’dagi domen BotFather’dagidan farq qiladi yoki Team ID/Bundle ID xato kiritilgan | 4-qadamdagi qiymatlarni tekshiring |
| Yangi o‘rnatilgan ilovada birinchi urinish Safari’da ochiladi | Apple domen faylini o‘z CDN’i orqali keshlaydi, yangi domen bir necha soatgacha kechikishi mumkin | Biroz kutib, ilovani qayta o‘rnatib sinang |
| Push bildirishnomalar ishlamay qoldi | 1-qadamda Push Notifications belgisi olib tashlangan | Belgini qaytaring, profilni qayta yarating |
