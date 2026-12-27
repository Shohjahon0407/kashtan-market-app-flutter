import '../../../core/config/app_config.dart';
import '../../../core/network/json_read.dart';
import '../../../core/store_scope/store_type.dart';

class ProductCategory {
  const ProductCategory({
    required this.id,
    required this.name,
    required this.storeTypeWire,
    this.parentId,
    this.canonicalName,
    this.imageUrl,
    this.iconUrl,
    this.productCount = 0,
    this.sortOrder = 0,
    this.children = const [],
  });

  factory ProductCategory.fromJson(Map<String, dynamic> json) =>
      ProductCategory(
        id: JsonRead.string(json['id']),
        name: JsonRead.string(json['name']),
        storeTypeWire: JsonRead.string(json['store_type']),
        parentId: JsonRead.nullableString(json['parent']),
        // UI uchun `name` locale bo'yicha almashadi. Lokal category asset va
        // tartib esa tarjimaga bog'lanmasligi uchun canonical o'zbek nomini
        // alohida saqlaymiz.
        canonicalName: JsonRead.nullableString(json['name_uz']),
        imageUrl: AppConfig.resolveMediaUrl(
          JsonRead.nullableString(json['image_url'] ?? json['image']),
        ),
        iconUrl: AppConfig.resolveMediaUrl(
          JsonRead.nullableString(json['icon_url'] ?? json['icon']),
        ),
        productCount: JsonRead.integer(json['product_count']),
        sortOrder: JsonRead.integer(json['sort_order']),
        children: JsonRead.list(json['children'], ProductCategory.fromJson),
      );

  final String id;
  final String name;
  final String storeTypeWire;
  final String? parentId;
  final String? canonicalName;
  final String? imageUrl;
  final String? iconUrl;
  final int productCount;
  final int sortOrder;

  /// Ichki kategoriyalar (asosiy bo'lim ichida): «Asboblar» → «Otvyortkalar»…
  final List<ProductCategory> children;
}

class ProductStore {
  const ProductStore({
    required this.id,
    required this.name,
    required this.storeTypeWire,
  });

  factory ProductStore.fromJson(Map<String, dynamic> json) => ProductStore(
    id: JsonRead.string(json['id']),
    name: JsonRead.string(json['name']),
    storeTypeWire: JsonRead.string(json['store_type']),
  );

  final String id;
  final String name;
  final String storeTypeWire;
}

class ProductVariant {
  const ProductVariant({
    required this.id,
    required this.name,
    required this.price,
    required this.unit,
    this.unitCode = '',
    required this.isDefault,
    required this.isActive,
    required this.stockQuantity,
    this.oldPrice,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
    id: JsonRead.string(json['id']),
    name: JsonRead.string(json['name']),
    price: JsonRead.string(json['price']),
    oldPrice: JsonRead.nullableString(json['old_price']),
    unit: JsonRead.string(json['unit_display'] ?? json['unit']),
    unitCode: JsonRead.string(json['unit']),
    isDefault: JsonRead.boolean(json['is_default']),
    isActive: JsonRead.boolean(json['is_active'], fallback: true),
    stockQuantity: JsonRead.integer(json['stock_quantity']),
  );

  final String id;
  final String name;
  final String price;
  final String? oldPrice;
  final String unit;
  final String unitCode;
  final bool isDefault;
  final bool isActive;
  final int stockQuantity;
}

class ProductImage {
  const ProductImage({
    required this.id,
    required this.url,
    required this.isMain,
  });

  factory ProductImage.fromJson(Map<String, dynamic> json) => ProductImage(
    id: JsonRead.string(json['id']),
    url: AppConfig.resolveMediaUrl(JsonRead.nullableString(json['image'])),
    isMain: JsonRead.boolean(json['is_main']),
  );

  final String id;
  final String? url;
  final bool isMain;
}

class AddonOption {
  const AddonOption({
    required this.id,
    required this.name,
    required this.price,
    required this.isAvailable,
  });

  factory AddonOption.fromJson(Map<String, dynamic> json) => AddonOption(
    id: JsonRead.string(json['id']),
    name: JsonRead.string(json['name']),
    price: JsonRead.string(json['price']),
    isAvailable: JsonRead.boolean(json['is_available'], fallback: true),
  );

  final String id;
  final String name;
  final String price;
  final bool isAvailable;
}

class AddonGroup {
  const AddonGroup({
    required this.id,
    required this.name,
    required this.selectionType,
    required this.isRequired,
    required this.minSelect,
    required this.maxSelect,
    required this.options,
  });

  factory AddonGroup.fromJson(Map<String, dynamic> json) => AddonGroup(
    id: JsonRead.string(json['id']),
    name: JsonRead.string(json['name']),
    selectionType: JsonRead.string(json['selection_type'], 'multiple'),
    isRequired: JsonRead.boolean(json['is_required']),
    minSelect: JsonRead.integer(json['min_select']),
    maxSelect: JsonRead.integer(json['max_select']),
    options: JsonRead.list(json['options'], AddonOption.fromJson),
  );

  final String id;
  final String name;
  final String selectionType;
  final bool isRequired;
  final int minSelect;
  final int maxSelect;
  final List<AddonOption> options;
}

class ProductSummary {
  const ProductSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
    required this.unit,
    this.unitCode = '',
    required this.isPurchasable,
    required this.storeTypeWire,
    required this.variants,
    this.imageCount = 0,
    this.averageRating,
    this.reviewsCount = 0,
    this.oldPrice,
    this.category,
    this.store,
    this.preparationTimeMinutes,
    this.requiresConfigurationFromApi = false,
    this.inReview = false,
    this.isSoldOut = false,
    this.sortOrder = 0,
    this.servingGrams,
    this.sizeGroup,
    this.stockLeft,
  });

  factory ProductSummary.fromJson(Map<String, dynamic> json) => ProductSummary(
    id: JsonRead.string(json['id']),
    name: JsonRead.string(json['name']),
    description: JsonRead.string(json['description']),
    price: JsonRead.string(json['price']),
    oldPrice: JsonRead.nullableString(json['old_price']),
    imageUrl: AppConfig.resolveMediaUrl(
      JsonRead.nullableString(json['main_image'] ?? json['image']),
    ),
    imageCount: JsonRead.integer(json['image_count']),
    averageRating: JsonRead.nullableDouble(
      json['average_rating'] ?? json['rating'],
    ),
    reviewsCount: JsonRead.integer(
      json['reviews_count'] ?? json['review_count'],
    ),
    unit: JsonRead.string(json['unit_display'] ?? json['unit']),
    unitCode: JsonRead.string(json['unit']),
    isPurchasable: JsonRead.boolean(json['is_purchasable'], fallback: true),
    // Pending report bo'lsa true — karta ko'rinadi, lekin sotib bo'lmaydi.
    inReview: JsonRead.boolean(json['in_review']),
    // Restoran taomi hozir sotuvda emas (tugadi / botga chiqarilmagan).
    isSoldOut: JsonRead.boolean(json['is_sold_out']),
    storeTypeWire: JsonRead.string(json['store_type'] ?? json['product_type']),
    category: _productCategory(json['category']),
    store: _productStore(json['store']),
    variants: JsonRead.list(json['variants'], ProductVariant.fromJson),
    preparationTimeMinutes: json['preparation_time_minutes'] == null
        ? null
        : JsonRead.integer(json['preparation_time_minutes']),
    requiresConfigurationFromApi: JsonRead.boolean(
      json['requires_configuration'],
    ),
    sortOrder: JsonRead.integer(json['sort_order']),
    servingGrams: _positiveInt(json['serving_grams']),
    sizeGroup: SizeGroup.tryParse(json['size_group']),
    stockLeft: _stockLeft(json['stock_left']),
  );

  final String id;
  final String name;
  final String description;
  final String price;
  final String? oldPrice;
  final String? imageUrl;
  final int imageCount;
  final double? averageRating;
  final int reviewsCount;
  final String unit;
  final String unitCode;
  final bool isPurchasable;
  final String storeTypeWire;
  final ProductCategory? category;
  final ProductStore? store;
  final List<ProductVariant> variants;
  final int? preparationTimeMinutes;

  /// Summary API detail ochmasdan turib majburiy addon borligini bildiradi.
  /// Eski backend bu maydonni yubormasa, faqat real variantlar detailga olib
  /// o'tadi; restoran turi o'z-o'zidan konfiguratsiya talabi emas.
  final bool requiresConfigurationFromApi;

  /// Mahsulot admin tekshiruvida (rasm/kategoriya xatosi xabar qilingan).
  final bool inReview;

  /// Restoran taomi tugagan — kartada "Tugadi" yozuvi chiqadi.
  final bool isSoldOut;

  /// Menyu bo'limi ichidagi admin tartibi; 0 = tartiblanmagan (oxirida A→Z).
  final int sortOrder;

  /// Porsiya og'irligi (gramm), admin kiritgan bo'lsa.
  final int? servingGrams;

  /// Taom o'lchamlari (0.7 / 1 porsiya / 1 kg) — menyuda bitta karta.
  /// Har o'lcham baribir alohida mahsulot: savatga tanlangani qo'shiladi.
  final SizeGroup? sizeGroup;

  /// Mijoz shu mahsulotdan JAMI nechta olishi mumkin (boshqa mijozlarning
  /// faol buyurtmalari ayirilgan). `null` — do'kon qoldiqni hisobga olmaydi
  /// (Xozmakdan boshqa hamma do'kon), 0 — omborda qolmagan.
  final int? stockLeft;

  /// Keep unavailable products out of discovery without changing how saved
  /// items, past orders or the product detail itself display their status.
  bool get isAvailableForBrowsing =>
      isPurchasable && !isSoldOut && !inReview && stockLeft != 0;

  StoreType? get storeType => StoreType.fromWire(storeTypeWire);
  bool get requiresConfiguration =>
      variants.isNotEmpty || requiresConfigurationFromApi;
  bool get hasSizes => sizeGroup != null;

  /// [size] o'lchami uchun vaqtinchalik mahsulot — o'lcham menyu ro'yxatida
  /// topilmaganda (masalan, to'g'ridan-to'g'ri havola). Detail kelgach
  /// haqiqiy mahsulot uning o'rnini egallaydi.
  ProductSummary forSize(SizeOption size) {
    final group = sizeGroup;
    return ProductSummary(
      id: size.productId,
      requiresConfigurationFromApi: true,
      name: group == null ? name : '${group.name} ${size.label}'.trim(),
      description: description,
      price: size.price,
      oldPrice: size.oldPrice,
      imageUrl: imageUrl,
      imageCount: imageCount,
      unit: unit,
      unitCode: unitCode,
      isPurchasable: size.isPurchasable,
      isSoldOut: size.isSoldOut,
      storeTypeWire: storeTypeWire,
      variants: const [],
      category: category,
      store: store,
      servingGrams: size.servingGrams,
      sizeGroup: group?.withLabel(size.label),
      stockLeft: stockLeft,
    );
  }
}

int? _positiveInt(Object? value) {
  final number = JsonRead.integer(value);
  return number > 0 ? number : null;
}

/// Manfiy qoldiq "qolmagan" degani; buzuq qiymat esa cheklov emas (`null`).
int? _stockLeft(Object? value) {
  final number = JsonRead.nullableFloorInt(value);
  return number == null || number >= 0 ? number : 0;
}

/// Bir o'lcham (`size_group.sizes[]`): o'z mahsuloti, narxi va holati.
class SizeOption {
  const SizeOption({
    required this.productId,
    required this.label,
    required this.price,
    this.oldPrice,
    this.servingGrams,
    this.isDefault = false,
    this.isSoldOut = false,
    this.isPurchasable = true,
  });

  factory SizeOption.fromJson(Map<String, dynamic> json) => SizeOption(
    productId: JsonRead.string(json['product_id']),
    label: JsonRead.string(json['label']),
    price: JsonRead.string(json['price']),
    oldPrice: JsonRead.nullableString(json['old_price']),
    servingGrams: _positiveInt(json['serving_grams']),
    isDefault: JsonRead.boolean(json['is_default']),
    isSoldOut: JsonRead.boolean(json['is_sold_out']),
    isPurchasable: JsonRead.boolean(json['is_purchasable'], fallback: true),
  );

  final String productId;
  final String label;
  final String price;
  final String? oldPrice;
  final int? servingGrams;

  final bool isDefault;
  final bool isSoldOut;
  final bool isPurchasable;

  bool get isOrderable => isPurchasable && !isSoldOut;
}

/// Taom o'lchamlari guruhi (`size_group`).
class SizeGroup {
  const SizeGroup({
    required this.id,
    required this.name,
    required this.label,
    required this.defaultProductId,
    required this.priceMin,
    required this.priceMax,
    required this.sizes,
  });

  /// `null` — guruh yo'q, buzilgan yoki ilovada 2 dan kam o'lcham.
  static SizeGroup? tryParse(Object? value) {
    final json = JsonRead.map(value);
    if (json == null) return null;
    final id = JsonRead.nullableString(json['id']);
    final sizes = [
      for (final size in JsonRead.list(json['sizes'], SizeOption.fromJson))
        if (size.productId.isNotEmpty) size,
    ];
    if (id == null || sizes.length < 2) return null;
    return SizeGroup(
      id: id,
      name: JsonRead.string(json['name']),
      label: JsonRead.string(json['label']),
      defaultProductId:
          JsonRead.nullableString(json['default_product_id']) ??
          sizes.first.productId,
      priceMin: JsonRead.string(json['price_min'], sizes.first.price),
      priceMax: JsonRead.string(json['price_max'], sizes.last.price),
      sizes: sizes,
    );
  }

  final String id;

  /// Karta nomi ("Achchiq osh").
  final String name;

  /// Shu mahsulotning o'lcham nomi ("0.7 porsiya").
  final String label;
  final String defaultProductId;
  final String priceMin;
  final String priceMax;
  final List<SizeOption> sizes;

  /// Narx oralig'i bormi ("40 000 so'mdan" ko'rsatish uchun).
  bool get hasPriceRange => priceMin != priceMax;

  SizeGroup withLabel(String value) => SizeGroup(
    id: id,
    name: name,
    label: value,
    defaultProductId: defaultProductId,
    priceMin: priceMin,
    priceMax: priceMax,
    sizes: sizes,
  );
}

ProductCategory? _productCategory(Object? value) {
  final map = JsonRead.map(value);
  return map == null ? null : ProductCategory.fromJson(map);
}

ProductStore? _productStore(Object? value) {
  final map = JsonRead.map(value);
  return map == null ? null : ProductStore.fromJson(map);
}

class ProductDetail {
  const ProductDetail({
    required this.product,
    required this.images,
    required this.addonGroups,
    required this.relatedProducts,
    this.canReview = false,
    this.hasReviewed = false,
    this.userReviewId,
  });

  factory ProductDetail.fromJson(Map<String, dynamic> json) => ProductDetail(
    product: ProductSummary.fromJson(json),
    images: JsonRead.list(json['images'], ProductImage.fromJson),
    addonGroups: JsonRead.list(json['addon_groups'], AddonGroup.fromJson),
    relatedProducts: JsonRead.list(
      json['related_products'],
      ProductSummary.fromJson,
    ),
    canReview: JsonRead.boolean(json['can_review']),
    hasReviewed: JsonRead.boolean(json['has_reviewed']),
    userReviewId: JsonRead.nullableString(json['user_review_id']),
  );

  final ProductSummary product;
  final List<ProductImage> images;
  final List<AddonGroup> addonGroups;
  final List<ProductSummary> relatedProducts;
  final bool canReview;
  final bool hasReviewed;
  final String? userReviewId;

  bool get requiresConfiguration =>
      product.variants.isNotEmpty || addonGroups.isNotEmpty;
}
