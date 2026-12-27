import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/formatters/uzs.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../core/utils/debouncer.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../catalog/data/catalog_api.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/domain/search_suggestions_provider.dart';
import '../../catalog/presentation/widgets/household_filters.dart';
import '../../catalog/presentation/widgets/meat_product_image.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../../home/data/home_models.dart';
import '../../home/domain/home_controller.dart';
import '../../home/presentation/home_palette.dart';
import '../domain/search_controller.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  final _debouncer = Debouncer(const Duration(milliseconds: 350));

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void dispose() {
    _debouncer.dispose();
    _scroll.dispose();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _maybeLoadMore() {
    if (!mounted || !_scroll.hasClients) return;
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      if (ref.read(searchControllerProvider).paginationFailure == null) {
        ref.read(searchControllerProvider.notifier).loadMore();
      }
    }
  }

  void _onChanged(String value) {
    setState(() {});
    _debouncer(() => ref.read(searchControllerProvider.notifier).search(value));
  }

  String get _key => 'search.recent.v1.${ref.read(accountScopeProvider)}';
  List<String> _recent() {
    try {
      final decoded = jsonDecode(
        ref.read(prefsStoreProvider).getString(_key) ?? '[]',
      );
      return decoded is List
          ? decoded.whereType<String>().take(10).toList()
          : [];
    } on Object {
      return [];
    }
  }

  Future<void> _remember(String term) async {
    try {
      final prefs = ref.read(prefsStoreProvider);
      if (term.isEmpty) {
        await prefs.remove(_key);
      } else {
        final recent = _recent()
          ..removeWhere((s) => s.toLowerCase() == term.toLowerCase());
        await prefs.setString(
          _key,
          jsonEncode([term, ...recent].take(10).toList()),
        );
      }
      if (mounted) setState(() {});
    } on Object {
      // Local history must never prevent a search.
    }
  }

  void _submit(String value) {
    _debouncer.cancel();
    _focus.unfocus();
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    if (value.trim().isNotEmpty) _remember(value.trim());
    ref.read(searchControllerProvider.notifier).search(value);
    setState(() {});
  }

  void _clear() {
    _debouncer.cancel();
    _controller.clear();
    ref.read(searchControllerProvider.notifier).search('');
    _focus.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (ref.exists(accountScopeProvider)) ref.watch(accountScopeProvider);
    final state = ref.watch(searchControllerProvider);
    // A page may contain only hidden stores or out-of-stock products.
    // If it doesn't fill the viewport there will be no scroll event.
    if (state.hasMore &&
        !state.isLoading &&
        !state.isLoadingMore &&
        state.paginationFailure == null &&
        state.failure == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadMore());
    }
    final filters = ref.read(searchControllerProvider.notifier);
    final home = ref.exists(homeControllerProvider)
        ? ref.watch(homeControllerProvider).value
        : null;
    final visible = {
      for (final type in StoreType.values)
        if (home?.storeHub
                .where((i) => i.storeType == type)
                .firstOrNull
                ?.isEnabled ??
            (type != StoreType.grocery))
          type,
    };
    final recent = state.query.isEmpty ? _recent() : <String>[];
    final popular = state.query.isEmpty
        ? ref.watch(searchSuggestionsProvider(null)).value?.popular ??
              <String>[]
        : <String>[];
    void filter({
      StoreType? store,
      bool resetStore = false,
      CatalogOptions? selection,
    }) {
      _debouncer.cancel();
      _focus.unfocus();
      if (_scroll.hasClients) _scroll.jumpTo(0);
      filters.filter(
        _controller.text.isEmpty ? state.query : _controller.text,
        store: resetStore ? null : store?.wire ?? filters.store,
        selection: selection ?? filters.options,
      );
    }

    return Scaffold(
      backgroundColor: MarketplaceSurface.canvas,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.screenH,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      const AppBackButton(),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('global-search-field'),
                          controller: _controller,
                          focusNode: _focus,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: _onChanged,
                          onSubmitted: _submit,
                          decoration: InputDecoration(
                            hintText: l10n.homeSearchHint,
                            filled: true,
                            fillColor: HomePalette.muted,
                            isDense: true,
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: _controller.text.isEmpty
                                ? null
                                : IconButton(
                                    key: const ValueKey('global-search-clear'),
                                    tooltip: l10n.commonClose,
                                    onPressed: _clear,
                                    icon: const Icon(Icons.close, size: 18),
                                  ),
                            // Bosh sahifadagi qidiruv maydoni va do'kon
                            // qidiruvi bilan bir xil shakl (kapsula).
                            border: const OutlineInputBorder(
                              borderRadius: BorderRadius.all(
                                Radius.circular(AppRadius.pill),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: const BorderRadius.all(
                                Radius.circular(AppRadius.pill),
                              ),
                              borderSide: BorderSide(
                                color: Theme.of(
                                  context,
                                ).colorScheme.outlineVariant,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: const BorderRadius.all(
                                Radius.circular(AppRadius.pill),
                              ),
                              borderSide: BorderSide(
                                color: Theme.of(context).colorScheme.primary,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.query.isNotEmpty)
                  HouseholdFilters(
                    options: filters.options,
                    onChanged: (selection) => filter(selection: selection),
                    trailing: [
                      for (final type in <StoreType?>[null, ...visible])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              type == null
                                  ? l10n.commonAll
                                  : _storeLabel(l10n, type),
                            ),
                            selected: filters.store == type?.wire,
                            onSelected: (_) =>
                                filter(store: type, resetStore: type == null),
                          ),
                        ),
                    ],
                  ),
                Expanded(
                  child:
                      state.query.isEmpty &&
                          (recent.isNotEmpty || popular.isNotEmpty)
                      ? ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          children: [
                            if (recent.isNotEmpty) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      l10n.restaurantRecent,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () => _remember(''),
                                    child: Text(l10n.restaurantClearHistory),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final term in recent)
                                    ActionChip(
                                      label: Text(
                                        term,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onPressed: () => _submit(term),
                                    ),
                                ],
                              ),
                            ],
                            if (popular.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                l10n.searchPopular,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final term in popular.take(10))
                                    ActionChip(
                                      label: Text(term),
                                      onPressed: () => _submit(term),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        )
                      : _SearchBody(
                          state: state,
                          scroll: _scroll,
                          visible: visible,
                          stockOnly: filters.options.inStock,
                          onReset: filters.options != defaultCatalogOptions
                              ? () => filter(selection: defaultCatalogOptions)
                              : null,
                          onOpen: () => _remember(state.query),
                        ),
                ),
              ],
            ),
          ),
        ),
      ).withMarketplaceBackground(),
    );
  }
}

class _SearchBody extends ConsumerWidget {
  const _SearchBody({
    required this.state,
    required this.scroll,
    required this.visible,
    required this.onOpen,
    required this.stockOnly,
    this.onReset,
  });

  final SearchState state;
  final Set<StoreType> visible;
  final bool stockOnly;
  final VoidCallback? onReset;
  final VoidCallback onOpen;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    // Natijalar ko'rinib turgan bo'lsa, so'rovni aniqlashtirishda ular
    // o'chirilmaydi — tepada ingichka indikator (ro'yxat sakramaydi).
    final refining =
        state.isLoading && state.searched && state.items.isNotEmpty;
    if (state.isLoading && !refining) {
      return const OrnamentLoading();
    }
    if (state.failure != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _CenteredHint(
              icon: Icons.error_outline,
              text: state.failure!.localize(l10n),
              compact: true,
            ),
            TextButton(
              onPressed: () => ref
                  .read(searchControllerProvider.notifier)
                  .search(state.query),
              child: Text(l10n.commonRetry),
            ),
          ],
        ),
      );
    }
    if (!state.searched) {
      return _CenteredHint(
        icon: Icons.manage_search,
        text: l10n.searchStartTyping,
      );
    }

    final matches = state.items.where(
      (item) => visible.contains(item.storeType),
    );
    final products = [
      ...matches.where((item) => item.isAvailableForBrowsing),
      if (!stockOnly) ...matches.where((item) => !item.isAvailableForBrowsing),
    ];
    // Do'kon nomi bosh sahifadagi kartochka bilan bir xil bo'lsin
    // ("Xozmak", "Ofiyat restorani"), aks holda mijoz adashadi. Bosh sahifa
    // yuklanmagan bo'lsa (havola orqali kirilgan) faqat shu uchun so'ralmaydi.
    final home = ref.exists(homeControllerProvider)
        ? ref.watch(homeControllerProvider).value
        : null;
    final storeLabels = <StoreType, String>{
      for (final item in home?.storeHub ?? const <StoreHubItem>[])
        if (item.storeType case final type?
            when type != StoreType.restaurant && item.label.trim().isNotEmpty)
          type: item.label.trim(),
    };
    return CustomScrollView(
      controller: scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (refining)
          const SliverToBoxAdapter(
            child: LinearProgressIndicator(
              key: ValueKey('search-refining'),
              minHeight: 2,
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.sm,
            AppSpacing.screenH,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Text(
              // Natijalar sahifalab yuklanadi: yana sahifa bo'lsa "20+"
              // (aks holda son aylantirgan sari o'sib, chalg'itardi).
              l10n.searchResultsCount(
                state.hasMore ? '${products.length}+' : '${products.length}',
              ),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (products.isEmpty && !state.hasMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
              child: Column(
                children: [
                  _CenteredHint(
                    icon: Icons.search_off,
                    text: l10n.searchEmpty,
                    compact: true,
                  ),
                  if (onReset != null)
                    TextButton(
                      onPressed: onReset,
                      child: Text(l10n.catalogReset),
                    ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenH,
              vertical: AppSpacing.sm,
            ),
            sliver: SliverList.separated(
              itemCount: products.length,
              itemBuilder: (context, index) {
                final product = products[index];
                final store = product.storeType!;
                return _SearchProductTile(
                  product: product,
                  onOpen: onOpen,
                  storeLabel: storeLabels[store] ?? _storeLabel(l10n, store),
                );
              },
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            ),
          ),
        if (state.paginationFailure != null)
          SliverToBoxAdapter(
            child: Column(
              children: [
                Text(state.paginationFailure!.localize(l10n)),
                TextButton(
                  onPressed: () =>
                      ref.read(searchControllerProvider.notifier).loadMore(),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ),
        if (state.isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: OrnamentLoading(compact: true),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenH,
            AppSpacing.md,
            AppSpacing.screenH,
            AppSpacing.xxxl,
          ),
          sliver: SliverToBoxAdapter(
            child: _MissingResultCta(
              onTap: () => pushAuthenticated(
                context,
                ref,
                Routes.missingProductRequest,
                reason: 'request',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchProductTile extends StatelessWidget {
  const _SearchProductTile({
    required this.product,
    required this.storeLabel,
    required this.onOpen,
  });

  final ProductSummary product;
  final String storeLabel;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final storeType = product.storeType!;
    void open() {
      onOpen();
      context.push(Routes.productDetail(storeType.wire, product.id));
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: HomePalette.card,
      surfaceTintColor: Colors.transparent,
      elevation: 2,
      shadowColor: MarketplaceSurface.shadow,
      shape: HomePalette.cardShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 76,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: storeType == StoreType.meat
                      ? MeatProductImage(product: product)
                      : ProductImageView(
                          imageUrl: product.imageUrl,
                          // 76 dp kichik rasm — 700 px dekodlash xotirani to'ldirardi.
                          memCacheWidth: 240,
                          fit: storeType == StoreType.household
                              ? BoxFit.contain
                              : BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      storeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // Narx va "+" bir qatorda — natija ixcham, ekranga
                    // ko'proq mahsulot sig'adi.
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  [
                                    Uzs.formatWithFraction(product.price),
                                    if (product.unit.isNotEmpty) product.unit,
                                  ].join(' / '),
                                  maxLines: 1,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: HomePalette.deepGreen,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              // Xozmak: o'chiq "+" sababi ko'rinsin.
                              ProductStockLeftLine(
                                product: product,
                                showSoldOut: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        if (storeType == StoreType.restaurant ||
                            storeType == StoreType.shashlik ||
                            storeType == StoreType.meat)
                          IconButton.filledTonal(
                            key: ValueKey('search-configure-${product.id}'),
                            tooltip: product.name,
                            onPressed: open,
                            icon: const Icon(Icons.chevron_right_rounded),
                          )
                        else
                          ProductCartControl(
                            product: product,
                            storeType: storeType,
                            large: true,
                            inReview: product.inReview,
                            iconOnlyWhenEmpty: true,
                            cornerWhenEmpty: true,
                            inlineCompact: true,
                          ),
                      ],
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

class _MissingResultCta extends StatelessWidget {
  const _MissingResultCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      key: const ValueKey('search-missing-product-cta'),
      color: colors.surface,
      shape: MarketplaceSurface.cardShape(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.searchMissingTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.searchMissingSubtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenteredHint extends StatelessWidget {
  const _CenteredHint({
    required this.icon,
    required this.text,
    this.compact = false,
  });

  final IconData icon;
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? AppSpacing.md : AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: compact ? 34 : 48,
              color: theme.colorScheme.outlineVariant,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

String _storeLabel(AppLocalizations l10n, StoreType store) => switch (store) {
  StoreType.grocery => l10n.storeGrocery,
  StoreType.household => l10n.storeHousehold,
  StoreType.restaurant => l10n.homeOfiyatTitle,
  StoreType.shashlik => l10n.storeShashlik,
  StoreType.meat => l10n.storeMeat,
};
