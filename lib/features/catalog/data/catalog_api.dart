import 'dart:async';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/paginated.dart';
import '../../../core/storage/json_disk_cache.dart';
import 'product_models.dart';
import 'product_review_models.dart';

enum CatalogOrder {
  standard(null),
  cheapest('price'),
  expensive('-price'),
  newest('-created_at'),
  rating('-rating');

  const CatalogOrder(this.wire);
  final String? wire;
}

typedef CatalogOptions = ({
  CatalogOrder order,
  bool discounted,
  bool inStock,
  int? minPrice,
  int? maxPrice,
});

const CatalogOptions defaultCatalogOptions = (
  order: CatalogOrder.standard,
  discounted: false,
  inStock: false,
  minPrice: null,
  maxPrice: null,
);

extension CatalogOptionsCopy on CatalogOptions {
  bool get sortsByPrice =>
      order == CatalogOrder.cheapest || order == CatalogOrder.expensive;

  Map<String, Object> get queryParams => {
    'ordering': ?order.wire,
    if (sortsByPrice) 'price_across_images': true,
    'min_price': ?minPrice,
    'max_price': ?maxPrice,
    if (discounted) 'has_discount': true,
    if (inStock) 'in_stock': 'true',
  };

  CatalogOptions withOrder(CatalogOrder value) => (
    order: value,
    discounted: discounted,
    inStock: inStock,
    minPrice: minPrice,
    maxPrice: maxPrice,
  );
}

class CatalogApi {
  CatalogApi(
    this._client, {
    this.cache,
    this.cacheKeySuffix,
    this.detailOwner,
    this.sessionSeed,
    this.recoSession,
  });

  /// Kategoriya qatori (landing) uchun sahifa hajmi.
  static const previewPageSize = 6;

  final ApiClient _client;
  final Map<String, Future<ProductDetail>> _detailFlights = {};

  /// Filtrsiz birinchi sahifa shu keshga yoziladi (oflayn fallback uchun).
  /// Testlarda mock API ishlatilgani uchun kesh umuman aralashmaydi.
  final JsonDiskCache? cache;
  final String Function()? cacheKeySuffix;
  final String Function()? detailOwner;

  /// Sessiyaviy random tartib urug'i: backend rasmlilarni birinchi qo'yib,
  /// har seed uchun boshqacha (lekin seed ichida barqaror) aralashtiradi.
  /// Qidiruvda va keyingi sahifalarda (`nextUrl` seed'ni o'zida saqlaydi)
  /// alohida yuborilmaydi.
  final int? sessionSeed;

  /// Shaxsiy tartib sessiyasi (`reco`): backend userning qiziqishiga qarab
  /// mos mahsulotlarni oldinga chiqaradi. Faqat oddiy ko'rishda, birinchi
  /// sahifada (keyingilarini `nextUrl` olib yuradi).
  final int? Function()? recoSession;

  Future<CursorPage<ProductSummary>> fetchProducts({
    required String storeType,
    String? categoryId,
    String query = '',
    String? nextUrl,
    bool preview = false,
    CatalogOptions options = defaultCatalogOptions,
  }) async {
    final trimmed = query.trim();
    final suffix = cacheKeySuffix?.call();
    Object? data = nextUrl != null
        ? await _client.getUrl(nextUrl)
        : await _client.get(
            trimmed.isEmpty ? Api.products : Api.productSearch,
            query: {
              'store_type': storeType,
              // Xozmak sahifasidagi kategoriya qatori 6 ta karta ko'rsatadi —
              // ilgari har qator uchun 20 ta olinib, 70% tashlanardi (19 qator).
              'page_size': preview ? CatalogApi.previewPageSize : 20,
              'category': ?categoryId,
              ...options.queryParams,
              if (trimmed.isNotEmpty) 'q': trimmed,
              if (trimmed.isEmpty && sessionSeed != null) 'seed': sessionSeed,
              if (trimmed.isEmpty) 'reco': ?recoSession?.call(),
            },
          );
    final shouldCollectAllPages =
        nextUrl == null &&
        (storeType == 'meat' || storeType == 'shashlik') &&
        categoryId == null &&
        trimmed.isEmpty;
    if (shouldCollectAllPages) {
      data = await _collectCursorPages(data);
    }
    final isCacheableFirstPage =
        nextUrl == null && trimmed.isEmpty && options == defaultCatalogOptions;
    if (isCacheableFirstPage && data is Map<String, dynamic>) {
      if (cache != null && suffix != null && suffix == cacheKeySuffix?.call()) {
        final key = categoryId == null
            ? catalogCacheKey(storeType, suffix)
            : preview
            ? catalogCategoryPreviewCacheKey(storeType, categoryId, suffix)
            : catalogCategoryCacheKey(storeType, categoryId, suffix);
        unawaited(cache!.write(key, data));
      }
    }
    return PageDecoder.cursor(data, ProductSummary.fromJson);
  }

  /// Sanoqli mahsulotli maxsus kataloglar UI'da bir martada guruhlanadi, ammo
  /// backend rasmli/rasmsiz mahsulotlarni alohida cursor bosqichida qaytaradi.
  /// Disk keshi ham to'liq bo'lishi uchun cursorlar atomik yig'iladi: keyingi
  /// sahifa xato bersa yarim snapshot yozilmaydi.
  Future<Map<String, dynamic>> _collectCursorPages(Object? firstPage) async {
    if (firstPage is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed(
        'Aggregate katalog cursor javobi obyekt emas',
      );
    }

    final merged = <Map<String, dynamic>>[];
    final productIds = <String>{};
    final visitedUrls = <String>{};
    var page = firstPage;

    for (var pageIndex = 0; pageIndex < 20; pageIndex++) {
      final rawResults = page['results'];
      if (rawResults is! List) {
        throw const UnknownFailure.malformed(
          'Aggregate katalog cursor javobida results massivi yo\'q',
        );
      }
      for (final raw in rawResults) {
        if (raw is! Map) continue;
        final product = Map<String, dynamic>.from(raw);
        final id = '${product['id'] ?? ''}';
        if (id.isEmpty || productIds.add(id)) merged.add(product);
      }

      final next = page['next'];
      if (next == null || '$next'.isEmpty) {
        return <String, dynamic>{
          ...firstPage,
          'results': merged,
          'next': null,
          'next_phase': null,
          'previous': null,
        };
      }
      final nextUrl = '$next';
      if (!visitedUrls.add(nextUrl)) {
        throw const UnknownFailure.malformed(
          'Aggregate katalog cursor havolasi takrorlandi',
        );
      }
      final nextPage = await _client.getUrl(nextUrl);
      if (nextPage is! Map<String, dynamic>) {
        throw const UnknownFailure.malformed(
          'Aggregate katalogning keyingi sahifasi obyekt emas',
        );
      }
      page = nextPage;
    }

    throw const UnknownFailure.malformed(
      'Aggregate katalogda cursor sahifalari limiti oshdi',
    );
  }

  Future<ProductDetail> fetchDetail(String id) async {
    final suffix = cacheKeySuffix?.call();
    final owner = detailOwner?.call() ?? 'guest';
    final key = productDetailCacheKey(id, suffix ?? '', owner);
    final pending = _detailFlights[key];
    if (pending != null) return pending;
    final future = _fetchDetail(id, key, suffix);
    _detailFlights[key] = future;
    try {
      return await future;
    } finally {
      unawaited(_detailFlights.remove(key));
    }
  }

  Future<ProductDetail> _fetchDetail(
    String id,
    String key,
    String? suffix,
  ) async {
    final Object? data;
    try {
      data = await _client.get(Api.product(id));
    } on ApiFailure catch (error) {
      if (cache != null &&
          suffix != null &&
          (error is NotFoundFailure || error is ForbiddenFailure)) {
        await cache!.delete(key);
      }
      rethrow;
    }
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('product detail javobi obyekt emas');
    }
    // Ko'rilgan mahsulot keshda qoladi — oflaynda ham ochiladi.
    final detail = ProductDetail.fromJson(data);
    if (cache != null && suffix != null && suffix == cacheKeySuffix?.call()) {
      unawaited(cache!.writeJson(key, data));
    }
    return detail;
  }

  /// Restoranning BUTUN menyusi bitta ro'yxatda (cursor sahifalari
  /// yig'iladi). `seed`/`reco` yuborilmaydi — tartib har sessiyada
  /// aralashmasin; menyu tartibini ilova o'zi belgilaydi.
  Future<List<ProductSummary>> fetchRestaurantMenu({
    void Function(List<ProductSummary>)? onPreview,
  }) async {
    final first = await _client.get(
      Api.products,
      query: const {'store_type': 'restaurant', 'page_size': 100},
    );
    if (onPreview != null &&
        first is Map<String, dynamic> &&
        first['next'] != null &&
        first['results'] is List) {
      final preview = PageDecoder.cursor(first, ProductSummary.fromJson).items;
      if (preview.isNotEmpty) onPreview(preview);
    }
    final complete = await _collectCursorPages(first);
    return PageDecoder.cursor(complete, ProductSummary.fromJson).items;
  }

  /// Mahsulotni "rasmi/kategoriyasi noto'g'ri" deb adminga xabar qiladi.
  /// Backend idempotent: takror yuborish ham muvaffaqiyat qaytaradi.
  Future<void> reportProduct(String id) async {
    await _client.post(Api.productReport(id));
  }

  Future<OffsetPage<ProductReview>> fetchReviews(String productId) async {
    final data = await _client.get(
      Api.productReviews(productId),
      query: {'page_size': 20},
    );
    return PageDecoder.offset(data, ProductReview.fromJson);
  }

  Future<ProductReview> createReview({
    required String productId,
    required int rating,
    required String comment,
  }) async {
    final data = await _client.post(
      Api.productReviews(productId),
      body: {'rating': rating, 'comment': comment.trim()},
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('product review javobi obyekt emas');
    }
    return ProductReview.fromJson(data);
  }
}
