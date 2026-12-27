import 'dart:ui' show Color;

import '../../catalog/data/product_models.dart';
import '../../store/data/store_models.dart';
import 'dish_search.dart';
import 'dish_sizes.dart';

/// Menyu tepasidagi aylanuvchi bannerdagi bitta taom ("Top taomlar").
class RestaurantFeaturedDish {
  const RestaurantFeaturedDish({
    required this.bannerId,
    required this.dish,
    required this.imageUrl,
    this.badge = '',
    this.backgroundColor,
    this.textColor,
  });

  final String bannerId;

  /// Menyu ro'yxatidagi taom (eng yangi narx va holat shundan).
  final ProductSummary dish;

  /// Admin yuklagan maxsus rasm, bo'lmasa taom rasmi.
  final String? imageUrl;

  /// Ixtiyoriy yorliq ("Xit"); bo'sh bo'lsa ko'rsatilmaydi.
  final String badge;

  /// Admin bergan ranglar; bo'lmasa banner o'z ranglarini ishlatadi.
  final Color? backgroundColor;
  final Color? textColor;
}

/// Menyudagi bitta bo'lim — asosiy (ota) kategoriya va uning taomlari.
class RestaurantMenuSection {
  const RestaurantMenuSection({
    required this.id,
    required this.title,
    required this.dishes,
  });

  /// Kategoriya id'si; kategoriyasiz taomlar uchun bo'sh.
  final String id;

  /// Kategoriya nomi; kategoriyasiz taomlarda bo'sh (UI o'z nomini qo'yadi).
  final String title;
  final List<ProductSummary> dishes;
}

final _indexes = Expando<List<(ProductSummary, DishSearchEntry)>>();

/// Restoranning butun menyusi — bitta sahifada ko'rsatiladi.
class RestaurantMenu {
  const RestaurantMenu({
    required this.storeName,
    required this.sections,
    this.featured = const [],
    this.recommended = const [],
    this.popular = const [],
    this.sourceCategories = const [],
  });

  /// Restoran nomi (landing `stores[0].name`); bo'lmasa UI umumiy nom qo'yadi.
  final String? storeName;
  final List<RestaurantMenuSection> sections;
  final List<ProductCategory> sourceCategories;

  /// Tepadagi banner taomlari — admin tartibida, faqat buyurtma qilsa
  /// bo'ladiganlari.
  final List<RestaurantFeaturedDish> featured;
  final List<ProductSummary> recommended;
  final List<ProductSummary> popular;

  bool get isEmpty => sections.isEmpty;

  List<ProductSummary> get dishes => [
    for (final section in sections) ...section.dishes,
  ];

  /// Mahalliy qidiruv — tarmoqqa chiqmaydi, menyu tartibi saqlanadi.
  /// Taom nomi, o'lcham guruhi nomi yoki o'lcham nomi bo'yicha; bir guruh
  /// natijada bitta karta bo'lib chiqadi.
  List<ProductSummary> search(String query) {
    if (query.trim().isEmpty) return collapseSizes(dishes);
    final index = _indexes[this] ??= [
      for (final section in sections)
        for (final dish in section.dishes)
          (
            dish,
            DishSearchEntry(
              dish.hasSizes ? '${dishLineName(dish)} ${dish.name}' : dish.name,
              '${dish.category?.name ?? ''} ${section.title}',
            ),
          ),
    ];
    final words = dishWords(query);
    final buckets = List.generate(5, (_) => <ProductSummary>[]);
    for (final (dish, entry) in index) {
      final score = entry.score(words);
      if (score != null) buckets[score].add(dish);
    }
    return collapseSizes(buckets.expand((b) => b).toList());
  }

  /// `?category=` uchun: ota yoki bola kategoriya id'si bo'yicha bo'lim
  /// indeksi; topilmasa -1.
  int sectionIndexOf(String? categoryId) {
    if (categoryId == null || categoryId.isEmpty) return -1;
    for (var i = 0; i < sections.length; i++) {
      final section = sections[i];
      if (section.id == categoryId) return i;
      for (final dish in section.dishes) {
        if (dish.category?.id == categoryId) return i;
      }
    }
    return -1;
  }
}

/// Taomlarni ASOSIY kategoriya bo'yicha guruhlaydi.
///
/// - Landing faqat ota kategoriyalarni beradi (daraxt 2 darajali): bola
///   kategoriyadagi taom (`category.parent`) otasining bo'limiga tushadi.
/// - Bo'limlar landing tartibida, bo'shlari ko'rsatilmaydi.
/// - Landingda yo'q kategoriyadagi taom yo'qolmaydi — oxirgi bo'limlarga.
/// - Bo'lim ichida: avval sotuvdagilar, keyin "Tugadi"; har guruhda admin
///   tartibi (`sortOrder` > 0, o'sish bo'yicha), tartiblanmaganlar (0) esa
///   ulardan keyin nom bo'yicha A→Z.
/// - [topBanners] dan banner taomlari: taom menyuda bo'lishi va buyurtma
///   qilsa bo'lishi kerak, aks holda slayd tashlab yuboriladi.
RestaurantMenu buildRestaurantMenu({
  required String? storeName,
  required List<ProductCategory> categories,
  required List<ProductSummary> dishes,
  List<StoreBanner> topBanners = const [],
  List<ProductSection> productSections = const [],
}) {
  final known = {for (final category in categories) category.id};
  final grouped = <String, List<ProductSummary>>{};
  final extraTitles = <String, String>{};

  for (final dish in dishes) {
    final category = dish.category;
    final String key;
    if (category == null || category.id.isEmpty) {
      key = '';
    } else if (known.contains(category.id)) {
      key = category.id;
    } else if (category.parentId != null && known.contains(category.parentId)) {
      key = category.parentId!;
    } else {
      key = category.id;
      extraTitles.putIfAbsent(key, () => category.name);
    }
    (grouped[key] ??= []).add(dish);
  }

  RestaurantMenuSection section(String id, String title) =>
      RestaurantMenuSection(
        id: id,
        title: title,
        dishes: _sorted(grouped[id]!),
      );

  final sections = <RestaurantMenuSection>[
    for (final category in categories)
      if (grouped[category.id]?.isNotEmpty == true)
        section(category.id, category.name),
    for (final entry in extraTitles.entries) section(entry.key, entry.value),
    if (grouped[''] != null) section('', ''),
  ];
  final name = storeName?.trim();
  final byId = {for (final dish in dishes) dish.id: dish};
  return RestaurantMenu(
    storeName: name == null || name.isEmpty ? null : name,
    sections: sections,
    featured: _featured(topBanners, byId),
    recommended: _flaggedDishes(productSections, 'featured', byId),
    popular: _flaggedDishes(productSections, 'popular', byId),
    sourceCategories: categories,
  );
}

/// Preserve backend order while using current menu prices and availability.
List<ProductSummary> _flaggedDishes(
  List<ProductSection> sections,
  String sectionId,
  Map<String, ProductSummary> byId,
) {
  final seen = <String>{};
  return [
    for (final section in sections)
      if (section.id == sectionId)
        for (final preview in section.products)
          if (byId[preview.id] case final dish?)
            if (_rank(dish) == 0 && seen.add(dishGroupKey(dish))) dish,
  ];
}

List<RestaurantFeaturedDish> _featured(
  List<StoreBanner> banners,
  Map<String, ProductSummary> byId,
) {
  final seen = <String>{};
  return [
    for (final banner in banners)
      if (banner.actionType == 'product')
        if (byId[banner.targetProductId] case final dish?)
          if (_rank(dish) == 0 && seen.add(dishGroupKey(dish)))
            RestaurantFeaturedDish(
              bannerId: banner.id,
              dish: dish,
              imageUrl: banner.imageUrl ?? dish.imageUrl,
              badge: banner.badge.trim(),
              backgroundColor: banner.backgroundColor,
              textColor: banner.textColor,
            ),
  ];
}

List<ProductSummary> _sorted(List<ProductSummary> dishes) {
  final keyed = [
    for (final dish in dishes)
      (dish: dish, key: normalizeDishText(dishTitle(dish))),
  ];
  keyed.sort((a, b) {
    final available = _rank(a.dish).compareTo(_rank(b.dish));
    if (available != 0) return available;
    final order = _orderKey(a.dish).compareTo(_orderKey(b.dish));
    if (order != 0) return order;
    return a.key.compareTo(b.key);
  });
  return [for (final entry in keyed) entry.dish];
}

int _rank(ProductSummary dish) =>
    dish.isPurchasable && !dish.isSoldOut && !dish.inReview ? 0 : 1;

/// Admin tartibi: 0 (tartiblanmagan) eng oxirida.
int _orderKey(ProductSummary dish) =>
    dish.sortOrder > 0 ? dish.sortOrder : 1 << 30;
