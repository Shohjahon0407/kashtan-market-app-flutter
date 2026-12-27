import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/ofiyat_theme.dart';
import '../../../core/ui/widgets/ofiyat_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/cart_controller.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../catalog/presentation/widgets/shashlik_cart_bar.dart';
import '../../home/presentation/widgets/store_hours_line.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/domain/store_landing_controller.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../domain/dish_sizes.dart';
import '../domain/restaurant_browse.dart';
import '../domain/restaurant_menu.dart';
import '../domain/restaurant_menu_providers.dart';
import '../domain/restaurant_menu_view.dart';
import 'restaurant_dish_sheet.dart';
import 'widgets/restaurant_add_button.dart';
import 'widgets/restaurant_category_end.dart';
import 'widgets/restaurant_dish_card.dart';
import 'widgets/restaurant_menu_layout.dart';

part 'widgets/restaurant_menu_controls.dart';

class RestaurantMenuScreen extends ConsumerStatefulWidget {
  const RestaurantMenuScreen({
    this.initialCategoryId,
    this.openSearch = false,
    super.key,
  });

  /// A public group key or an existing CRM category UUID.
  final String? initialCategoryId;
  final bool openSearch;

  @override
  ConsumerState<RestaurantMenuScreen> createState() =>
      _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends ConsumerState<RestaurantMenuScreen> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  late bool _searching = widget.openSearch;
  String _query = '';
  bool _invalidLinkHandled = false;
  bool _allCategories = false;
  DishOrder _order = DishOrder.standard;
  bool _onlyAvailable = false;
  bool get _exactSearch => _searching && RegExp(r'\d').hasMatch(_query);

  void _remember() {
    if (_query.trim().isNotEmpty) {
      ref.read(_historyProvider.notifier).remember(_query);
      // Analitika: menyudan nima qidirildi (yuborilganda yoki taom ochilganda).
      ref
          .read(interactionTrackerProvider)
          .recordSearch(_query, storeType: StoreType.restaurant);
    }
  }

  void _fillQuery(String text) {
    _searchController.text = text;
    setState(() => _query = text);
  }

  @override
  void initState() {
    super.initState();
    if (widget.openSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _searching) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// O'lchamlar (va nom qatorlari keshi) kenglik/shrift o'zgarguncha
  /// saqlanadi — har qurilishda qayta TextPainter hisoblanmaydi.
  ({double width, TextTheme textTheme, TextScaler scaler, int columns})?
  _layoutKey;
  RestaurantMenuLayout? _layout;

  RestaurantMenuLayout _layoutFor({
    required double width,
    required TextTheme textTheme,
    required TextScaler scaler,
    required int columns,
  }) {
    final key = (
      width: width,
      textTheme: textTheme,
      scaler: scaler,
      columns: columns,
    );
    final cached = _layout;
    if (cached != null && key == _layoutKey) return cached;
    _layoutKey = key;
    return _layout = RestaurantMenuLayout.compute(
      width: width,
      textTheme: textTheme,
      textScaler: scaler,
      columnCount: columns,
    );
  }

  /// Qidiruv natijasi menyu va so'rov o'zgarmaguncha qayta hisoblanmaydi
  /// (har qayta qurilishda barcha nomlar normallashtirilmasin).
  RestaurantMenu? _searchMenu;
  String? _searchQuery;
  List<ProductSummary> _searchHits = const [];

  List<ProductSummary> _searchFor(RestaurantMenu menu) {
    if (!identical(menu, _searchMenu) || _query != _searchQuery) {
      _searchMenu = menu;
      _searchQuery = _query;
      _searchHits = menu.search(_query);
    }
    return _searchHits;
  }

  void _closeSearch() {
    _searchController.clear();
    _searchFocus.unfocus();
    setState(() {
      _searching = false;
      _query = '';
    });
  }

  void _openDish(ProductSummary dish) {
    _remember();
    _searchFocus.unfocus();
    final selected = dish.hasSizes
        ? ref
              .read(restaurantMenuProvider)
              .value
              ?.dishes
              .where((item) => item.id == dish.id)
              .firstOrNull
        : null;
    final page = _scaffold.currentContext;
    if (page != null) {
      unawaited(showRestaurantDishSheet(page, selected ?? dish));
    }
  }

  void _openCategory(RestaurantCategory category) {
    _searchFocus.unfocus();
    context.push(
      Routes.storeCategoryProducts(StoreType.restaurant.wire, category.path),
    );
  }

  void _showCategories() {
    _searchFocus.unfocus();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.storeCatalog(StoreType.restaurant.wire));
    }
  }

  @override
  Widget build(BuildContext context) {
    const store = StoreType.restaurant;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final load = ref.watch(restaurantLoadProvider);
    final menuAsync = ref.watch(restaurantMenuProvider);
    final browse = ref.watch(restaurantBrowseProvider);
    final selected = browse?.resolve(widget.initialCategoryId);
    final landing = widget.initialCategoryId != null && selected == null
        ? ref.watch(storeLandingProvider(store))
        : null;
    // Dishes can render without landing metadata, but an old category link
    // may still need that metadata to resolve. Do not redirect too early.
    if (widget.initialCategoryId != null &&
        selected == null &&
        load == RestaurantLoad.complete &&
        menuAsync.hasValue &&
        !menuAsync.isLoading &&
        (landing?.hasValue == true || landing?.hasError == true) &&
        ModalRoute.of(context)?.isCurrent == true &&
        !_invalidLinkHandled) {
      _invalidLinkHandled = true;
      final router = GoRouter.maybeOf(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          router?.go(Routes.storeCatalog(store.wire));
        }
      });
    }

    // Faqat soni va jami: savat yozuvlari (band kalitlar, loading) butun
    // menyuni qayta qurmasin.
    final (quantity, subtotal) = ref.watch(
      cartControllerProvider(store).select(
        (cart) => (
          cart.value?.cart.totalQuantity ?? 0,
          cart.value?.cart.subtotal ?? '0',
        ),
      ),
    );
    void openCart() {
      _searchFocus.unfocus();
      goToStoreTab(context, store, StoreTab.cart);
    }

    final showSearch = selected == null || _searching;
    final isSearchResult = _query.trim().isNotEmpty;
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) _closeSearch();
      },
      child: ScaffoldMessenger(
        child: Scaffold(
          key: _scaffold,
          backgroundColor: theme.colorScheme.surface,
          appBar: AppBar(
            backgroundColor: OfiyatBackground.canvas,
            centerTitle: true,
            leading: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => _searching ? _closeSearch() : appBack(context),
              icon: const Icon(Icons.arrow_back),
            ),
            title: selected == null || _searching
                ? Semantics(
                    header: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ofiyat',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: theme.colorScheme.primary,
                            height: 1.1,
                          ),
                        ),
                        StoreHoursLine(
                          storeType: StoreType.restaurant,
                          fallback: Text(
                            l10n.restaurantOfiyatSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    selected.category.label(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
            toolbarHeight:
                (MediaQuery.textScalerOf(context).scale(22) +
                        MediaQuery.textScalerOf(context).scale(13) +
                        24)
                    .clamp(60.0, double.infinity),
            actions: [
              if (!showSearch)
                IconButton(
                  key: const ValueKey('restaurant-category-search'),
                  tooltip: l10n.restaurantSearchHint,
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () {
                    setState(() => _searching = true);
                    _searchFocus.requestFocus();
                  },
                ),
            ],
          ),
          body: OfiyatBackground(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scaler = MediaQuery.textScalerOf(context);
                final columns =
                    constraints.maxWidth < 300 || scaler.scale(16) >= 26
                    ? 1
                    : 2;
                final layout = _layoutFor(
                  width: constraints.maxWidth,
                  textTheme: theme.textTheme,
                  scaler: scaler,
                  columns: columns,
                );
                return Column(
                  children: [
                    if (showSearch) _searchField(l10n),
                    if (load == RestaurantLoad.partial)
                      const LinearProgressIndicator(minHeight: 2),
                    if (load == RestaurantLoad.interrupted)
                      TextButton.icon(
                        onPressed: () => refreshRestaurantMenu(ref),
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.commonRetry),
                      ),
                    Expanded(
                      child: switch (menuAsync) {
                        AsyncData()
                            when load != RestaurantLoad.complete &&
                                selected == null &&
                                widget.initialCategoryId != null &&
                                !_searching =>
                          load == RestaurantLoad.interrupted
                              ? const SizedBox.shrink()
                              : const _DelayedLoading(),
                        AsyncData(:final value) when value.isEmpty =>
                          RefreshIndicator(
                            onRefresh: () => refreshRestaurantMenu(ref),
                            child: StoreEmptyView(
                              icon: Icons.restaurant_menu,
                              title: l10n.catalogEmpty,
                            ),
                          ),
                        AsyncData(:final value)
                            when _searching && !isSearchResult =>
                          _suggestions(value, l10n),
                        AsyncData(:final value) when isSearchResult =>
                          _searchResults(_searchFor(value), layout),
                        AsyncData() when selected != null => _categoryPage(
                          selected,
                          browse!.sections,
                          layout,
                          l10n,
                        ),
                        AsyncData(:final value) => _landing(
                          browse?.sections ?? const [],
                          value,
                          layout,
                          l10n,
                        ),
                        AsyncError(:final error) => StoreErrorView(
                          message: error is ApiFailure
                              ? error.localize(l10n)
                              : l10n.errorUnknown,
                          onRetry: () => unawaited(refreshRestaurantMenu(ref)),
                        ),
                        _ => const _DelayedLoading(),
                      },
                    ),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar:
              quantity == 0 || MediaQuery.viewInsetsOf(context).bottom > 0
              ? null
              : ShashlikCartBar(
                  key: const ValueKey('restaurant-cart-bar'),
                  storeType: store,
                  quantity: quantity,
                  subtotal: subtotal,
                  onTap: openCart,
                ),
        ),
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: TextField(
      key: const ValueKey('restaurant-search-field'),
      controller: _searchController,
      focusNode: _searchFocus,
      cursorColor: OfiyatTheme.primary,
      onTap: () => setState(() => _searching = true),
      onChanged: (query) => setState(() {
        _searching = true;
        _query = query;
      }),
      onSubmitted: (_) => _remember(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        filled: true,
        fillColor: OfiyatTheme.canvas,
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(24),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: OfiyatTheme.primary),
          borderRadius: BorderRadius.circular(24),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 16,
        ),
        hintText: l10n.restaurantSearchHint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searching
            ? IconButton(
                key: const ValueKey('restaurant-search-button'),
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: _closeSearch,
                icon: const Icon(Icons.close),
              )
            : null,
      ),
    ),
  );

  Widget _landing(
    List<RestaurantBrowseSection> sections,
    RestaurantMenu menu,
    RestaurantMenuLayout layout,
    AppLocalizations l10n,
  ) {
    final scale = MediaQuery.textScalerOf(context).scale(14);
    final columns = layout.columnCount == 1
        ? 1
        : scale > 17
        ? 2
        : 3;
    final seen = <String>{};
    bool unique(ProductSummary dish) =>
        canOrderDish(dish) && seen.add(dishGroupKey(dish));
    final popular = menu.popular.where(unique).toList();
    final recommended =
        (menu.recommended.isNotEmpty
                ? menu.recommended
                : menu.featured
                      .map((f) => f.dish)
                      .where((d) => !seen.contains(dishGroupKey(d)))
                      .take(3))
            .where(unique)
            .toList();
    return RefreshIndicator(
      onRefresh: () => refreshRestaurantMenu(ref),
      child: CustomScrollView(
        key: const PageStorageKey('restaurant-menu'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Row(
                children: [
                  Expanded(child: _title(l10n.restaurantMenuTab)),
                  if (sections.length > 6)
                    TextButton(
                      onPressed: () =>
                          setState(() => _allCategories = !_allCategories),
                      child: Text(
                        _allCategories ? l10n.restaurantLess : l10n.commonAll,
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: _rows(
              count: _allCategories ? sections.length : sections.take(6).length,
              columns: columns,
              builder: (index) {
                final section = sections[index];
                return _CategoryCard(
                  key: ValueKey('restaurant-category-${section.category.path}'),
                  label: section.category.label(l10n),
                  image: section.imageUrl,
                  onTap: () => _openCategory(section.category),
                );
              },
            ),
          ),
          if (popular.isNotEmpty)
            SliverToBoxAdapter(child: _popular(popular, l10n)),
          if (recommended.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.only(top: 16),
              sliver: DecoratedSliver(
                decoration: BoxDecoration(
                  color: OfiyatTheme.soft,
                  borderRadius: BorderRadius.circular(24),
                ),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    _heading(l10n.restaurantRecommended),
                    _paddedDishGrid(
                      recommended,
                      layout,
                      sectionId: 'featured',
                      exact: true,
                      images: menu.recommended.isNotEmpty
                          ? null
                          : {
                              for (final f in menu.featured)
                                f.dish.id: f.imageUrl,
                            },
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 16)),
                  ],
                ),
              ),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _title(String label) => Semantics(
    header: true,
    child: Text(
      label,
      style: RestaurantMenuLayout.headerStyle(Theme.of(context).textTheme),
    ),
  );

  Widget _popular(List<ProductSummary> dishes, AppLocalizations l10n) =>
      LayoutBuilder(
        builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          final cardWidth =
              (box.maxWidth * (scaler.scale(16) >= 26 ? .77 : .425))
                  .clamp(148.0, 260.0)
                  .floorToDouble();
          final layout = RestaurantMenuLayout.compute(
            width: cardWidth * 2 + 44,
            textTheme: Theme.of(context).textTheme,
            textScaler: scaler,
          );
          return Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [OfiyatTheme.sun, Color(0xFFFFEDB6)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: OfiyatTheme.pressed,
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: _title(l10n.catalogPopular)),
                    ],
                  ),
                ),
                SizedBox(
                  height: layout.maxCardExtent,
                  child: ListView.separated(
                    key: const PageStorageKey('restaurant-popular-shelf'),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: dishes.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => SizedBox(
                      width: cardWidth,
                      child: RestaurantDishCard(
                        sectionId: 'popular',
                        exact: true,
                        dish: dishes[i],
                        layout: layout,
                        nameLines: 2,
                        onOpen: () => _openDish(dishes[i]),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );

  Widget _suggestions(
    RestaurantMenu menu,
    AppLocalizations l10n, {
    bool empty = false,
  }) {
    final history = ref.watch(_historyProvider);
    final quick =
        (menu.popular.isNotEmpty ? menu.popular : collapseSizes(menu.dishes))
            .where(canOrderDish)
            .map(dishTitle)
            .toSet()
            .take(6);
    return ListView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (empty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(
              l10n.searchEmpty,
              key: const ValueKey('restaurant-search-empty'),
            ),
          ),
        if (history.isNotEmpty) ...[
          Row(
            children: [
              Expanded(child: _title(l10n.restaurantRecent)),
              TextButton(
                onPressed: ref.read(_historyProvider.notifier).clear,
                child: Text(l10n.restaurantClearHistory),
              ),
            ],
          ),
          for (final text in history)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => _fillQuery(text),
            ),
        ],
        if (quick.isNotEmpty) ...[
          _title(
            menu.popular.isEmpty
                ? l10n.restaurantMenuTab
                : l10n.restaurantPopularSearch,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final text in quick)
                ActionChip(
                  label: Text(text),
                  onPressed: () => _fillQuery(text),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _categoryPage(
    RestaurantBrowseSection section,
    List<RestaurantBrowseSection> sections,
    RestaurantMenuLayout layout,
    AppLocalizations l10n,
  ) {
    final sorted = _order != DishOrder.standard;
    final dishes = _visible([
      ...section.dishes,
      if (sorted)
        for (final group in section.extraGroups.values) ...group,
    ]);
    final extras = {
      if (!sorted)
        for (final entry in section.extraGroups.entries)
          entry.key: _visible(entry.value),
    };
    return RefreshIndicator(
      onRefresh: () => refreshRestaurantMenu(ref),
      child: RestaurantCategoryEnd(
        key: ValueKey(section.category.path),
        onOpenMenu: _showCategories,
        child: CustomScrollView(
          key: PageStorageKey('restaurant-list-${section.category.path}'),
          physics: RestaurantCategoryEnd.physics,
          slivers: [
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('restaurant-back-to-categories'),
                      tooltip: l10n.restaurantCategories,
                      icon: const Icon(Icons.grid_view_rounded),
                      onPressed: _showCategories,
                    ),
                    for (final item in sections)
                      if (item.category != section.category)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(item.category.label(l10n)),
                            backgroundColor: OfiyatTheme.canvas,
                            side: BorderSide.none,
                            onPressed: () => context.pushReplacement(
                              Routes.storeCategoryProducts(
                                StoreType.restaurant.wire,
                                item.category.path,
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            _toolbar(l10n),
            if (dishes.isNotEmpty) _results(dishes, layout),
            for (final group in extras.entries)
              if (group.value.isNotEmpty) ...[
                _heading(switch (group.key) {
                  RestaurantDishGroup.halim => l10n.restaurantGroupHalim,
                  RestaurantDishGroup.beshbarmoq =>
                    l10n.restaurantGroupBeshbarmoq,
                }),
                _results(group.value, layout),
              ],
            if (dishes.isEmpty && extras.values.every((list) => list.isEmpty))
              _resetFilter(l10n),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  List<ProductSummary> _visible(List<ProductSummary> items) => orderDishes(
    items,
    _order,
    onlyAvailable: _onlyAvailable,
    exact: _exactSearch,
  );

  Widget _toolbar(AppLocalizations l10n) {
    final compact = ref.watch(_compactProvider);
    return PinnedHeaderSliver(
      child: ColoredBox(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  key: const ValueKey('restaurant-sort'),
                  onPressed: () => _sortSheet(l10n),
                  style: TextButton.styleFrom(
                    alignment: AlignmentDirectional.centerStart,
                    foregroundColor: OfiyatTheme.ink,
                  ),
                  icon: Badge(
                    isLabelVisible: _onlyAvailable,
                    backgroundColor: OfiyatTheme.primary,
                    child: const Icon(Icons.tune_rounded),
                  ),
                  label: Text(
                    _order == DishOrder.standard
                        ? l10n.catalogSort
                        : _order.label(l10n),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('restaurant-toggle-view'),
                    onPressed: () =>
                        ref.read(_compactProvider.notifier).toggle(),
                    style: FilledButton.styleFrom(
                      backgroundColor: OfiyatTheme.soft,
                      foregroundColor: OfiyatTheme.pressed,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: Icon(
                      compact
                          ? Icons.grid_view_rounded
                          : Icons.format_list_bulleted_rounded,
                      size: 20,
                    ),
                    label: Text(
                      compact ? l10n.restaurantGrid : l10n.restaurantPriceList,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sortSheet(AppLocalizations l10n) async {
    _searchFocus.unfocus();
    final result = await showModalBottomSheet<(DishOrder, bool)>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _title(l10n.catalogSort),
              for (final option in DishOrder.values)
                ListTile(
                  key: ValueKey('restaurant-order-${option.name}'),
                  title: Text(option.label(l10n)),
                  selected: _order == option,
                  trailing: _order == option ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, (option, _onlyAvailable)),
                ),
              SwitchListTile(
                title: Text(l10n.restaurantOnlyAvailable),
                value: _onlyAvailable,
                onChanged: (value) => Navigator.pop(ctx, (_order, value)),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _order = result.$1;
        _onlyAvailable = result.$2;
      });
    }
  }

  Widget _resetFilter(AppLocalizations l10n) => SliverToBoxAdapter(
    child: Column(
      children: [
        Text(l10n.searchEmpty),
        TextButton(
          onPressed: () => setState(() => _onlyAvailable = false),
          child: Text(l10n.commonAll),
        ),
      ],
    ),
  );

  Widget _searchResults(
    List<ProductSummary> results,
    RestaurantMenuLayout layout,
  ) {
    final l10n = AppLocalizations.of(context);
    if (results.isEmpty &&
        ref.watch(restaurantLoadProvider) != RestaurantLoad.complete) {
      return const SizedBox.shrink();
    }
    if (results.isEmpty) return _suggestions(_searchMenu!, l10n, empty: true);
    final visible = _visible(results);
    return CustomScrollView(
      key: const PageStorageKey('restaurant-search-results'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        _toolbar(l10n),
        if (visible.isEmpty) _resetFilter(l10n) else _results(visible, layout),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _results(List<ProductSummary> dishes, RestaurantMenuLayout layout) {
    if (!ref.watch(_compactProvider)) {
      return _paddedDishGrid(dishes, layout, exact: _exactSearch);
    }
    return SliverList.builder(
      itemCount: dishes.length,
      itemBuilder: (_, i) => _PriceRow(
        key: ValueKey('restaurant-price-row-${dishes[i].id}'),
        dish: dishes[i],
        exact: _exactSearch,
        onOpen: _openDish,
      ),
    );
  }

  Widget _heading(String label) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: _title(label),
    ),
  );

  Widget _paddedDishGrid(
    List<ProductSummary> dishes,
    RestaurantMenuLayout layout, {
    String sectionId = 'dish',
    bool exact = false,
    Map<String, String?>? images,
  }) {
    final lines = layout.rowLines(
      dishes.map(exact ? dishLineName : dishTitle).toList(),
    );
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: _rows(
        count: dishes.length,
        columns: layout.columnCount,
        rowHeight: (i) => layout.cardExtent(lines[i]),
        builder: (index) => RestaurantDishCard(
          sectionId: sectionId,
          exact: exact,
          imageUrl: images?[dishes[index].id],
          dish: dishes[index],
          layout: layout,
          nameLines: lines[index ~/ layout.columnCount],
          onOpen: () => _openDish(dishes[index]),
        ),
      ),
    );
  }
}

Widget _rows({
  required int count,
  required int columns,
  required Widget Function(int index) builder,
  double Function(int row)? rowHeight,
}) => SliverList.builder(
  itemCount: (count + columns - 1) ~/ columns,
  itemBuilder: (context, index) {
    final start = index * columns;
    Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var column = 0; column < columns; column++) ...[
          if (column > 0) const SizedBox(width: RestaurantMenuLayout.spacing),
          Expanded(
            child: start + column < count
                ? builder(start + column)
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
    row = rowHeight == null
        ? IntrinsicHeight(child: row)
        : SizedBox(height: rowHeight(index), child: row);
    return Padding(
      padding: EdgeInsets.only(
        bottom: start + columns < count ? RestaurantMenuLayout.spacing : 0,
      ),
      child: row,
    );
  },
);

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.label,
    required this.image,
    required this.onTap,
    super.key,
  });

  final String label;
  final String? image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: Card(
        margin: EdgeInsets.zero,
        color: RestaurantMenuLayout.cardFill,
        shape: OfiyatBackground.cardShape(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ProductImageView(imageUrl: image, memCacheWidth: 500),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 14,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension _RestaurantCategoryLabel on RestaurantCategory {
  String label(AppLocalizations l10n) => switch (this) {
    RestaurantCategory.osh => l10n.restaurantCategoryOsh,
    RestaurantCategory.soup => l10n.restaurantCategorySoup,
    RestaurantCategory.mains => l10n.restaurantCategoryMains,
    RestaurantCategory.grill => l10n.restaurantCategoryGrill,
    RestaurantCategory.salad => l10n.restaurantCategorySalad,
    RestaurantCategory.bread => l10n.restaurantCategoryBread,
    RestaurantCategory.drinks => l10n.restaurantCategoryDrinks,
    RestaurantCategory.desserts => l10n.restaurantCategoryDesserts,
    RestaurantCategory.other => l10n.restaurantOtherDishes,
  };
}
