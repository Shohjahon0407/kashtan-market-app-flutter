import 'dart:async';

import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/catalog/data/catalog_api.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/store/data/store_api.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Restoran testlari uchun umumiy ma'lumot va soxta API'lar.

ProductCategory restaurantCategory(String id, String name, {String? parent}) =>
    ProductCategory(
      id: id,
      name: name,
      storeTypeWire: 'restaurant',
      parentId: parent,
      productCount: 1,
    );

ProductSummary restaurantDish(
  String id,
  String name, {
  required ProductCategory? category,
  String price = '35000.00',
  bool soldOut = false,
  bool configurable = false,
  List<ProductVariant> variants = const [],
}) => ProductSummary(
  id: id,
  name: name,
  description: '',
  price: price,
  imageUrl: null,
  unit: 'dona',
  isPurchasable: !soldOut,
  isSoldOut: soldOut,
  storeTypeWire: 'restaurant',
  variants: variants,
  category: category,
  requiresConfigurationFromApi: configurable,
  store: const ProductStore(
    id: 'ofiyat',
    name: 'Ofiyat',
    storeTypeWire: 'restaurant',
  ),
);

/// Bir guruh o'lchami (fixture): taom, o'lcham nomi, gramm.
typedef SizeMember = ({ProductSummary dish, String label, int? grams});

SizeMember sizeMember(ProductSummary dish, String label, {int? grams}) =>
    (dish: dish, label: label, grams: grams);

/// Taomlarni o'lcham guruhiga birlashtiradi (backend `size_group` kabi):
/// har a'zo nusxasida bir xil guruh, faqat `label` o'ziniki.
List<ProductSummary> sizeGroupDishes(
  String groupId,
  String name,
  List<SizeMember> members, {
  String? defaultId,
}) {
  final sizes = [
    for (final member in members)
      SizeOption(
        productId: member.dish.id,
        label: member.label,
        price: member.dish.price,
        servingGrams: member.grams,
        isDefault: member.dish.id == (defaultId ?? members.first.dish.id),
        isSoldOut: member.dish.isSoldOut,
        isPurchasable: member.dish.isPurchasable,
      ),
  ];
  final orderable = sizes.where((size) => size.isOrderable).toList();
  final prices = [
    for (final size in orderable.isEmpty ? sizes : orderable)
      double.parse(size.price),
  ]..sort();
  String money(double value) => value.toStringAsFixed(2);
  final group = SizeGroup(
    id: groupId,
    name: name,
    label: '',
    defaultProductId: defaultId ?? members.first.dish.id,
    priceMin: money(prices.first),
    priceMax: money(prices.last),
    sizes: sizes,
  );
  return [
    for (final member in members)
      _withSize(member.dish, group.withLabel(member.label), member.grams),
  ];
}

ProductSummary _withSize(ProductSummary dish, SizeGroup group, int? grams) =>
    ProductSummary(
      id: dish.id,
      name: dish.name,
      description: dish.description,
      price: dish.price,
      oldPrice: dish.oldPrice,
      imageUrl: dish.imageUrl,
      unit: dish.unit,
      isPurchasable: dish.isPurchasable,
      isSoldOut: dish.isSoldOut,
      inReview: dish.inReview,
      storeTypeWire: dish.storeTypeWire,
      variants: dish.variants,
      category: dish.category,
      store: dish.store,
      sortOrder: dish.sortOrder,
      requiresConfigurationFromApi: dish.requiresConfigurationFromApi,
      servingGrams: grams,
      sizeGroup: group,
    );

/// Restoran "Top taomlar" banneri (landing `top_banners`).
StoreBanner restaurantBanner(
  String productId, {
  String? id,
  String badge = '',
  String? imageUrl,
}) => StoreBanner(
  id: id ?? 'banner-$productId',
  title: '',
  subtitle: '',
  actionType: 'product',
  targetProductId: productId,
  imageUrl: imageUrl,
  badge: badge,
);

StoreLandingData restaurantLanding(
  List<ProductCategory> categories, {
  List<StoreBanner> topBanners = const [],
  List<ProductSection> sections = const [],
}) => StoreLandingData(
  header: const StoreHeader(
    storeTypeWire: 'restaurant',
    label: 'Restoran',
    subtitle: '',
    isEnabled: true,
    showHeader: false,
  ),
  categories: categories,
  stores: const [
    StoreInfo(
      id: 'ofiyat',
      name: 'Ofiyat milliy taomlari',
      storeTypeWire: 'restaurant',
    ),
  ],
  banners: topBanners,
  topBanners: topBanners,
  sections: sections,
);

class FakeRestaurantStoreApi extends Fake implements StoreApi {
  FakeRestaurantStoreApi(this.landing);
  final StoreLandingData landing;

  @override
  Future<StoreLandingData> fetchLanding(String storeType) async => landing;
}

class FakeRestaurantCatalogApi extends Fake implements CatalogApi {
  FakeRestaurantCatalogApi(this.dishes, {this.addonGroups = const {}});

  final List<ProductSummary> dishes;

  /// taom id → qo'shimcha guruhlari (detail javobida).
  final Map<String, List<AddonGroup>> addonGroups;

  /// taom id → detail'dagi rasm URL'lari.
  final Map<String, List<String>> images = {};

  /// Berilsa detail shu Completer tugaguncha kutadi.
  final Map<String, Completer<void>> pendingDetails = {};
  int menuCalls = 0;
  Completer<void>? nextPage;
  List<ProductSummary>? preview;

  @override
  Future<List<ProductSummary>> fetchRestaurantMenu({
    void Function(List<ProductSummary>)? onPreview,
  }) async {
    menuCalls++;
    if (preview != null) {
      await Future<void>.value();
      onPreview?.call(preview!);
      await nextPage?.future;
    }
    return dishes;
  }

  @override
  Future<ProductDetail> fetchDetail(String id) async {
    await pendingDetails[id]?.future;
    final dish = dishes.firstWhere((dish) => dish.id == id);
    return ProductDetail(
      product: dish,
      images: [
        for (final (index, url) in (images[id] ?? const <String>[]).indexed)
          ProductImage(id: '$id-$index', url: url, isMain: index == 0),
      ],
      addonGroups: addonGroups[id] ?? const [],
      relatedProducts: const [],
    );
  }
}

/// Server savatining oddiy modeli: qatorlar konfiguratsiya bo'yicha.
class FakeRestaurantCartApi extends Fake implements CartApi {
  FakeRestaurantCartApi(this.dishes, {this.minimum = '20000'});

  final List<ProductSummary> dishes;
  final String? minimum;
  final List<CartItem> lines = [];
  final adds = <({CartConfiguration configuration, int quantity})>[];
  int _ids = 0;

  CartItem line(ProductSummary dish, int quantity, {String? id}) => CartItem(
    id: id ?? 'line-${++_ids}',
    product: dish,
    quantity: quantity,
    selectedAddons: const [],
    note: '',
    subtotal: _times(dish.price, quantity),
  );

  @override
  Future<CartData> fetch(String storeType) async {
    if (lines.isEmpty) return CartData.empty(storeType);
    var total = 0;
    var quantity = 0;
    for (final item in lines) {
      total += _minor(item.subtotal);
      quantity += item.quantity;
    }
    return CartData(
      id: 'cart',
      storeTypeWire: storeType,
      items: List.of(lines),
      totalItems: lines.length,
      totalQuantity: quantity,
      subtotal: _format(total),
      minimumDeliveryOrderAmount: minimum,
      revision: 1,
    );
  }

  @override
  Future<void> addItem({
    required String storeType,
    required CartConfiguration configuration,
    required int quantity,
    String? idempotencyKey,
  }) async {
    adds.add((configuration: configuration, quantity: quantity));
    final dish = dishes.firstWhere((d) => d.id == configuration.productId);
    final index = lines.indexWhere(
      (item) => item.configurationIdentity == configuration.identity,
    );
    if (index >= 0) {
      final current = lines[index];
      lines[index] = CartItem(
        id: current.id,
        product: dish,
        quantity: current.quantity + quantity,
        selectedAddons: configuration.addons,
        note: '',
        subtotal: _times(dish.price, current.quantity + quantity),
      );
    } else {
      lines.add(
        CartItem(
          id: 'line-${++_ids}',
          product: dish,
          quantity: quantity,
          selectedAddons: configuration.addons,
          note: '',
          subtotal: _times(dish.price, quantity),
        ),
      );
    }
  }

  @override
  Future<void> updateQuantity(String itemId, int quantity) async {
    final index = lines.indexWhere((item) => item.id == itemId);
    if (index < 0) return;
    final current = lines[index];
    lines[index] = CartItem(
      id: current.id,
      product: current.product,
      quantity: quantity,
      selectedAddons: current.selectedAddons,
      note: current.note,
      subtotal: _times(current.product.price, quantity),
    );
  }

  @override
  Future<void> deleteItem(String itemId) async =>
      lines.removeWhere((item) => item.id == itemId);

  @override
  Future<void> clear(String storeType) async => lines.clear();

  /// Kirgandan keyin mehmon savati akkauntga qo'shilishi.
  Future<bool> Function()? onMerge;

  @override
  Future<bool> mergeGuestCart() async => await onMerge?.call() ?? false;
}

int _minor(String value) {
  final parts = value.split('.');
  final cents = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
  return int.parse(parts.first) * 100 + int.parse(cents.substring(0, 2));
}

String _format(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

String _times(String price, int quantity) => _format(_minor(price) * quantity);
