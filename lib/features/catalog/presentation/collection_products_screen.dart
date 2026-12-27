import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/cart_controller.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../domain/collection_products_controller.dart';
import 'widgets/product_card.dart';
import 'widgets/shashlik_cart_bar.dart';

/// Vitrina bo'limining to'liq ro'yxati: do'kon sahifasidagi bo'limda
/// «Barchasi» bosilganda ochiladi (masalan «Uyni isitamiz»).
class CollectionProductsScreen extends ConsumerStatefulWidget {
  const CollectionProductsScreen({
    required this.storeType,
    required this.collectionId,
    this.title = '',
    super.key,
  });

  final StoreType storeType;
  final String collectionId;
  final String title;

  @override
  ConsumerState<CollectionProductsScreen> createState() =>
      _CollectionProductsScreenState();
}

class _CollectionProductsScreenState
    extends ConsumerState<CollectionProductsScreen> {
  final _scrollController = ScrollController();

  CollectionKey get _key =>
      (storeType: widget.storeType, collectionId: widget.collectionId);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!mounted || !_scrollController.hasClients) return;
    if (_scrollController.position.extentAfter > 500) return;
    final value = ref.read(collectionProductsProvider(_key)).value;
    // Xatodan keyin har scroll'da qayta so'ramaymiz — "Qayta urinish" bor.
    if (value == null || value.loadMoreFailed) return;
    ref.read(collectionProductsProvider(_key).notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final products = ref.watch(collectionProductsProvider(_key));
    final (cartQuantity, cartSubtotal) = ref.watch(
      cartControllerProvider(widget.storeType).select(
        (cart) => (
          cart.value?.cart.totalQuantity ?? 0,
          cart.value?.cart.subtotal ?? '0',
        ),
      ),
    );
    // Birinchi sahifa ekranni to'ldirmasa ham keyingisi yuklansin.
    if (products.value?.hasMore ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onScroll());
    }

    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: MarketplaceSurface.canvas,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: Text(
            widget.title.isEmpty ? l10n.commonAll : widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () async =>
              ref.invalidate(collectionProductsProvider(_key)),
          child: CustomScrollView(
            key: PageStorageKey('collection-${widget.collectionId}'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: switch (products) {
              AsyncData(:final value)
                  when value.items.isEmpty && !value.hasMore =>
                [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: StoreEmptyView(
                      icon: Icons.inventory_2_outlined,
                      title: l10n.catalogEmpty,
                    ),
                  ),
                ],
              AsyncData(:final value) => [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.md,
                    AppSpacing.screenH,
                    0,
                  ),
                  sliver: Builder(
                    builder: (context) => SliverGrid(
                      gridDelegate: ProductCard.browsingGridDelegate(
                        context,
                        spacing: 12,
                        marketplace: true,
                        hasStockLine: value.items.any(
                          ProductStockLeftLine.shows,
                        ),
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => ProductCard(
                          product: value.items[index],
                          storeType: widget.storeType,
                          browsingLayout: true,
                          marketplace: true,
                          track: ProductTrack(
                            source: 'collection',
                            position: index,
                            collectionId: widget.collectionId,
                          ),
                        ),
                        childCount: value.items.length,
                      ),
                    ),
                  ),
                ),
                if (value.loadingMore)
                  const OrnamentLoadingSliver(compact: true),
                if (value.loadMoreFailed)
                  SliverToBoxAdapter(
                    child: Center(
                      child: TextButton(
                        onPressed: () => ref
                            .read(collectionProductsProvider(_key).notifier)
                            .loadMore(),
                        child: Text(l10n.commonRetry),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.xxxl),
                ),
              ],
              AsyncError(:final error) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: StoreErrorView(
                    message: error is ApiFailure
                        ? error.localize(l10n)
                        : l10n.errorUnknown,
                    onRetry: () =>
                        ref.invalidate(collectionProductsProvider(_key)),
                  ),
                ),
              ],
              _ => [const OrnamentLoadingSliver()],
            },
          ),
        ).withMarketplaceBackground(storeType: widget.storeType),
        bottomNavigationBar: cartQuantity == 0
            ? null
            : ShashlikCartBar(
                key: const ValueKey('collection-mini-cart'),
                storeType: widget.storeType,
                quantity: cartQuantity,
                subtotal: cartSubtotal,
                onTap: () =>
                    goToStoreTab(context, widget.storeType, StoreTab.cart),
              ),
      ),
    );
  }
}
