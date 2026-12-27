import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/theme/contrast.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../core/utils/debouncer.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/cart_controller.dart';
import '../../cart/presentation/widgets/meat_weight.dart';
import '../../home/data/home_models.dart';
import '../../home/domain/home_controller.dart';
import '../../home/presentation/widgets/store_hours_line.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../recommendations/domain/personal_sections_provider.dart';
import '../../store/data/store_models.dart';
import '../../store/domain/store_landing_controller.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../data/catalog_api.dart';
import '../data/category_banners.dart';
import '../data/product_models.dart';
import '../domain/catalog_controller.dart';
import 'widgets/category_product_banners.dart';
import 'widgets/household_catalog_navigation.dart';
import 'widgets/household_filters.dart';
import 'widgets/household_shelf.dart';
import 'widgets/household_showcase.dart';
import 'widgets/household_subcategory_chips.dart';
import 'widgets/imageless_reveal.dart';
import 'widgets/meat_product_card.dart';
import 'widgets/product_card.dart';
import 'widgets/product_image.dart';
import 'widgets/search_suggestion_chips.dart';
import 'widgets/shashlik_cart_bar.dart';
import 'widgets/shashlik_catalog.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({
    required this.storeType,
    this.initialCategoryId,
    this.searchOnly = false,
    this.initialQuery = '',
    super.key,
  });

  final StoreType storeType;
  final String? initialCategoryId;
  final bool searchOnly;
  final String initialQuery;

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _debouncer = Debouncer(const Duration(milliseconds: 350));
  bool get _isHouseholdCategory =>
      widget.storeType == StoreType.household &&
      !widget.searchOnly &&
      widget.initialCategoryId?.isNotEmpty == true;
  var _initialCategoryLoading = false;
  var _shashlikSection = ShashlikSection.kebabs;

  void _resetShashlikScroll() {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  CatalogOptions _options = defaultCatalogOptions;

  void _changeOptions(CatalogOptions options) {
    if (options == _options) return;
    _debouncer.cancel();
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    setState(() => _options = options);
    ref
        .read(catalogControllerProvider(widget.storeType).notifier)
        .applyFilter(
          categoryId: widget.initialCategoryId,
          query: _searchController.text,
          options: options,
        );
  }

  Widget _filters(AsyncValue<CatalogState> catalog) => SliverToBoxAdapter(
    child: IgnorePointer(
      ignoring: catalog.isLoading && catalog.value == null,
      child: HouseholdFilters(options: _options, onChanged: _changeOptions),
    ),
  );

  /// Do'kon sarlavhasi bosh sahifadagi kartochka nomi bilan bir xil
  /// («Xozmak»): sarlavha — do'kon tanlash tugmasi, tanlov oynasida ham shu
  /// nom turadi. Bosh sahifa yuklanmagan bo'lsa (havola) — eski nom.
  String _hubStoreTitle(String fallback) {
    final home = ref.exists(homeControllerProvider)
        ? ref.watch(homeControllerProvider).value
        : null;
    for (final item in home?.storeHub ?? const <StoreHubItem>[]) {
      final label = item.label.trim();
      if (item.storeType == widget.storeType && label.isNotEmpty) return label;
    }
    return fallback;
  }

  Widget _gridChunk(List<ProductSummary> items, int start, int end) =>
      _productGridChunk(items, start, end);

  Widget _productGridChunk(List<ProductSummary> items, int start, int end) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        start == 0 ? AppSpacing.md : AppSpacing.sm,
        AppSpacing.screenH,
        0,
      ),
      // SliverLayoutBuilder yo'q: u har scroll kadrida butun grid'ni qayta
      // qurardi. Kenglik delegate'ning getLayout'ida olinadi.
      sliver: Builder(
        builder: (context) => SliverGrid(
          gridDelegate: ProductCard.browsingGridDelegate(
            context,
            spacing: _supportsPhotoCategoryLanding ? 12 : AppSpacing.sm,
            marketplace: _supportsPhotoCategoryLanding,
            hasCategoryHeading:
                _isHouseholdCategory &&
                ref
                        .read(catalogControllerProvider(widget.storeType))
                        .value
                        ?.searchFallback ==
                    true,
            // Kam qoldiqli mahsulot bor bo'lsa — butun ro'yxat bo'yicha,
            // bo'laklar balandligi bir xil qolsin.
            hasStockLine: items.any(ProductStockLeftLine.shows),
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final product = items[start + index];
            final otherCategory =
                _isHouseholdCategory &&
                ref
                        .read(catalogControllerProvider(widget.storeType))
                        .value
                        ?.searchFallback ==
                    true &&
                product.category != null &&
                product.category!.id != widget.initialCategoryId;
            final searchText = _searchController.text.trim();
            final card = ProductCard(
              product: product,
              storeType: widget.storeType,
              browsingLayout: true,
              marketplace: _supportsPhotoCategoryLanding,
              track: ProductTrack(
                source: searchText.isNotEmpty
                    ? 'search'
                    : widget.initialCategoryId != null
                    ? 'category'
                    : 'grid',
                position: start + index,
                query: searchText.isEmpty ? null : searchText,
              ),
              onTap: otherCategory
                  ? () => context.push(
                      Routes.storeCategoryProducts(
                        widget.storeType.wire,
                        product.category!.id,
                        query: _searchController.text.trim(),
                      ),
                    )
                  : null,
            );
            if (!otherCategory) return card;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    product.category!.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // Grid balandligi shu o'lcham (12, 2 qator) bilan hisoblangan.
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(fontSize: 12),
                  ),
                ),
                Expanded(child: card),
              ],
            );
          }, childCount: end - start),
        ),
      ),
    );
  }

  bool get _supportsPhotoCategoryLanding =>
      widget.storeType == StoreType.household;

  bool get _isPhotoCategoryLanding =>
      _supportsPhotoCategoryLanding &&
      !widget.searchOnly &&
      (widget.initialCategoryId?.isEmpty ?? true);

  bool get _isMeatCatalog =>
      widget.storeType == StoreType.meat &&
      (widget.initialCategoryId?.isEmpty ?? true);

  bool get _isShashlikCatalog =>
      widget.storeType == StoreType.shashlik &&
      (widget.initialCategoryId?.isEmpty ?? true);

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    _scrollController.addListener(_onScroll);
    _initialCategoryLoading = widget.initialCategoryId?.isNotEmpty ?? false;
    if (_initialCategoryLoading) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _applyInitialCategory(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategoryId != oldWidget.initialCategoryId ||
        widget.initialQuery != oldWidget.initialQuery) {
      _debouncer.cancel();
      _searchController.text = widget.initialQuery;
      _initialCategoryLoading = widget.initialCategoryId?.isNotEmpty ?? false;
      if (_initialCategoryLoading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _applyInitialCategory();
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    _debouncer.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || !_scrollController.hasClients || _isShashlikCatalog) {
      return;
    }
    if (_scrollController.position.extentAfter < 500) {
      final value = ref.read(catalogControllerProvider(widget.storeType)).value;
      if (value?.loadMoreFailure != null) return;
      ref.read(catalogControllerProvider(widget.storeType).notifier).loadMore();
    }
  }

  void _revealImageless() {
    ref
        .read(catalogControllerProvider(widget.storeType).notifier)
        .revealImageless();
  }

  Widget _revealBoundary(CatalogState? value, Widget child, {bool? enabled}) =>
      ImagelessRevealBoundary(
        controller: _scrollController,
        enabled: enabled ?? (value?.canRevealImageless ?? false),
        onReveal: _revealImageless,
        child: child,
      );

  /// Guruhlash nomlarni normallashtirib saralaydi — har qurilishda (bitta
  /// build'da 3 marta) qayta hisoblanmasin: ro'yxat o'zgargandagina.
  List<ProductSummary>? _shashlikGroupsSource;
  ShashlikCatalogGroups? _shashlikGroupsCache;

  ShashlikCatalogGroups _shashlikGroups(List<ProductSummary> items) {
    final cached = _shashlikGroupsCache;
    if (cached != null && identical(_shashlikGroupsSource, items)) {
      return cached;
    }
    _shashlikGroupsSource = items;
    return _shashlikGroupsCache = ShashlikCatalogGroups.fromProducts(items);
  }

  Future<void> _applyInitialCategory() async {
    try {
      try {
        await ref.read(catalogControllerProvider(widget.storeType).future);
      } on Object {
        // Xato ekranda ko'rsatiladi; "Qayta urinish" shu kategoriyani so'raydi.
        return;
      }
      if (!mounted) return;
      if (ref
                  .read(catalogControllerProvider(widget.storeType))
                  .value
                  ?.categoryId ==
              widget.initialCategoryId &&
          widget.initialQuery.isEmpty) {
        return;
      }
      await ref
          .read(catalogControllerProvider(widget.storeType).notifier)
          .applyFilter(
            categoryId: widget.initialCategoryId,
            query: widget.initialQuery,
          );
    } finally {
      if (mounted) setState(() => _initialCategoryLoading = false);
    }
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debouncer(() {
      _applySearch(value);
    });
  }

  void _submitSearch([String? value]) {
    _debouncer.cancel();
    _applySearch(value ?? _searchController.text);
  }

  void _applySearch(String value) {
    ref
        .read(catalogControllerProvider(widget.storeType).notifier)
        .applyFilter(
          categoryId: _isHouseholdCategory ? widget.initialCategoryId : null,
          query: value,
        );
  }

  void _clearSearch() {
    _debouncer.cancel();
    _searchController.clear();
    // Controller.clear web/text-input implementatsiyasida onChanged'ni ham
    // uyg'otishi mumkin; u rejalashtirgan ikkinchi so'rovni bekor qilamiz.
    _debouncer.cancel();
    setState(() {});
    _applySearch('');
  }

  Future<void> _selectCategory(String? categoryId) async {
    _debouncer.cancel();
    _searchController.clear();
    // Controller.clear ayrim Web text-input implementatsiyalarida callback
    // rejalashtirishi mumkin; category so'rovini u bosib ketmasin.
    _debouncer.cancel();
    await ref
        .read(catalogControllerProvider(widget.storeType).notifier)
        .applyFilter(categoryId: categoryId);
  }

  void _goBack() => appBack(context);

  void _openCategorySearch() {
    context.push(Routes.storeCatalogSearch(widget.storeType.wire));
  }

  void _openPhotoCategory(ProductCategory category) {
    context.push(
      Routes.storeCategoryProducts(widget.storeType.wire, category.id),
    );
  }

  void _selectHouseholdShortcut(String? id) {
    // Chip landing'ni bitta qatorga (6 ta oldindan ko'rinish) qisqartirardi —
    // ekranning qolgani bo'sh turardi va to'liq ro'yxat uchun yana «Barchasi»ni
    // bosish kerak edi. Endi kategoriya chipi uning to'liq ro'yxatini darhol
    // ochadi; «Barchasi» chipi — landing'ning o'zi.
    if (id != null) {
      final categories =
          ref.read(storeLandingProvider(widget.storeType)).value?.categories ??
          const <ProductCategory>[];
      for (final category in categories) {
        if (category.id == id) {
          _openPhotoCategory(category);
          return;
        }
      }
    }
    _changeOptions(defaultCatalogOptions);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final landing = ref.watch(storeLandingProvider(widget.storeType));
    // Faqat soni va jami: har +/- bosilganda butun katalog qayta qurilmasin
    // (kartalar o'z miqdorini o'zi kuzatadi).
    final (cartQuantity, cartSubtotal) = ref.watch(
      cartControllerProvider(widget.storeType).select(
        (cart) => (
          (_isShashlikCatalog || _isMeatCatalog
                  ? cart.value?.cart.items.length
                  : cart.value?.cart.totalQuantity) ??
              0,
          cart.value?.cart.subtotal ?? '0',
        ),
      ),
    );

    if (_isPhotoCategoryLanding) {
      return _buildPhotoCategoryLanding(
        context,
        l10n: l10n,
        landing: landing,
        cartQuantity: cartQuantity,
        cartSubtotal: cartSubtotal,
      );
    }

    final watchedCatalog = ref.watch(
      catalogControllerProvider(widget.storeType),
    );
    final initialCategory = widget.initialCategoryId;
    final hasMatchingInitialCategory =
        initialCategory != null &&
        watchedCatalog.value?.categoryId == initialCategory &&
        (widget.initialQuery.isEmpty ||
            watchedCatalog.value?.query == widget.initialQuery);
    final catalog = _initialCategoryLoading && !hasMatchingInitialCategory
        ? const AsyncValue<CatalogState>.loading()
        : watchedCatalog;
    if (_isMeatCatalog) {
      return _buildMeatCatalog(
        context,
        l10n: l10n,
        catalog: catalog,
        cartQuantity: cartQuantity,
        cartSubtotal: cartSubtotal,
      );
    }
    if (_isShashlikCatalog) {
      return _buildShashlikCatalog(
        context,
        l10n: l10n,
        catalog: catalog,
        cartQuantity: cartQuantity,
        cartSubtotal: cartSubtotal,
      );
    }
    final isSearching = _searchController.text.trim().isNotEmpty;
    final showSearchField = !_supportsPhotoCategoryLanding || widget.searchOnly;
    // Faqat tayyor ro'yxatda: loading paytida `value` eski filtrniki.
    if (catalog is AsyncData<CatalogState> && catalog.value.canAutoLoadMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
    }

    // Snackbar'lar SHU ekranning Scaffold'i bo'yicha joylashsin: floating
    // snackbar o'z Scaffold'ining bottomNavigationBar'idan YUQORIDA chiziladi.
    // Busiz u tashqi shell Scaffold'iga tegishli bo'lib, pastdagi yashil
    // "SAVAT" panelini to'sib qo'yardi.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: MarketplaceSurface.canvas,
        body: _revealBoundary(
          catalog.value,
          RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(storeLandingProvider(widget.storeType));
              if (_isHouseholdCategory) {
                ref.invalidate(
                  categoryBannersProvider(widget.initialCategoryId!),
                );
              }
              await ref
                  .read(catalogControllerProvider(widget.storeType).notifier)
                  .refresh();
            },
            child: CustomScrollView(
              key: PageStorageKey('catalog-${widget.storeType.wire}'),
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: MarketplaceSurface.canvas,
                  surfaceTintColor: Colors.transparent,
                  leading: IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  title: switch (_catalogTitle(
                    l10n,
                    widget.storeType,
                    landing.value,
                    categoryId: widget.initialCategoryId,
                    searchOnly: widget.searchOnly,
                  )) {
                    // Do'kon tanlash faqat do'konning asosiy ekranida.
                    final title
                        when widget.initialCategoryId == null &&
                            !widget.searchOnly =>
                      StoreTitleWithHours(
                        storeType: widget.storeType,
                        title: Text(
                          _hubStoreTitle(title),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    final title => Text(title),
                  },
                  actions: [
                    if (_supportsPhotoCategoryLanding &&
                        !widget.searchOnly &&
                        !_isHouseholdCategory)
                      IconButton(
                        key: ValueKey('${widget.storeType.wire}-search-button'),
                        tooltip: l10n.commonSearch,
                        onPressed: _openCategorySearch,
                        icon: const Icon(Icons.search),
                      ),
                    IconButton(
                      key: const ValueKey('catalog-cart-button'),
                      tooltip: l10n.navCart,
                      onPressed: () => goToStoreTab(
                        context,
                        widget.storeType,
                        StoreTab.cart,
                      ),
                      icon: Badge(
                        isLabelVisible: cartQuantity > 0,
                        label: Text(
                          cartQuantity > 99 ? '99+' : '$cartQuantity',
                        ),
                        child: const Icon(Icons.shopping_bag_outlined),
                      ),
                    ),
                  ],
                  bottom: showSearchField
                      ? PreferredSize(
                          preferredSize: const Size.fromHeight(68),
                          child: ColoredBox(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.screenH,
                                AppSpacing.xs,
                                AppSpacing.screenH,
                                AppSpacing.sm,
                              ),
                              child: TextField(
                                key: const ValueKey('catalog-search-field'),
                                controller: _searchController,
                                autofocus: widget.searchOnly,
                                onChanged: _onSearchChanged,
                                onSubmitted: _submitSearch,
                                textInputAction: TextInputAction.search,
                                decoration: InputDecoration(
                                  hintText: l10n.catalogSearchHint,
                                  prefixIcon: IconButton(
                                    tooltip: l10n.commonSearch,
                                    onPressed: _submitSearch,
                                    icon: const Icon(Icons.search),
                                  ),
                                  suffixIcon: _searchController.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: l10n.commonClose,
                                          onPressed: _clearSearch,
                                          icon: const Icon(Icons.close),
                                        ),
                                  suffixIconConstraints: const BoxConstraints(
                                    minHeight: 48,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
                if (_isHouseholdCategory) ...[
                  if (!isSearching)
                    SliverToBoxAdapter(child: _subcategoryChips(landing.value)),
                  SliverToBoxAdapter(
                    key: const ValueKey('category-banner-slot'),
                    child: isSearching
                        ? const SizedBox.shrink()
                        : _categoryBannerSection(),
                  ),
                  SliverToBoxAdapter(
                    key: const ValueKey('category-search-slot'),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: TextField(
                        key: const ValueKey('catalog-search-field'),
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        onSubmitted: _submitSearch,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: l10n.categorySearchHint,
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.surface,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l10n.commonClose,
                                  onPressed: _clearSearch,
                                  icon: const Icon(Icons.close),
                                ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Text(
                        isSearching
                            ? l10n.commonSearch
                            : l10n.categoryProductsTitle,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
                if (widget.searchOnly &&
                    widget.storeType == StoreType.household &&
                    !isSearching)
                  SliverToBoxAdapter(
                    child: SearchSuggestionChips(
                      storeType: widget.storeType,
                      onQuery: (query) {
                        _searchController.text = query;
                        setState(() {});
                        _submitSearch(query);
                      },
                      onCollection: (id, title) => context.push(
                        Routes.storeCollectionProducts(
                          widget.storeType.wire,
                          id,
                          title: title,
                        ),
                      ),
                    ),
                  ),
                if (_supportsPhotoCategoryLanding && !_initialCategoryLoading)
                  _filters(catalog),
                if (!isSearching && !_supportsPhotoCategoryLanding)
                  ..._landingSlivers(context, landing),
                ..._catalogSlivers(context, catalog, isSearching: isSearching),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: cartQuantity > 0 ? AppSpacing.huge : AppSpacing.xxl,
                  ),
                ),
              ],
            ),
          ),
        ).withMarketplaceBackground(storeType: widget.storeType),
        bottomNavigationBar: cartQuantity == 0
            ? null
            : ShashlikCartBar(
                key: const ValueKey('catalog-mini-cart'),
                storeType: widget.storeType,
                quantity: cartQuantity,
                subtotal: cartSubtotal,
                onTap: () =>
                    goToStoreTab(context, widget.storeType, StoreTab.cart),
              ),
      ),
    );
  }

  Widget _buildMeatCatalog(
    BuildContext context, {
    required AppLocalizations l10n,
    required AsyncValue<CatalogState> catalog,
    required int cartQuantity,
    required String cartSubtotal,
  }) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: StoreTitleWithHours(
          storeType: StoreType.meat,
          title: Text(
            l10n.meatShop,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('catalog-cart-button'),
            tooltip: l10n.navCart,
            onPressed: () =>
                goToStoreTab(context, StoreType.meat, StoreTab.cart),
            icon: Badge(
              isLabelVisible: cartQuantity > 0,
              label: Text(cartQuantity > 99 ? '99+' : '$cartQuantity'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref
            .read(catalogControllerProvider(StoreType.meat).notifier)
            .refresh(),
        child: switch (catalog) {
          AsyncData(:final value) when value.items.isNotEmpty =>
            MeatCatalogList(
              products: value.items,
              controller: _scrollController,
              search: _searchController,
              autoFocus: widget.searchOnly,
            ),
          AsyncData() => CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: StoreEmptyView(
                  icon: Icons.inventory_2_outlined,
                  title: l10n.catalogEmpty,
                ),
              ),
            ],
          ),
          AsyncError(:final error) => CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: StoreErrorView(
                  message: error is ApiFailure
                      ? error.localize(l10n)
                      : l10n.errorUnknown,
                  onRetry: () => ref
                      .read(catalogControllerProvider(StoreType.meat).notifier)
                      .refresh(),
                ),
              ),
            ],
          ),
          _ => const OrnamentLoading(),
        },
      ),
      bottomNavigationBar: ShashlikCartBar(
        storeType: widget.storeType,
        quantity: cartQuantity,
        quantityLabel: ref.watch(
          cartControllerProvider(
            StoreType.meat,
          ).select((s) => meatCartSummary(l10n, s.value?.cart)),
        ),
        subtotal: cartSubtotal,
        onTap: () => goToStoreTab(context, StoreType.meat, StoreTab.cart),
      ),
    ),
  );

  Widget _buildShashlikCatalog(
    BuildContext context, {
    required AppLocalizations l10n,
    required AsyncValue<CatalogState> catalog,
    required int cartQuantity,
    required String cartSubtotal,
  }) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: _goBack,
          icon: const Icon(Icons.arrow_back),
        ),
        title: StoreTitleWithHours(
          storeType: StoreType.shashlik,
          title: Text(
            _hubStoreTitle(l10n.storeShashlik),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          IconButton(
            key: const ValueKey('catalog-cart-button'),
            tooltip: l10n.navCart,
            onPressed: () =>
                goToStoreTab(context, StoreType.shashlik, StoreTab.cart),
            icon: Badge(
              isLabelVisible: cartQuantity > 0,
              label: Text(cartQuantity > 99 ? '99+' : '$cartQuantity'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_searchController.text.isEmpty &&
              MediaQuery.sizeOf(context).height > 520)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.shashlikSubtitle,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              key: const ValueKey('shashlik-search'),
              autofocus: widget.searchOnly,
              controller: _searchController,
              onChanged: (_) {
                _resetShashlikScroll();
                setState(() {});
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.shashlikSearchHint,
                hintMaxLines: 1,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: const Color(0xffF6F6F8),
                isDense: true,
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(16),
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.commonClose,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _resetShashlikScroll();
                          setState(_searchController.clear);
                          FocusScope.of(context).unfocus();
                        },
                      ),
              ),
            ),
          ),
          if (_searchController.text.trim().isEmpty &&
              MediaQuery.viewInsetsOf(context).bottom == 0)
            ShashlikSectionSelector(
              selected: _shashlikSection,
              onSelected: (value) {
                _resetShashlikScroll();
                setState(() => _shashlikSection = value);
              },
            )
          else
            const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref
                  .read(catalogControllerProvider(StoreType.shashlik).notifier)
                  .refresh(),
              child: switch (catalog) {
                AsyncData(:final value) when value.items.isNotEmpty =>
                  ShashlikCatalogList(
                    groups: _shashlikGroups(value.items),
                    section: _shashlikSection,
                    query: _searchController.text,
                    controller: _scrollController,
                  ),
                AsyncData() => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: StoreEmptyView(
                        icon: Icons.inventory_2_outlined,
                        title: l10n.catalogEmpty,
                      ),
                    ),
                  ],
                ),
                AsyncError(:final error) => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: StoreErrorView(
                        message: error is ApiFailure
                            ? error.localize(l10n)
                            : l10n.errorUnknown,
                        onRetry: () => ref
                            .read(
                              catalogControllerProvider(
                                StoreType.shashlik,
                              ).notifier,
                            )
                            .refresh(),
                      ),
                    ),
                  ],
                ),
                _ => const OrnamentLoading(),
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: ShashlikCartBar(
        storeType: widget.storeType,
        quantity: cartQuantity,
        quantityLabel: ref.watch(
          cartControllerProvider(
            StoreType.shashlik,
          ).select((s) => shashlikCartSummary(l10n, s.value?.cart)),
        ),
        subtotal: cartSubtotal,
        onTap: () => goToStoreTab(context, StoreType.shashlik, StoreTab.cart),
      ),
    ),
  );

  Widget _buildPhotoCategoryLanding(
    BuildContext context, {
    required AppLocalizations l10n,
    required AsyncValue<StoreLandingData> landing,
    required int cartQuantity,
    required String cartSubtotal,
  }) {
    final title = landing.value?.header.label.trim();
    final catalog = ref.watch(catalogControllerProvider(widget.storeType));
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.white,
        body: _revealBoundary(
          catalog.value,
          RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(storeLandingProvider(widget.storeType));
              ref.invalidate(personalSectionsProvider(widget.storeType));
              await ref
                  .read(catalogControllerProvider(widget.storeType).notifier)
                  .refresh();
            },
            child: CustomScrollView(
              key: PageStorageKey(
                'catalog-${widget.storeType.wire}-categories',
              ),
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  floating: true,
                  centerTitle: false,
                  titleSpacing: 0,
                  titleTextStyle: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  backgroundColor: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  leading: IconButton(
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    onPressed: _goBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  title: Text(
                    _hubStoreTitle(
                      title == null || title.isEmpty
                          ? _storeName(l10n, widget.storeType)
                          : title,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: [
                    IconButton(
                      key: const ValueKey('catalog-cart-button'),
                      tooltip: l10n.navCart,
                      onPressed: () => goToStoreTab(
                        context,
                        widget.storeType,
                        StoreTab.cart,
                      ),
                      icon: Badge(
                        isLabelVisible: cartQuantity > 0,
                        label: Text(
                          cartQuantity > 99 ? '99+' : '$cartQuantity',
                        ),
                        child: const Icon(Icons.shopping_bag_outlined),
                      ),
                    ),
                  ],
                  bottom: PreferredSize(
                    preferredSize: Size.fromHeight(
                      HouseholdCatalogNavigation.searchHeight(context),
                    ),
                    child: HouseholdCatalogNavigation(
                      searchOnly: true,
                      categories: const [],
                      selectedId: null,
                      onSearch: _openCategorySearch,
                      onCategories: () =>
                          context.push(Routes.householdCategories),
                      onSelected: _selectHouseholdShortcut,
                    ),
                  ),
                ),
                if (landing.value case final data?) ...[
                  if (_options == defaultCatalogOptions)
                    SliverToBoxAdapter(
                      child: HouseholdShowcase(
                        landing: data,
                        onCategory: _selectHouseholdShortcut,
                        onProduct: (id) {
                          _trackBanner('showcase', productId: id);
                          openStoreProduct(context, StoreType.household, id);
                        },
                      ),
                    ),
                  if (data.categories.isNotEmpty)
                    SliverToBoxAdapter(
                      child: HouseholdCategoryShortcuts(
                        categories: data.categories,
                        selectedId: null,
                        onSelected: _selectHouseholdShortcut,
                      ),
                    ),
                ],
                _filters(catalog),
                ..._catalogSlivers(
                  context,
                  catalog,
                  isSearching: false,
                  sections: mergeStoreSections(
                    ref
                            .watch(personalSectionsProvider(widget.storeType))
                            .value ??
                        const [],
                    landing.value?.sections ?? const [],
                  ),
                ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xxl),
                ),
              ],
            ),
          ).withMarketplaceBackground(storeType: widget.storeType),
        ),
        bottomNavigationBar: ShashlikCartBar(
          key: ValueKey('${widget.storeType.wire}-cart-bar'),
          storeType: widget.storeType,
          quantity: cartQuantity,
          subtotal: cartSubtotal,
          onTap: () => goToStoreTab(context, widget.storeType, StoreTab.cart),
        ),
      ),
    );
  }

  List<Widget> _landingSlivers(
    BuildContext context,
    AsyncValue<StoreLandingData> landing,
  ) {
    final data = landing.value;
    if (data == null) {
      return const [];
    }
    final catalogState = ref
        .watch(catalogControllerProvider(widget.storeType))
        .value;
    // Do'kon butunlay bo'sh: banner va kategoriyalar bo'sh holatni
    // to'smasin. Tanlangan bo'sh kategoriyada chiplar qoladi (qaytish uchun).
    if (catalogState != null &&
        catalogState.items.isEmpty &&
        catalogState.categoryId == null &&
        catalogState.query.isEmpty) {
      return const [];
    }

    final visibleCategories = data.categories;
    final heroBanner = data.banners.isEmpty ? null : data.banners.first;
    // Faqat matnli hero AppBar sarlavhasini takrorlardi — rasm yoki
    // banner bo'lsagina ko'rsatiladi.
    final showHero =
        widget.storeType != StoreType.meat &&
        (heroBanner != null ||
            (data.header.showHeader && data.header.imageUrl != null));
    return [
      if (showHero)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.lg,
            AppSpacing.screenH,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: _StoreHero(
              header: data.header,
              banner: heroBanner,
              onTap: heroBanner == null ? null : () => _onBannerTap(heroBanner),
            ),
          ),
        ),
      if (visibleCategories.isNotEmpty)
        SliverToBoxAdapter(
          child: _CategoryRail(
            categories: visibleCategories,
            selectedId: catalogState?.categoryId,
            onSelected: _selectCategory,
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
    ];
  }

  Widget _categoryBannerSection() {
    final banners = ref
        .watch(categoryBannersProvider(widget.initialCategoryId!))
        .value;
    if (banners == null || banners.items.isEmpty) {
      return const SizedBox.shrink();
    }
    return CategoryProductBanners(
      banners: banners.items,
      hasMore: banners.nextUrl != null,
      loadMoreFailed: banners.loadMoreFailed,
      onLoadMore: () => ref
          .read(categoryBannersProvider(widget.initialCategoryId!).notifier)
          .loadMore(),
      onTap: (banner) =>
          openStoreProduct(context, StoreType.household, banner.product.id),
    );
  }

  /// Asosiy bo'lim ichidagi ichki kategoriyalar (masalan «Asboblar» →
  /// «Otvyortkalar»). Tanlov shu ekranni almashtiradi — orqaga bosilganda
  /// do'kon sahifasiga qaytiladi, kategoriyalar ustma-ust yig'ilmaydi.
  Widget _subcategoryChips(StoreLandingData? landing) {
    final selected = widget.initialCategoryId;
    final root = householdCategoryRoot(
      landing?.categories ?? const [],
      selected,
    );
    if (root == null || selected == null) return const SizedBox.shrink();
    return HouseholdSubcategoryChips(
      root: root,
      selectedId: selected,
      onSelect: (id) => context.pushReplacement(
        Routes.storeCategoryProducts(widget.storeType.wire, id),
      ),
    );
  }

  List<Widget> _householdFeed(
    BuildContext context,
    List<ProductSummary> items,
    List<ProductSection> sections, {
    bool hasMore = false,
  }) {
    final shelves = HouseholdShelf.collections(
      AppLocalizations.of(context),
      sections,
      items,
    );
    if (shelves.isEmpty) return [_gridChunk(items, 0, items.length)];
    final shelfIds = {
      for (final shelf in shelves)
        for (final product in shelf.products) product.id,
    };
    final grid = items.where((p) => !shelfIds.contains(p.id)).toList();
    final columns = ProductCard.marketplaceColumns(
      MediaQuery.sizeOf(context).width - 2 * AppSpacing.screenH,
      12,
    );
    final slivers = <Widget>[];
    var start = 0;
    for (var i = 0; i < shelves.length; i++) {
      final want = columns * (i == 0 ? 2 : 3);
      final end = (start + want).clamp(start, grid.length);
      // Bo'limlar ko'p bo'lsa (server vitrinasi): ro'yxat hali yuklanayotganda
      // qolganlari oxirida ustma-ust chiqmasin — keyingi sahifa kelganda
      // o'z joyiga, mahsulotlar orasiga tushadi.
      if (i >= HouseholdShelf.legacyLimit && hasMore && end - start < want) {
        break;
      }
      if (end > start) slivers.add(_gridChunk(grid, start, end));
      final shelf = shelves[i];
      final collectionId = shelf.collectionId;
      slivers.add(
        SliverToBoxAdapter(
          child: HouseholdShelf(
            section: shelf,
            index: i,
            onSeeAll: collectionId == null
                ? null
                : () => context.push(
                    Routes.storeCollectionProducts(
                      widget.storeType.wire,
                      collectionId,
                      title: shelf.title,
                    ),
                  ),
          ),
        ),
      );
      start = end;
    }
    if (start < grid.length) slivers.add(_gridChunk(grid, start, grid.length));
    return slivers;
  }

  List<Widget> _catalogSlivers(
    BuildContext context,
    AsyncValue<CatalogState> catalog, {
    required bool isSearching,
    List<ProductSection> sections = const [],
  }) {
    final l10n = AppLocalizations.of(context);
    final visibleItems =
        catalog.value?.visibleItems ?? const <ProductSummary>[];
    return switch (catalog) {
      AsyncData(:final value) when value.items.isEmpty => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StoreEmptyView(
            icon: Icons.inventory_2_outlined,
            title: isSearching || _options != defaultCatalogOptions
                ? l10n.searchEmpty
                : l10n.catalogEmpty,
            action: _options != defaultCatalogOptions
                ? FilledButton.tonal(
                    onPressed: () => _changeOptions(defaultCatalogOptions),
                    child: Text(l10n.catalogReset),
                  )
                : isSearching
                ? FilledButton.tonalIcon(
                    onPressed: () => pushAuthenticated(
                      context,
                      ref,
                      Routes.requestsFor(
                        kind: 'missing_product',
                        storeType: widget.storeType.wire,
                      ),
                      reason: 'request',
                    ),
                    icon: const Icon(Icons.add_shopping_cart),
                    label: Text(l10n.supportRequestProductAction),
                  )
                : null,
          ),
        ),
      ],
      AsyncData(:final value) => [
        if (_isHouseholdCategory &&
            value.searchFallback &&
            value.query.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                l10n.categorySearchFallback,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        if (_isPhotoCategoryLanding &&
            _options == defaultCatalogOptions &&
            value.query.isEmpty)
          ..._householdFeed(
            context,
            visibleItems,
            sections,
            hasMore: value.canAutoLoadMore,
          )
        else if (visibleItems.isNotEmpty)
          _gridChunk(visibleItems, 0, visibleItems.length),
        if (value.canRevealUnavailable)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: OutlinedButton(
                  onPressed: () => ref
                      .read(
                        catalogControllerProvider(widget.storeType).notifier,
                      )
                      .revealUnavailable(),
                  child: Text(
                    l10n.catalogUnavailableShow,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        if (value.canRevealImageless)
          SliverToBoxAdapter(
            child: ImagelessRevealPrompt(onReveal: _revealImageless),
          ),
        if (value.isLoadingMore) const OrnamentLoadingSliver(compact: true),
        if (value.loadMoreFailure != null)
          SliverToBoxAdapter(
            child: Center(
              child: TextButton(
                onPressed: () => ref
                    .read(catalogControllerProvider(widget.storeType).notifier)
                    .loadMore(),
                child: Text(l10n.commonRetry),
              ),
            ),
          ),
      ],
      AsyncError(:final error) => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: StoreErrorView(
            message: error is ApiFailure
                ? error.localize(l10n)
                : l10n.errorUnknown,
            onRetry: () => ref
                .read(catalogControllerProvider(widget.storeType).notifier)
                .refresh(),
          ),
        ),
      ],
      _ => [const OrnamentLoadingSliver()],
    };
  }

  void _trackBanner(String placement, {String? productId, String? categoryId}) {
    ref
        .read(interactionTrackerProvider)
        .recordAction(
          'banner_click',
          props: {
            'placement': placement,
            'store_type': widget.storeType.wire,
            'product_id': ?productId,
            'category_id': ?categoryId,
          },
        );
  }

  void _onBannerTap(StoreBanner banner) {
    _trackBanner(
      'store',
      productId: banner.targetProductId,
      categoryId: banner.targetCategoryId,
    );
    if (banner.targetProductId != null) {
      context.push(
        Routes.productDetail(widget.storeType.wire, banner.targetProductId!),
      );
      return;
    }
    if (banner.targetCategoryId != null) {
      ref
          .read(catalogControllerProvider(widget.storeType).notifier)
          .applyFilter(categoryId: banner.targetCategoryId);
      return;
    }
    final bundleId = banner.targetBundleId ?? banner.bundle?.id;
    if (bundleId != null) {
      ref
          .read(cartControllerProvider(widget.storeType).notifier)
          .addBundle(bundleId);
    }
  }
}

class _StoreHero extends StatelessWidget {
  const _StoreHero({
    required this.header,
    required this.banner,
    required this.onTap,
  });

  final StoreHeader header;
  final StoreBanner? banner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = banner?.title.trim().isNotEmpty == true
        ? banner!.title.trim()
        : header.label.trim();
    final subtitle = banner?.subtitle.trim().isNotEmpty == true
        ? banner!.subtitle.trim()
        : header.subtitle.trim();
    final imageUrl = banner?.imageUrl ?? header.imageUrl;
    final background =
        banner?.backgroundColor ??
        header.accentColor ??
        colors.primaryContainer;
    // Rasmsiz hero: admin matn rangini bermagan bo'lsa fon yorqinligiga
    // qarab tanlanadi — to'q fon ustida to'q matn bo'lib qolmasin.
    final foreground = imageUrl == null
        ? banner?.textColor ?? onAccent(background)
        : Colors.white;

    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 116,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (imageUrl != null)
                ProductImageView(imageUrl: imageUrl)
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xl),
                    child: Icon(
                      Icons.storefront_outlined,
                      size: 44,
                      color: foreground.withValues(alpha: 0.42),
                    ),
                  ),
                ),
              if (imageUrl != null)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.70),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title.isNotEmpty)
                      Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w900,
                            ),
                      ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        // Katta harfli sarlavha ostida 11 o'qilmasdi.
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: foreground),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<ProductCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SizedBox(
      height: 50,
      child: ListView(
        key: const ValueKey('catalog-category-rail'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenH,
          vertical: AppSpacing.xs,
        ),
        children: [
          ChoiceChip(
            label: Text(l10n.commonAll),
            selected: selectedId == null,
            onSelected: (_) => onSelected(null),
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          for (final category in categories) ...[
            const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              avatar: category.iconUrl == null
                  ? null
                  : CircleAvatar(
                      // Disk keshli provider — ikonkalar oflaynda ham chiqadi.
                      backgroundImage: CachedNetworkImageProvider(
                        category.iconUrl!,
                      ),
                    ),
              label: Text(category.name),
              selected: selectedId == category.id,
              onSelected: (_) => onSelected(category.id),
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ],
        ],
      ),
    );
  }
}

String _storeName(AppLocalizations l10n, StoreType storeType) =>
    switch (storeType) {
      StoreType.grocery => l10n.storeGrocery,
      StoreType.household => l10n.storeHousehold,
      StoreType.restaurant => l10n.storeRestaurant,
      StoreType.shashlik => l10n.storeShashlik,
      StoreType.meat => l10n.storeMeat,
    };

String _catalogTitle(
  AppLocalizations l10n,
  StoreType storeType,
  StoreLandingData? landing, {
  String? categoryId,
  bool searchOnly = false,
}) {
  if (searchOnly) return l10n.commonSearch;
  if (storeType != StoreType.household) return _storeName(l10n, storeType);
  if (categoryId != null) {
    // Asosiy bo'lim yoki uning ichki kategoriyasi.
    final name = householdCategoryName(
      landing?.categories ?? const <ProductCategory>[],
      categoryId,
    );
    if (name != null) return name;
  }
  final label = landing?.header.label.trim();
  return label == null || label.isEmpty ? _storeName(l10n, storeType) : label;
}
