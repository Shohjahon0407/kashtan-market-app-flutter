# Restoran: taom o'lchamlari bitta kartada — ilova rejasi

Holat: **backend, admin panel va ilova tayyor** (2026-11-28). Ilova o'zgarishlari pastda — 3-bo'lim.

## 1. Muammo va yechim

Restoran menyusida bir taomning har o'lchami alohida karta bo'lib chiqyapti:
- «Achchiq osh», «Achchiq osh 0.7», «Achchiq osh 1kg»;
- «Xalim 35», «Xalim 50», «Xalm», «Xalm 1 kg» ...

Natijada 55 ta kartaning 28 tasi aslida 10 ta taomning o'lchamlari.

Yechim: admin o'lchamlarni **guruhlaydi** («Restoran menyusi → O‘lchamlar»). Ilova guruhni **bitta karta** qilib ko'rsatadi, mijoz o'lchamni taom oynasida tanlaydi.

**Muhim:** har bir o'lcham baribir **alohida mahsulot** bo'lib qoladi (Zim-Zim'da ham alohida taom: o'z ID'si, narxi va «Tugadi» belgisi bor). Mijoz o'lcham tanlaganda savatga o'sha o'lchamning `product_id`si qo'shiladi. Shuning uchun savat, checkout, buyurtma, kassa va Zim-Zim **o'zgarmaydi**: hammasi hozirgidek ishlaydi.

## 2. Backend kontrakti (tayyor)

### Qayerda keladi
`ProductListSerializer` ishlatiladigan hamma javobda:
- `GET /api/user/catalog/products/` (restoran menyusi shu yerdan to'liq yuklanadi);
- detal `GET /api/user/catalog/products/{id}/`;
- qidiruv, landing (featured/popular/...);
- savat qatoridagi `product`;
- sevimlilar.

### Yangi maydonlar (faqat qo'shilgan, eskisi o'zgarmagan)

```jsonc
{
  "id": "…0.7 ning id…",
  "name": "Achchiq osh 0.7",          // taomning o'z nomi (kassaga shu ketadi)
  "price": "40000.00",
  "serving_grams": 300,               // gramm yoki null
  "size_group": {                     // null — guruhsiz yoki ilovada <2 o'lcham
    "id": "…guruh id…",
    "name": "Achchiq osh",            // KARTA nomi
    "label": "0.7 porsiya",           // shu mahsulotning o'lcham nomi
    "default_product_id": "…1 porsiya id…",
    "price_min": "40000.00",          // sotuvdagi o'lchamlar orasida (hammasi tugagan bo'lsa — barchasi)
    "price_max": "100000.00",
    "sizes": [                        // admin tartibida, faqat ilovada ko'rinadiganlar
      {
        "product_id": "…", "label": "0.7 porsiya",
        "price": "40000.00", "old_price": null,
        "serving_grams": 300,
        "is_default": false,
        "is_sold_out": false, "is_purchasable": true
      },
      { "product_id": "…", "label": "1 porsiya", "price": "50000.00", "serving_grams": 450,
        "is_default": true, … },
      { "product_id": "…", "label": "1 kg", "price": "100000.00", "serving_grams": 1000,
        "is_default": false, … }
    ]
  }
}
```

### Qoidalar (backend kafolatlaydi)
- Guruhning har bir a'zosi ro'yxatda **o'zicha** keladi va har birida bir xil `size_group` bo'ladi. Farq qiladigani faqat `label`.
- `sizes` ichida faqat ilovada ko'rinadigan o'lchamlar bo'ladi. 2 tadan kam bo'lsa, `size_group: null` qaytadi va oddiy karta ko'rsatiladi.
- `default_product_id` — admin belgilagan «asosiy» o'lcham. U ko'rinmasa, birinchi o'lcham.
- 1 kg narxi va «Foydali» belgisi **yo'q** — restoran so'rovi bilan olib tashlandi (2026-11-28). Gramm faqat «≈ 450 g» bo'lib ko'rsatiladi.
- Narx, `is_sold_out` va `is_purchasable` qiymatlari o'sha mahsulotning o'z `price` / `is_sold_out` / `is_purchasable` maydonlari bilan bir xil manbadan olinadi.
- Eski ilova (≤ 1.1.7) yangi kalitlarni e'tiborsiz qoldiradi va avvalgidek alohida kartalarni ko'rsatadi. Majburiy yangilash shart emas.

## 3. Ilovadagi o'zgarishlar (qilingan)

| Joy | Fayl | Nima |
|---|---|---|
| Model | `catalog/data/product_models.dart` | `SizeGroup`, `SizeOption`; `ProductSummary.servingGrams`, `sizeGroup`, `hasSizes`, `forSize()` |
| Guruhlash | `restaurant/domain/dish_sizes.dart` (yangi) | `collapseSizes`, `dishTitle`, `dishLineName`, `dishGroupKey`, `dishMatchesQuery` |
| Bo'limlar | `restaurant/domain/restaurant_browse.dart` | har bo'lim (va Xalim/Beshbarmoq qo'shimcha guruhlari) `collapseSizes` dan o'tadi |
| Qidiruv, tavsiyalar | `restaurant/domain/restaurant_menu.dart` | qidiruv guruh/o'lcham nomi bo'yicha, natija yig'iladi; rail'larda guruh bir marta |
| Karta | `widgets/restaurant_dish_card.dart` | guruh nomi, «40 000 so'mdan», rasm ustida «3 o'lcham» belgisi |
| «+» | `widgets/restaurant_add_button.dart` | o'lchamli taomda oynani ochadi (stepper yo'q) |
| Oyna | `restaurant_dish_sheet.dart`, `widgets/restaurant_size_picker.dart` (yangi) | o'lcham ro'yxati; tanlansa mahsulot almashadi, soni saqlanadi, qo'shimchalar tozalanadi |
| Savat | `widgets/restaurant_cart_line.dart` | «Achchiq osh · 0.7 porsiya» |
| Matnlar | `lib/l10n/app_uz.arb`, `app_ru.arb` (+ Cyrl generatsiya) | `dishPriceFrom`, `dishSizeCount`, `dishSizeTitle`, `dishServingGrams` |

Qoidalar:
- **Karta** (siz tanlagan variant): o'lcham tugmalari kartada YO'Q — grid qatorlari teng balandlikda (`IntrinsicHeight`), tugmalar qo'shni kartalarni cho'zib yuborardi. Rasm ustida belgi + «…dan» narx; o'lcham oynada tanlanadi.
- **Vakil** (karta ko'rsatadigan mahsulot) shu ro'yxatdagi a'zolardan: asosiy o'lcham (sotuvda bo'lsa) → `sizes` tartibida birinchi sotuvdagisi → asosiy → birinchisi. Karta faqat hamma o'lchami tugaganda «Tugadi».
- Guruhlash `RestaurantBrowse` da: ekran `RestaurantMenu.sections` ni emas, browse bo'limlarini chizadi («Oshlar» va «Osh kg» bitta «Oshlar» bo'limi).
- **Oyna**: o'lcham almashsa detail yangi `product_id` bo'yicha olinadi; mahsulot menyu ro'yxatidan (`restaurantDishesProvider`, faqat tirik bo'lsa — tarmoqqa chiqmaydi), topilmasa `forSize()` vaqtinchalik nusxasi.
- O'zgarmagan: savat/checkout/offline navbat, umumiy `ProductCard` (Siz uchun, tavsiyalar — aniq o'lcham, tez qo'shish), global qidiruv (API natijalari — haqiqiy mahsulotlar). Restoran sevimlilari ilovada yo'q.

## 4. Tekshiruv
- **Avtomatik (yozilgan):**
  - `test/features/restaurant/dish_sizes_test.dart` — JSON parse, `collapseSizes` vakil qoidalari, Oshlar + Osh kg → bitta karta, Xalim guruhi, qidiruv, rail;
  - `test/features/restaurant/restaurant_size_group_test.dart` — karta («…dan», «3 o'lcham», «+» oynani ochadi), oynada solishtirish va tanlangan o'lcham savatga ketishi (soni saqlanadi), tugagan o'lcham bosilmaydi, menyusiz sahifada o'lcham almashishi, savat qatori nomi.
- **Qo'lda (staging/prod, admin guruh yaratgandan keyin):**
  1. Menyuda «Achchiq osh» bitta karta, «40 000 so'mdan».
  2. Oynada 3 o'lcham, narxi va grammi ko'rinadi.
  3. «0.7 porsiya» savatga qo'shilsa, savatda «Achchiq osh · 0.7 porsiya» chiqadi.
  4. Buyurtma berilsa, kassada va Zim-Zim'da «Achchiq osh 0.7» chiqadi, narx to'g'ri.
  5. Admin bitta o'lchamni yashirsa, oynada 2 tasi qoladi. Bittasi qolsa, oddiy karta bo'ladi.
  6. Zim-Zim'da bitta o'lcham «Tugadi» qilinsa, oynada o'sha qator kulrang bo'ladi.
  7. Qidiruv: «xalim» bitta karta topadi.
  8. Eski build (1.1.7): alohida kartalar, hech narsa buzilmagan.

## 5. Chiqarish tartibi
1. Backend deploy qilinadi (migratsiya `catalog/0061`). Ilovada hech narsa o'zgarmaydi.
2. Admin «Restoran menyusi → O'lchamlar» da guruhlarni yaratadi. Takliflar tayyor turadi: Achchiq osh, To'y oshi, Xalim, Beshbarmoq, Norin, Xasib, Non, komplektlar. Grammlarni restoran beradi. Eski ilova shu paytda ham alohida kartalarni ko'rsataveradi.
3. Ilovaning yangi versiyasi chiqariladi. Majburiy yangilash shart emas.

## 6. Ochiq savollar / keyingi bosqich
- «Ko'p olinadi» belgisi (oxirgi 30 kunlik sotuv bo'yicha) — backend'da sotuv soni bor (`sold_30d`, admin menyuda), ilovaga chiqarish 2-bosqichda.
- Kartadagi reyting asosiy o'lchamniki. Butun guruh reytingi 2-bosqichda.
- Kassa ilovasida guruhlash kerak emas (qaror qilingan).
