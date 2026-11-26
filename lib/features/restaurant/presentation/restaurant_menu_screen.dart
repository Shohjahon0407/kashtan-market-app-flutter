import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/ofiyat_background.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/cart_controller.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../catalog/presentation/widgets/shashlik_cart_bar.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../../store/presentation/widgets/store_switch_button.dart';
import '../domain/restaurant_browse.dart';
import '../domain/restaurant_menu.dart';
import '../domain/restaurant_menu_providers.dart';
import 'restaurant_dish_sheet.dart';
import 'widgets/restaurant_category_end.dart';
import 'widgets/restaurant_dish_card.dart';
import 'widgets/restaurant_menu_layout.dart';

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
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  late bool _searching = widget.openSearch;
  String _query = '';
  bool _invalidLinkHandled = false;
  final _expandedHighlights = <String>{};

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

  void _closeSearch() {
    _searchController.clear();
    _searchFocus.unfocus();
    setState(() {
      _searching = false;
      _query = '';
    });
  }

  void _openDish(ProductSummary dish) {
    _searchFocus.unfocus();
    unawaited(showRestaurantDishSheet(context, dish));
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
    final menuAsync = ref.watch(restaurantMenuProvider);
    final browse = ref.watch(restaurantBrowseProvider);
    final selected = browse?.resolve(widget.initialCategoryId);
    // Do not treat a transient refresh result as a missing saved link.
    if (widget.initialCategoryId != null &&
        selected == null &&
        menuAsync.hasValue &&
        !menuAsync.isLoading &&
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

    final cart = ref.watch(cartControllerProvider(store)).value?.cart;
    final quantity = cart?.totalQuantity ?? 0;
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
          backgroundColor: theme.colorScheme.surface,
          appBar: AppBar(
            backgroundColor: OfiyatBackground.canvas,
            centerTitle: true,
            leading: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () => _searching ? _closeSearch() : appBack(context),
              icon: const Icon(Icons.arrow_back),
            ),
            title: selected == null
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
                        Text(
                          l10n.restaurantOfiyatSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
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
              const StoreSwitchButton(storeType: store),
              IconButton(
                key: const ValueKey('restaurant-open-cart'),
                tooltip: l10n.cartTitle,
                icon: Badge.count(
                  count: quantity,
                  maxCount: 99,
                  isLabelVisible: quantity > 0,
                  child: const Icon(Icons.shopping_bag_outlined),
                ),
                onPressed: openCart,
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
                final layout = RestaurantMenuLayout.compute(
                  width: constraints.maxWidth,
                  textTheme: theme.textTheme,
                  textScaler: scaler,
                  columnCount: columns,
                );
                return Column(
                  children: [
                    if (showSearch) _searchField(l10n),
                    Expanded(
                      child: switch (menuAsync) {
                        AsyncData(:final value) when value.isEmpty =>
                          RefreshIndicator(
                            onRefresh: () => refreshRestaurantMenu(ref),
                            child: StoreEmptyView(
                              icon: Icons.restaurant_menu,
                              title: l10n.catalogEmpty,
                            ),
                          ),
                        AsyncData(:final value) when isSearchResult =>
                          _searchResults(value.search(_query), layout),
                        AsyncData() when selected != null => _categoryPage(
                          selected,
                          layout,
                          l10n,
                        ),
                        AsyncData(:final value) => _landing(
                          browse?.sections ?? const [],
                          value,
                          columns,
                          l10n,
                        ),
                        AsyncError(:final error) => StoreErrorView(
                          message: error is ApiFailure
                              ? error.localize(l10n)
                              : l10n.errorUnknown,
                          onRetry: () => unawaited(refreshRestaurantMenu(ref)),
                        ),
                        _ => _MenuSkeleton(
                          columns: columns,
                          cardExtent: widget.initialCategoryId == null
                              ? layout.cardWidth + layout.nameLineHeight + 16
                              : layout.maxCardExtent,
                        ),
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
                  subtotal: cart?.subtotal ?? '0',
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
      onTap: () => setState(() => _searching = true),
      onChanged: (query) => setState(() {
        _searching = true;
        _query = query;
      }),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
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
    int columns,
    AppLocalizations l10n,
  ) => RefreshIndicator(
    onRefresh: () => refreshRestaurantMenu(ref),
    child: CustomScrollView(
      key: const PageStorageKey('restaurant-menu'),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        _heading(l10n.restaurantMenuTab),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: _rows(
            count: sections.length,
            columns: columns,
            builder: (index) => _CategoryCard(
              key: ValueKey(
                'restaurant-category-${sections[index].category.path}',
              ),
              label: sections[index].category.label(l10n),
              image: sections[index].imageUrl,
              onTap: () => _openCategory(sections[index].category),
            ),
          ),
        ),
        ..._highlightSection(
          id: 'popular',
          title: l10n.catalogPopular,
          items: [
            for (final dish in menu.popular) (dish: dish, image: dish.imageUrl),
          ],
        ),
        ..._highlightSection(
          id: 'featured',
          title: l10n.restaurantRecommended,
          items: menu.recommended.isNotEmpty
              ? [
                  for (final dish in menu.recommended)
                    (dish: dish, image: dish.imageUrl),
                ]
              : [
                  for (final item in menu.featured.take(3))
                    (dish: item.dish, image: item.imageUrl),
                ],
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    ),
  );

  List<Widget> _highlightSection({
    required String id,
    required String title,
    required List<({ProductSummary dish, String? image})> items,
  }) {
    if (items.isEmpty) return const [];
    const previewCount = 3;
    final expanded = _expandedHighlights.contains(id);
    return [
      _heading(title),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.list(
          children: [
            for (final item in expanded ? items : items.take(previewCount))
              _RecommendationCard(
                key: ValueKey('restaurant-$id-${item.dish.id}'),
                sectionId: id,
                dish: item.dish,
                image: item.image,
                onTap: () => _openDish(item.dish),
              ),
            if (!expanded && items.length > previewCount)
              OutlinedButton(
                key: ValueKey('restaurant-$id-see-all'),
                onPressed: () => setState(() => _expandedHighlights.add(id)),
                child: Text(AppLocalizations.of(context).videoSeeAllProducts),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _categoryPage(
    RestaurantBrowseSection section,
    RestaurantMenuLayout layout,
    AppLocalizations l10n,
  ) => RefreshIndicator(
    onRefresh: () => refreshRestaurantMenu(ref),
    child: RestaurantCategoryEnd(
      key: ValueKey(section.category.path),
      onOpenMenu: _showCategories,
      child: CustomScrollView(
        key: PageStorageKey('restaurant-list-${section.category.path}'),
        physics: RestaurantCategoryEnd.physics,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: OutlinedButton(
                key: const ValueKey('restaurant-back-to-categories'),
                onPressed: _showCategories,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  alignment: AlignmentDirectional.centerStart,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.grid_view_rounded),
                    const SizedBox(width: 10),
                    Expanded(child: Text(l10n.restaurantCategories)),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
          if (section.dishes.isNotEmpty)
            _paddedDishGrid(section.dishes, layout),
          for (final group in section.extraGroups.entries) ...[
            _heading(switch (group.key) {
              RestaurantDishGroup.halim => l10n.restaurantGroupHalim,
              RestaurantDishGroup.beshbarmoq => l10n.restaurantGroupBeshbarmoq,
            }),
            _paddedDishGrid(group.value, layout),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    ),
  );

  Widget _searchResults(
    List<ProductSummary> results,
    RestaurantMenuLayout layout,
  ) {
    if (results.isEmpty) {
      return StoreEmptyView(
        key: const ValueKey('restaurant-search-empty'),
        icon: Icons.search_off,
        title: AppLocalizations.of(context).searchEmpty,
      );
    }
    return CustomScrollView(
      key: const PageStorageKey('restaurant-search-results'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        _paddedDishGrid(results, layout),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _heading(String label) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Semantics(
        header: true,
        child: Text(
          label,
          style: RestaurantMenuLayout.headerStyle(Theme.of(context).textTheme),
        ),
      ),
    ),
  );

  Widget _paddedDishGrid(
    List<ProductSummary> dishes,
    RestaurantMenuLayout layout,
  ) {
    final lines = layout.rowLines(dishes.map((dish) => dish.name).toList());
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: _rows(
        count: dishes.length,
        columns: layout.columnCount,
        builder: (index) => RestaurantDishCard(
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
        shape: OfiyatBackground.cardShape(AppRadius.md),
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
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: theme.colorScheme.primary,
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

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({
    required this.sectionId,
    required this.dish,
    required this.image,
    required this.onTap,
    super.key,
  });

  final String sectionId;
  final ProductSummary dish;
  final String? image;
  final VoidCallback onTap;

  static const _imageSize = 108.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: RestaurantMenuLayout.cardFill,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('restaurant-$sectionId-open-${dish.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox.square(
                  key: ValueKey('restaurant-$sectionId-image-${dish.id}'),
                  dimension: _imageSize,
                  child: ProductImageView(imageUrl: image, memCacheWidth: 360),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(dish.name, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      Uzs.format(dish.price),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuSkeleton extends StatelessWidget {
  const _MenuSkeleton({required this.columns, required this.cardExtent});

  final int columns;
  final double cardExtent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomScrollView(
      key: const ValueKey('restaurant-menu-loading'),
      physics: const NeverScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: _rows(
            count: 6,
            columns: columns,
            rowHeight: (_) => cardExtent,
            builder: (_) => DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
          ),
        ),
      ],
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
