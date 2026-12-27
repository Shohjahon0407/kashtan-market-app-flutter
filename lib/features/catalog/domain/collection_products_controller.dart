import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/network/paginated.dart';
import '../../../core/store_scope/store_type.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../data/catalog_product_images.dart';
import '../data/product_models.dart';
import 'catalog_controller.dart';

/// Vitrina bo'limining to'liq ro'yxati (`landing.sections[].see_all`).
///
/// `GET /catalog/products/?store_type=…&collection=<id>` — tartibni server
/// beradi (vitrina reytingi, keyin sessiyaviy aralash). Rasmsiz tovarlar
/// ko'rsatilmaydi: server ularni oxirgi bosqichda (`no_image`) beradi, shu
/// bosqichga yetganda yuklash to'xtaydi.
typedef CollectionKey = ({StoreType storeType, String collectionId});

class CollectionProductsState {
  const CollectionProductsState({
    this.items = const [],
    this.nextUrl,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  final List<ProductSummary> items;
  final String? nextUrl;
  final bool loadingMore;
  final bool loadMoreFailed;

  bool get hasMore => nextUrl != null && nextUrl!.isNotEmpty;
}

final collectionProductsProvider = AsyncNotifierProvider.autoDispose
    .family<
      CollectionProductsController,
      CollectionProductsState,
      CollectionKey
    >(CollectionProductsController.new, retry: (_, _) => null);

class CollectionProductsController
    extends AsyncNotifier<CollectionProductsState> {
  CollectionProductsController(this.key);

  final CollectionKey key;
  int _generation = 0;
  final _visited = <String>{};

  @override
  Future<CollectionProductsState> build() async {
    _generation++;
    _visited.clear();
    ref
        .read(interactionTrackerProvider)
        .recordCollectionView(key.collectionId, storeType: key.storeType);
    final raw = await ref
        .watch(apiClientProvider)
        .get(
          Api.products,
          query: {
            'store_type': key.storeType.wire,
            'collection': key.collectionId,
            'page_size': 20,
            'seed': ref.watch(catalogSessionSeedProvider),
          },
        );
    return _merge(const [], PageDecoder.cursor(raw, ProductSummary.fromJson));
  }

  Future<void> loadMore() async {
    final generation = _generation;
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      CollectionProductsState(
        items: current.items,
        nextUrl: current.nextUrl,
        loadingMore: true,
      ),
    );
    try {
      final raw = await ref.read(apiClientProvider).getUrl(current.nextUrl!);
      if (!ref.mounted || generation != _generation) return;
      final page = PageDecoder.cursor(raw, ProductSummary.fromJson);
      _visited.add(current.nextUrl!);
      state = AsyncData(
        _merge(
          current.items,
          page,
          // Server bir xil cursor qaytarsa cheksiz aylanmaslik uchun.
          sameCursor: _visited.contains(page.nextUrl),
        ),
      );
    } on Object {
      if (ref.mounted && generation == _generation) {
        state = AsyncData(
          CollectionProductsState(
            items: current.items,
            nextUrl: current.nextUrl,
            loadMoreFailed: true,
          ),
        );
      }
    }
  }

  CollectionProductsState _merge(
    List<ProductSummary> existing,
    CursorPage<ProductSummary> page, {
    bool sameCursor = false,
  }) {
    final ids = existing.map((product) => product.id).toSet();
    bool hidden(String? phase) =>
        phase == 'no_image' || phase == 'image_sold_out';
    return CollectionProductsState(
      items: [
        ...existing,
        if (!hidden(page.pagePhase))
          ...page.items.where(
            (product) =>
                product.isAvailableForBrowsing &&
                catalogProductHasImage(product) &&
                ids.add(product.id),
          ),
      ],
      nextUrl: sameCursor || hidden(page.pagePhase) || hidden(page.nextPhase)
          ? null
          : page.nextUrl,
    );
  }
}
