import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/domain/catalog_controller.dart';
import '../../store/domain/store_landing_controller.dart';
import 'restaurant_browse.dart';
import 'restaurant_menu.dart';

// A partial page is never written to the complete snapshot cache.
final _previewProvider =
    NotifierProvider.autoDispose<_MenuPreview, List<ProductSummary>?>(
      _MenuPreview.new,
    );

class _MenuPreview extends Notifier<List<ProductSummary>?> {
  @override
  List<ProductSummary>? build() {
    ref.watch(_restaurantDishesCacheProvider);
    return null;
  }

  void publish(List<ProductSummary> items) => state = items;
}

enum RestaurantLoad { complete, partial, interrupted }

final restaurantLoadProvider = Provider.autoDispose((ref) {
  final full = ref.watch(restaurantDishesProvider);
  if (full.hasValue || ref.watch(_previewProvider) == null) {
    return RestaurantLoad.complete;
  }
  return full.hasError ? RestaurantLoad.interrupted : RestaurantLoad.partial;
});

/// Restoranning barcha taomlari (sotuvdagi va "Tugadi") — bitta yig'ilgan
/// ro'yxat. Til/yozuv o'zgarsa yoki internet qaytsa qayta yuklanadi.
final restaurantDishesProvider =
    FutureProvider.autoDispose<List<ProductSummary>>((ref) async {
      final cache = ref.watch(_restaurantDishesCacheProvider);
      final cached = cache.snapshot;
      if (cached != null) {
        final age = DateTime.now().difference(cached.at);
        if (!age.isNegative && age < const Duration(seconds: 45)) {
          return cached.items;
        }
      }
      final preview = ref.watch(_previewProvider.notifier);
      final dishes = await ref
          .watch(catalogApiProvider)
          .fetchRestaurantMenu(
            onPreview: (items) {
              if (ref.mounted) preview.publish(items);
            },
          );
      if (ref.mounted) {
        cache.snapshot = (items: dishes, at: DateTime.now());
      }
      return dishes;
    }, retry: (_, _) => null);

// One short-lived in-memory snapshot per account/language. No periodic work
// and no disk request are needed when the user returns to a recent menu.
final _restaurantDishesCacheProvider = Provider<_RestaurantDishesCache>((ref) {
  ref.watch(apiLangProvider);
  ref.watch(uzScriptProvider);
  ref.watch(connectivityRecoveryProvider);
  ref.watch(accountScopeProvider);
  return _RestaurantDishesCache();
});

class _RestaurantDishesCache {
  ({List<ProductSummary> items, DateTime at})? snapshot;
}

/// Menyu sahifasi uchun tayyor ko'rinish: landing (kategoriyalar tartibi va
/// restoran nomi) + taomlar.
///
/// Landing yuklanmasa ham menyu chiqadi — bo'limlar taomlarning o'z
/// kategoriyalaridan quriladi. Taomlar yuklanmasa — xato (retry).
final restaurantMenuProvider = Provider.autoDispose<AsyncValue<RestaurantMenu>>(
  (ref) {
    final landing = ref.watch(storeLandingProvider(StoreType.restaurant));
    final dishes = ref.watch(restaurantDishesProvider);

    final items = dishes.value ?? ref.watch(_previewProvider);
    if (items == null) {
      if (dishes.hasError) {
        return AsyncError(dishes.error!, dishes.stackTrace ?? StackTrace.empty);
      }
      return const AsyncLoading();
    }
    final data = landing.value;
    return AsyncData(
      buildRestaurantMenu(
        storeName: data?.stores.firstOrNull?.name,
        categories: data?.categories ?? const [],
        dishes: items,
        topBanners: data?.topBanners ?? const [],
        productSections: data?.sections ?? const [],
      ),
    );
  },
);

final restaurantBrowseProvider = Provider.autoDispose<RestaurantBrowse?>((ref) {
  final menu = ref.watch(restaurantMenuProvider).value;
  return menu == null ? null : RestaurantBrowse.fromMenu(menu);
});

/// Pull-to-refresh: landing va taomlar serverdan qayta olinadi.
Future<void> refreshRestaurantMenu(WidgetRef ref) async {
  ref.invalidate(storeLandingProvider(StoreType.restaurant));
  ref.read(_restaurantDishesCacheProvider).snapshot = null;
  ref.invalidate(restaurantDishesProvider);
  try {
    await ref.read(restaurantDishesProvider.future);
  } on Object {
    // Xato menyu ekranida (retry bilan) ko'rsatiladi.
  }
}
