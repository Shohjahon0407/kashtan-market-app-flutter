import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/network/paginated.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/storage/json_disk_cache.dart';
import '../../../core/store_scope/store_type.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../recommendations/domain/recommendations_controller.dart';
import '../data/catalog_api.dart';
import '../data/catalog_product_images.dart';
import '../data/product_models.dart';
import '../data/product_review_models.dart';

final catalogApiProvider = Provider<CatalogApi>(
  (ref) => CatalogApi(
    ref.watch(apiClientProvider),
    cache: ref.watch(jsonDiskCacheProvider),
    cacheKeySuffix: ref.watch(cacheKeySuffixProvider),
    detailOwner: () => ref.read(accountScopeProvider),
    sessionSeed: ref.watch(catalogSessionSeedProvider),
    recoSession: () => ref.read(catalogRecoSessionProvider),
  ),
);

/// Sessiyaviy random urug'i: app har ochilganda bitta qiymat tanlanadi va
/// sessiya davomida o'zgarmaydi (sahifalash barqaror qoladi). 1..24 oralig'i
/// ataylab tor — server anonim keshi shu variantlar orasida bo'lishib,
/// samaradorligini yo'qotmaydi.
final catalogSessionSeedProvider = Provider<int>(
  (ref) => Random().nextInt(24) + 1,
);

class CatalogState {
  const CatalogState({
    required this.items,
    this.nextUrl,
    this.categoryId,
    this.query = '',
    this.isLoadingMore = false,
    this.loadMoreFailure,
    this.pagePhase,
    this.nextPhase,
    this.imagelessRevealed = false,
    this.unavailableRevealed = false,
    this.searchFallback = false,
    this.options = defaultCatalogOptions,
  });

  final List<ProductSummary> items;
  final String? nextUrl;
  final String? categoryId;
  final String query;
  final bool isLoadingMore;
  final ApiFailure? loadMoreFailure;
  final String? pagePhase;
  final String? nextPhase;
  final bool imagelessRevealed;
  final bool unavailableRevealed;
  final bool searchFallback;
  final CatalogOptions options;

  bool get hasMore => nextUrl != null && nextUrl!.isNotEmpty;

  bool get canAutoLoadMore =>
      hasMore &&
      (unavailableRevealed || nextPhase != 'image_sold_out') &&
      (query.isNotEmpty ||
          options.sortsByPrice ||
          imagelessRevealed ||
          (nextPhase != 'no_image' &&
              pagePhase != 'no_image' &&
              (nextPhase != null ||
                  !items.any((p) => !catalogProductHasImage(p)))));

  bool get hasHiddenImageless =>
      query.isEmpty &&
      !options.sortsByPrice &&
      !imagelessRevealed &&
      (nextPhase == 'no_image' || items.any((p) => !catalogProductHasImage(p)));

  bool get canRevealImageless =>
      hasHiddenImageless && !canAutoLoadMore && !isLoadingMore;

  bool get canRevealUnavailable =>
      !unavailableRevealed &&
      !canAutoLoadMore &&
      !isLoadingMore &&
      (nextPhase == 'image_sold_out' ||
          items.any((p) => !p.isAvailableForBrowsing && _canDisplayImage(p)));

  bool _canDisplayImage(ProductSummary p) =>
      query.isNotEmpty ||
      options.sortsByPrice ||
      imagelessRevealed ||
      catalogProductHasImage(p);

  List<ProductSummary> get visibleItems {
    // Image-less rows are appended on reveal, even for older API responses
    // where the two groups arrived mixed. Keep availability the first sort.
    final shown = query.isNotEmpty || options.sortsByPrice
        ? items
        : [
            ...items.where(catalogProductHasImage),
            if (imagelessRevealed)
              ...items.where((p) => !catalogProductHasImage(p)),
          ];
    return [
      ...shown.where((p) => p.isAvailableForBrowsing),
      if (unavailableRevealed && !options.inStock)
        ...shown.where((p) => !p.isAvailableForBrowsing),
    ];
  }

  CatalogState copyWith({
    List<ProductSummary>? items,
    String? Function()? nextUrl,
    String? Function()? categoryId,
    String? query,
    bool? isLoadingMore,
    ApiFailure? Function()? loadMoreFailure,
    String? Function()? pagePhase,
    String? Function()? nextPhase,
    bool? imagelessRevealed,
    bool? unavailableRevealed,
    bool? searchFallback,
  }) => CatalogState(
    items: items ?? this.items,
    nextUrl: nextUrl != null ? nextUrl() : this.nextUrl,
    categoryId: categoryId != null ? categoryId() : this.categoryId,
    query: query ?? this.query,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreFailure: loadMoreFailure != null
        ? loadMoreFailure()
        : this.loadMoreFailure,
    pagePhase: pagePhase != null ? pagePhase() : this.pagePhase,
    nextPhase: nextPhase != null ? nextPhase() : this.nextPhase,
    imagelessRevealed: imagelessRevealed ?? this.imagelessRevealed,
    unavailableRevealed: unavailableRevealed ?? this.unavailableRevealed,
    searchFallback: searchFallback ?? this.searchFallback,
    options: options,
  );
}

/// Route'lar alohida [ProviderScope] ishlatsa ham bir sessiyada ko'rilgan
/// katalogni qayta ochganda API javobini kutmaslik uchun yengil xotira keshi.
/// Disk keshi oflayn/cold-start uchun, bu esa back-navigation va Web'dagi
/// takroriy kirishlarni birinchi frame'danoq silliq qiladi.
class CatalogMemoryCache {
  final Map<String, CatalogState> _values = {};
  final Map<String, DateTime> _writtenAt = {};

  /// Shu muddatdan yangi yozuv fonda qayta so'ralmaydi: shashlik oilasi
  /// sahifasi yoki kategoriyaga qayta kirish har safar butun katalogni
  /// (bir necha cursor sahifasini) qayta yuklamasin.
  static const freshFor = Duration(seconds: 90);

  /// Har kategoriya va HAR qidiruv so'zi alohida yozuv (ichida yuzlab
  /// mahsulot) — chegarasiz xarita uzoq sessiyada xotirani to'xtovsiz
  /// o'stirardi. Eng uzoq ishlatilmagani chiqarib tashlanadi (LRU).
  static const maxEntries = 24;

  CatalogState? read(String key) {
    final value = _values.remove(key);
    if (value != null) _values[key] = value; // eng oxirgi ishlatilgan
    return value;
  }

  bool isFresh(String key) {
    final at = _writtenAt[key];
    return at != null && DateTime.now().difference(at) < freshFor;
  }

  void write(String key, CatalogState value, {bool fresh = true}) {
    _values
      ..remove(key)
      ..[key] = value;
    if (fresh) {
      _writtenAt[key] = DateTime.now();
    } else {
      _writtenAt.remove(key);
    }
    while (_values.length > maxEntries) {
      final oldest = _values.keys.first;
      _values.remove(oldest);
      _writtenAt.remove(oldest);
    }
  }
}

final catalogMemoryCacheProvider = Provider<CatalogMemoryCache>(
  (ref) => CatalogMemoryCache(),
);

final catalogControllerProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogController, CatalogState, StoreType>(
      (storeType) => CatalogController(storeType),
      retry: (_, _) => null,
    );

class CatalogController extends AsyncNotifier<CatalogState> {
  CatalogController(this.storeType, {this.initialCategoryId});

  final StoreType storeType;
  final String? initialCategoryId;
  var _requestRevision = 0;
  var _buildRevision = 0;

  /// Filtr so'rovi ketayotganda sahifalash ishlamaydi: loading paytida
  /// Riverpod `state.value` da ESKI filtr ro'yxatini saqlaydi va undan
  /// `loadMore` eski mahsulotlarni qaytarib qo'yardi.
  int? _filterInFlight;

  /// Oxirgi so'ralgan filtr — xatodan keyin "Qayta urinish" aynan shuni
  /// so'raydi (xato holatida ham `state.value` eski ro'yxat bo'lishi mumkin).
  ({String? categoryId, String query, CatalogOptions options})? _lastFilter;

  /// Birinchi sahifadan keyin yuklangan sahifalar soni: tarmoq qaytganda
  /// uzun ro'yxat 1-sahifaga tushirib yuborilmasin.
  var _extraPages = 0;

  @override
  FutureOr<CatalogState> build() {
    // Dispose'dan keyin kechikkan javob eski instance'ga yozmasin:
    // `state` ga tegish UnmountedRefException beradi.
    ref.onDispose(() {
      _requestRevision++;
      _buildRevision++;
    });
    listenForConnectionRecovery(ref, () async {
      // A successful in-flight filter request already reconciles the screen.
      // Starting another refresh here would lose its pending category/query.
      if (state.isLoading || _filterInFlight != null) return;
      final current = state.value;
      // Foydalanuvchi pastga ko'p sahifa aylantirgan: joyi va tartibi
      // saqlanadi, faqat uzilib qolgan sahifa qayta so'raladi.
      if (current != null && !state.hasError && _extraPages > 0) {
        if (current.loadMoreFailure != null) await loadMore();
        return;
      }
      await refresh(resetDisclosure: false, renewSession: false);
    });
    ref.watch(uzScriptProvider);
    ref.listen<String>(apiLangProvider, (previous, next) {
      if (previous == null || previous == next) return;
      // Til almashganda butun ilova qayta quriladi: yopilgan do'kon sahifasining
      // controller'i (uning ProviderScope'i allaqachon yo'q qilingan) ham shu
      // xabarni olishi mumkin — sinxron `refresh` u holda «disposed container»
      // xatosi bilan yiqilardi. Ulanish tiklanishidagi kabi: keyingi
      // microtask'da, faqat tirik bo'lsa.
      scheduleMicrotask(() async {
        if (!ref.mounted || state.value == null) return;
        try {
          await refresh(resetDisclosure: false);
        } on Object {
          // Xato/kesh holatini controller o'zi boshqaradi.
        }
      });
    });
    // `ref.watch` faqat build'ning sinxron qismida ishlaydi (await'dan keyin
    // chaqirish rebuild siklini keltirib chiqaradi) — shuning uchun API
    // await'lardan OLDIN olinadi.
    final api = ref.watch(catalogApiProvider);

    final openedCategory = initialCategoryId;
    if (openedCategory != null && openedCategory.isNotEmpty) {
      // Analitika: mijoz qaysi kategoriyalarga qiziqadi (sessiyada bir marta).
      ref
          .read(interactionTrackerProvider)
          .recordCategoryView(openedCategory, storeType: storeType);
    }

    final memoryKey = _memoryKey(categoryId: initialCategoryId);
    final memoryCache = ref.read(catalogMemoryCacheProvider);
    final memory = memoryCache.read(memoryKey);
    if (memory != null) {
      if (!memoryCache.isFresh(memoryKey)) {
        unawaited(_revalidate(++_buildRevision, categoryId: initialCategoryId));
      }
      return memory.copyWith(imagelessRevealed: false);
    }

    return _loadInitial(api, categoryId: initialCategoryId);
  }

  Future<CatalogState> _loadInitial(
    CatalogApi api, {
    String? categoryId,
  }) async {
    // AVVAL kesh (agar bor bo'lsa) — ekran darhol to'ladi, so'ng fonda
    // yangilanadi. Ilgari kesh faqat XATODAN keyin ishlatilardi, ya'ni sekin
    // tarmoqda foydalanuvchi taymaut tugashini kutib o'tirardi.
    final cached = await _cachedState(categoryId: categoryId);
    if (cached != null) {
      _remember(cached, fromNetwork: false);
      unawaited(_revalidate(++_buildRevision, categoryId: categoryId));
      return cached;
    }

    try {
      final page = categoryId == null
          ? await api.fetchProducts(storeType: storeType.wire)
          : await api.fetchProducts(
              storeType: storeType.wire,
              categoryId: categoryId,
            );
      final result = CatalogState(
        items: page.items,
        nextUrl: page.nextUrl,
        pagePhase: page.pagePhase,
        nextPhase: page.nextPhase,
        categoryId: categoryId,
      );
      _remember(result);
      return result;
    } on ApiFailure {
      final fallback = await _cachedState(categoryId: categoryId);
      if (fallback == null) rethrow;
      _remember(fallback, fromNetwork: false);
      return fallback;
    }
  }

  /// Keshdan o'qish HECH QACHON asosiy oqimni buzmasligi kerak — kesh
  /// mavjud bo'lmasa ham (test muhiti, disk yo'q) ilova ishlayveradi.
  Future<CatalogState?> _cachedState({String? categoryId}) async {
    try {
      final suffix = ref.read(cacheKeySuffixProvider)();
      final cacheKey = categoryId == null
          ? catalogCacheKey(storeType.wire, suffix)
          : catalogCategoryCacheKey(storeType.wire, categoryId, suffix);
      final cached = await ref.read(jsonDiskCacheProvider).read(cacheKey);
      if (cached == null) return null;
      final page = PageDecoder.cursor(cached, ProductSummary.fromJson);
      if (page.items.isEmpty) return null;
      // nextUrl server URL — oflaynda baribir ishlamaydi, shuning uchun yo'q.
      return CatalogState(items: page.items, categoryId: categoryId);
    } on Object {
      return null;
    }
  }

  /// Keshdan ko'rsatilgandan keyin fonda yangilash. Xato bo'lsa jim —
  /// ekranda kesh qoladi.
  Future<void> _revalidate(int revision, {String? categoryId}) async {
    try {
      final api = ref.read(catalogApiProvider);
      final page = categoryId == null
          ? await api.fetchProducts(storeType: storeType.wire)
          : await api.fetchProducts(
              storeType: storeType.wire,
              categoryId: categoryId,
            );
      if (revision != _buildRevision) return;
      final result = CatalogState(
        items: page.items,
        nextUrl: page.nextUrl,
        pagePhase: page.pagePhase,
        nextPhase: page.nextPhase,
        imagelessRevealed: state.value?.imagelessRevealed ?? false,
        unavailableRevealed: state.value?.unavailableRevealed ?? false,
        categoryId: categoryId,
      );
      _remember(result);
      state = AsyncData(result);
    } on Object {
      // Oflayn — keshdagi ko'rinish qoladi.
    }
  }

  Future<void> applyFilter({
    String? categoryId,
    String query = '',
    CatalogOptions? options,
    bool preserveDisclosure = false,
  }) async {
    // Invalidate the plain-catalog cache revalidation too, not only other
    // filter requests. Its late response must not replace this selection.
    _buildRevision++;
    final normalizedQuery = query.trim();
    // Store qidiruvi har doim butun store bo'yicha ishlaydi. Aks holda avval
    // tanlangan, UI'da ko'rinmay qolgan kategoriya natijalarni nolga tushiradi.
    final categorySearch =
        storeType == StoreType.household && initialCategoryId != null;
    final normalizedCategoryId = normalizedQuery.isEmpty
        ? categoryId
        : categorySearch
        ? (categoryId ?? initialCategoryId)
        : null;
    final revision = ++_requestRevision;
    _filterInFlight = revision;
    if (categoryId != null && categoryId.isNotEmpty) {
      // Analitika: kategoriya shu ekranning o'zida tanlandi (sessiyada bir marta).
      ref
          .read(interactionTrackerProvider)
          .recordCategoryView(categoryId, storeType: storeType);
    }
    final selection = options ?? _lastFilter?.options ?? defaultCatalogOptions;
    _lastFilter = (
      categoryId: normalizedCategoryId,
      query: normalizedQuery,
      options: selection,
    );
    try {
      await _applyFilter(
        revision: revision,
        categorySearch: categorySearch,
        normalizedCategoryId: normalizedCategoryId,
        normalizedQuery: normalizedQuery,
        options: selection,
        preserveDisclosure: preserveDisclosure,
      );
    } finally {
      if (_filterInFlight == revision) _filterInFlight = null;
    }
  }

  Future<void> _applyFilter({
    required int revision,
    required bool categorySearch,
    required String? normalizedCategoryId,
    required String normalizedQuery,
    required CatalogOptions options,
    required bool preserveDisclosure,
  }) async {
    final previous = state.value;
    // Filtr o'zgarganda spinner (yangi kontent kutilmoqda). Ayni filtrni
    // yangilashda (pull-to-refresh, reconnect) esa eski ro'yxat ekranda
    // qoladi — xato bo'lsa ham 40 ta mahsulot yo'qolib ketmaydi.
    final filterChanged =
        previous == null ||
        previous.options != options ||
        previous.categoryId != normalizedCategoryId ||
        previous.query != normalizedQuery;
    CatalogState? fallback;
    if (filterChanged) {
      fallback = ref
          .read(catalogMemoryCacheProvider)
          .read(
            _memoryKey(
              options: options,
              categoryId: normalizedCategoryId,
              query: normalizedQuery,
            ),
          );
      if (fallback == null &&
          options == defaultCatalogOptions &&
          normalizedCategoryId != null &&
          normalizedQuery.isEmpty) {
        fallback = await _cachedState(categoryId: normalizedCategoryId);
      }
      if (!ref.mounted || revision != _requestRevision) return;
      state = fallback == null
          ? const AsyncLoading()
          : AsyncData(fallback.copyWith(imagelessRevealed: false));
    } else if (!preserveDisclosure &&
        (previous.imagelessRevealed || previous.unavailableRevealed)) {
      state = AsyncData(
        previous.copyWith(imagelessRevealed: false, unavailableRevealed: false),
      );
    }
    try {
      var page = await ref
          .read(catalogApiProvider)
          .fetchProducts(
            storeType: storeType.wire,
            categoryId: normalizedCategoryId,
            query: normalizedQuery,
            options: options,
          );
      if (!ref.mounted || revision != _requestRevision) return;
      var searchFallback = false;
      if (categorySearch && normalizedQuery.isNotEmpty && page.items.isEmpty) {
        page = await ref
            .read(catalogApiProvider)
            .fetchProducts(
              storeType: storeType.wire,
              query: normalizedQuery,
              options: options,
            );
        if (!ref.mounted || revision != _requestRevision) return;
        searchFallback = true;
      }
      final result = CatalogState(
        items: page.items,
        nextUrl: page.nextUrl,
        pagePhase: page.pagePhase,
        nextPhase: page.nextPhase,
        imagelessRevealed:
            preserveDisclosure && !filterChanged && previous.imagelessRevealed,
        unavailableRevealed:
            preserveDisclosure &&
            !filterChanged &&
            previous.unavailableRevealed,
        categoryId: normalizedCategoryId,
        query: normalizedQuery,
        searchFallback: searchFallback,
        options: options,
      );
      _remember(result);
      _extraPages = 0;
      state = AsyncData(result);
      if (normalizedQuery.isNotEmpty) {
        ref
            .read(interactionTrackerProvider)
            .recordSearch(
              normalizedQuery,
              storeType: storeType,
              // 0 — mijoz so'ragan narsa topilmadi (admin analitikasida ko'rinadi).
              resultCount: result.items.length,
            );
      }
    } on Object catch (error, stack) {
      if (!ref.mounted || revision != _requestRevision) return;
      if (fallback != null) {
        state = AsyncData(fallback);
        return;
      }
      if (previous != null && (!filterChanged || error is CancelledFailure)) {
        state = AsyncData(
          previous.copyWith(
            isLoadingMore: false,
            imagelessRevealed:
                preserveDisclosure &&
                !filterChanged &&
                previous.imagelessRevealed,
            unavailableRevealed:
                preserveDisclosure &&
                !filterChanged &&
                previous.unavailableRevealed,
          ),
        );
        return;
      }
      state = AsyncError(error, stack);
    }
  }

  Future<void> refresh({
    bool resetDisclosure = true,
    bool renewSession = true,
  }) async {
    final current = state.value;
    // Yangi sessiya — keyingi tartib so'nggi ko'rishlarni hisobga oladi.
    // Tarmoq qaytganda esa tartib almashmaydi (mahsulotlar sakramasin).
    if (renewSession) ref.read(catalogRecoSessionProvider.notifier).renew();
    final filter =
        _lastFilter ??
        (
          categoryId: current?.categoryId ?? initialCategoryId,
          query: current?.query ?? '',
          options: current?.options ?? defaultCatalogOptions,
        );
    await applyFilter(
      categoryId: filter.categoryId,
      query: filter.query,
      options: filter.options,
      preserveDisclosure: !resetDisclosure,
    );
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        _filterInFlight != null ||
        state is AsyncLoading ||
        !current.canAutoLoadMore ||
        current.isLoadingMore) {
      return;
    }
    // An initial cache revalidation must not truncate an expanded/paged list.
    _buildRevision++;
    final revision = _requestRevision;
    state = AsyncData(
      current.copyWith(isLoadingMore: true, loadMoreFailure: () => null),
    );
    try {
      final page = await ref
          .read(catalogApiProvider)
          .fetchProducts(storeType: storeType.wire, nextUrl: current.nextUrl);
      if (!ref.mounted || revision != _requestRevision) return;
      final result = current.copyWith(
        items: {
          for (final product in [...current.items, ...page.items])
            product.id: product,
        }.values.toList(),
        nextUrl: () => page.nextUrl,
        pagePhase: () => page.pagePhase,
        nextPhase: () => page.nextPhase,
        isLoadingMore: false,
      );
      _remember(result);
      _extraPages++;
      state = AsyncData(result);
    } on ApiFailure catch (failure) {
      if (!ref.mounted || revision != _requestRevision) return;
      state = AsyncData(
        current.copyWith(isLoadingMore: false, loadMoreFailure: () => failure),
      );
    }
  }

  Future<void> revealImageless() async {
    final current = state.value;
    if (current == null || !current.canRevealImageless) return;
    _buildRevision++;
    state = AsyncData(current.copyWith(imagelessRevealed: true));
    await loadMore();
  }

  void hideImageless() {
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(imagelessRevealed: false));
    }
  }

  Future<void> revealUnavailable() async {
    final current = state.value;
    if (current == null || !current.canRevealUnavailable) return;
    _buildRevision++;
    state = AsyncData(current.copyWith(unavailableRevealed: true));
    if (current.nextPhase == 'image_sold_out') await loadMore();
  }

  String _memoryKey({
    String? categoryId,
    String query = '',
    CatalogOptions options = defaultCatalogOptions,
  }) {
    // Ayrim unit-testlarda prefs/locale providerlari ataylab ulanmagan.
    // Xotira keshi optimizatsiya xolos, shuning uchun suffix olinmasa ham
    // katalogning asosiy ishlashini buzmasligi kerak.
    var suffix = '';
    try {
      suffix = ref.read(cacheKeySuffixProvider)();
    } on Object {
      // Test yoki minimal embed muhiti — store/filter kalitining o'zi yetadi.
    }
    final key = '${storeType.wire}|$suffix|${categoryId ?? ''}|${query.trim()}';
    return options == defaultCatalogOptions ? key : 'filtered|$options|$key';
  }

  /// [fromNetwork] `false` — diskdagi eski nusxa: u "yangi" hisoblanmaydi va
  /// keyingi kirishda albatta fonda qayta so'raladi.
  void _remember(CatalogState value, {bool fromNetwork = true}) {
    if (!ref.mounted) return;
    ref
        .read(catalogMemoryCacheProvider)
        .write(
          _memoryKey(
            categoryId: value.categoryId,
            query: value.query,
            options: value.options,
          ),
          value.copyWith(
            isLoadingMore: false,
            loadMoreFailure: () => null,
            imagelessRevealed: false,
            unavailableRevealed: false,
          ),
          fresh: fromNetwork,
        );
  }
}

/// Avval ochilgan mahsulot keshda bo'lsa, tarmoq shuncha kutiladi; javob
/// kechiksa kesh darhol ko'rsatiladi, yangi ma'lumot kelganda almashadi.
const productDetailCacheGrace = Duration(milliseconds: 1200);

/// Keshdan ko'rsatilgan provider yangilanganda tarmoqqa ikkinchi marta
/// chiqmasin: fonda kelgan javob shu yerda bir martalik turadi.
class _DetailHandoff {
  AsyncValue<ProductDetail>? value;
}

final _detailHandoffProvider = Provider.autoDispose
    .family<_DetailHandoff, String>((ref, key) => _DetailHandoff());

final productDetailProvider = FutureProvider.autoDispose
    .family<ProductDetail, String>((ref, id) async {
      ref.watch(connectivityRecoveryProvider);
      final language = ref.watch(apiLangProvider);
      final script = ref.watch(uzScriptProvider);
      final owner = ref.watch(accountScopeProvider);
      final key = productDetailCacheKey(
        id,
        '${language}_${script.name}',
        owner,
      );
      final handoff = ref.watch(_detailHandoffProvider(key));
      final api = ref.watch(catalogApiProvider);
      final fresh = handoff.value;
      handoff.value = null;
      if (fresh != null) return fresh.requireValue;
      // Kesh o'qilguncha xato bo'lsa ham "ushlanmagan xato" bo'lmasin;
      // pastdagi await'lar xatoni baribir oladi.
      final network = api.fetchDetail(id)..ignore();
      // Oflayn yoki sekin tarmoq: mahsulot avval ochilgan bo'lsa keshdan.
      ProductDetail? cached;
      try {
        final raw = await ref.read(jsonDiskCacheProvider).read(key);
        if (raw != null) cached = ProductDetail.fromJson(raw);
      } on Object {
        cached = null; // kesh ishlamasa tarmoq javobi kutiladi
      }
      if (cached == null) return network;
      try {
        return await network.timeout(productDetailCacheGrace);
      } on TimeoutException {
        unawaited(
          AsyncValue.guard(() => network).then((result) {
            if (!ref.mounted) return;
            if (result.error is NetworkFailure ||
                result.error is ServerFailure) {
              return;
            }
            handoff.value = result;
            ref.invalidateSelf();
          }),
        );
        return cached;
      } on NetworkFailure {
        return cached;
      } on ServerFailure {
        return cached;
      }
    });

final productReviewsProvider = FutureProvider.autoDispose
    .family<List<ProductReview>, String>((ref, productId) async {
      ref.watch(apiLangProvider);
      ref.watch(uzScriptProvider);
      final page = await ref.watch(catalogApiProvider).fetchReviews(productId);
      return page.items;
    });
