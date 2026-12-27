import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/widgets/ornament_loading.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/presentation/widgets/product_card.dart';
import '../../../recommendations/domain/interaction_tracker.dart';
import '../../data/cart_models.dart';
import '../../domain/cart_controller.dart';
import '../../domain/cart_recommendations_provider.dart';

class CartRecommendations extends ConsumerWidget {
  const CartRecommendations({
    this.storeType,
    this.minimumMode = false,
    this.showFallback = false,
    this.onBrowse,
    this.grid = false,
    super.key,
  });

  final StoreType? storeType;
  final bool minimumMode;
  final bool showFallback;
  final VoidCallback? onBrowse;

  /// Do'kon savatida: pastga davom etadigan 2 ustunli grid (Uzum kabi).
  final bool grid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final response = ref.watch(cartRecommendationsProvider(storeType));
    // Savatdagi mahsulot «Kerak bo'lib qolishi mumkin»da yana chiqmasin
    // (qo'shilgandan keyin ham ro'yxatda turib qolardi). Kalit — tartiblangan
    // id'lar satri: faqat tarkib o'zgarganda qayta quriladi, miqdorda emas.
    final store = storeType;
    final inCartKey = store == null
        ? ''
        : ref.watch(
            cartControllerProvider(store).select((cart) {
              final ids = [
                for (final item in cart.value?.cart.items ?? const <CartItem>[])
                  item.product.id,
              ]..sort();
              return ids.join(',');
            }),
          );
    final inCart = inCartKey.isEmpty
        ? const <String>{}
        : inCartKey.split(',').toSet();
    final loaded = response.value;
    final products = loaded
        ?.where((product) => !inCart.contains(product.id))
        .toList();
    if ((products == null || products.isEmpty) && !showFallback) {
      return const SizedBox.shrink();
    }
    // Hammasi savatda — bu xato emas, «Qayta urinish» ko'rsatilmaydi.
    if (loaded != null && loaded.isNotEmpty && products!.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Padding(
      key: ValueKey('cart-recommendations-${storeType?.wire ?? 'all'}'),
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sarlavha va havola bitta qatorda: Wrap havolani yangi qatorga
          // tushirib, ichki padding tufayli chapdan surilgan ko'rinardi.
          Row(
            children: [
              Expanded(
                child: Text(
                  minimumMode
                      ? l10n.cartMinimumRecommendations
                      : l10n.cartRecommendationsTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (onBrowse != null) ...[
                const SizedBox(width: 8),
                // Katta shriftda ham sig'adi: kerak bo'lsa 2 qatorga o'tadi.
                Flexible(
                  child: TextButton(
                    key: const ValueKey('cart-browse-products'),
                    onPressed: onBrowse,
                    child: Text(
                      l10n.cartAllProducts,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          if (products == null)
            const OrnamentLoading(compact: true)
          else if (products.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('cart-recommendations-retry'),
                onPressed: () =>
                    ref.invalidate(cartRecommendationsProvider(storeType)),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l10n.commonRetry),
              ),
            )
          else if (grid)
            GridView.builder(
              key: PageStorageKey(
                'cart-suggestions-${storeType?.wire ?? 'all'}',
              ),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                // Katta shriftda karta cho'ziladi — matn kesilmasin.
                childAspectRatio: (0.70 / math.max(1.0, scale * .9)).clamp(
                  0.42,
                  0.70,
                ),
              ),
              itemBuilder: (context, index) {
                final product = products[index];
                return KeyedSubtree(
                  key: ValueKey('cart-recommendation-${product.id}'),
                  child: ProductCard(
                    product: product,
                    storeType:
                        storeType ?? StoreType.fromWire(product.storeTypeWire)!,
                    catalogStyle: true,
                    showReport: false,
                    track: ProductTrack(source: 'cart', position: index),
                  ),
                );
              },
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (!constraints.hasBoundedWidth || constraints.maxWidth <= 0) {
                  return const SizedBox.shrink();
                }
                final width = math.min(
                  constraints.maxWidth,
                  (constraints.maxWidth / 2.25).clamp(145.0, 205.0) *
                      math.max(1.0, scale * .8),
                );
                return SizedBox(
                  height: 250 + math.max(0.0, scale - 1) * 120,
                  child: ListView.separated(
                    key: PageStorageKey(
                      'cart-suggestions-${storeType?.wire ?? 'all'}',
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final product = products[index];
                      return SizedBox(
                        key: ValueKey('cart-recommendation-${product.id}'),
                        width: width,
                        child: ProductCard(
                          product: product,
                          storeType:
                              storeType ??
                              StoreType.fromWire(product.storeTypeWire)!,
                          compact: true,
                          showReport: false,
                          track: ProductTrack(source: 'cart', position: index),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
