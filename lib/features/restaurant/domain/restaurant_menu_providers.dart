import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/store_scope/store_type.dart';
import '../../catalog/data/product_models.dart';
import '../../catalog/domain/catalog_controller.dart';
import '../../store/domain/store_landing_controller.dart';
import 'restaurant_browse.dart';
import 'restaurant_menu.dart';

/// Restoranning barcha taomlari (sotuvdagi va "Tugadi") — bitta yig'ilgan
/// ro'yxat. Til/yozuv o'zgarsa yoki internet qaytsa qayta yuklanadi.
final restaurantDishesProvider =
    FutureProvider.autoDispose<List<ProductSummary>>((ref) async {
      ref.watch(apiLangProvider);
      ref.watch(uzScriptProvider);
      ref.watch(connectivityRecoveryProvider);
      return ref.watch(catalogApiProvider).fetchRestaurantMenu();
    });

/// Menyu sahifasi uchun tayyor ko'rinish: landing (kategoriyalar tartibi va
/// restoran nomi) + taomlar.
///
/// Landing yuklanmasa ham menyu chiqadi — bo'limlar taomlarning o'z
/// kategoriyalaridan quriladi. Taomlar yuklanmasa — xato (retry).
final restaurantMenuProvider = Provider.autoDispose<AsyncValue<RestaurantMenu>>(
  (ref) {
    final landing = ref.watch(storeLandingProvider(StoreType.restaurant));
    final dishes = ref.watch(restaurantDishesProvider);

    final items = dishes.value;
    if (items == null) {
      if (dishes.hasError) {
        return AsyncError(dishes.error!, dishes.stackTrace ?? StackTrace.empty);
      }
      return const AsyncLoading();
    }
    final data = landing.value;
    if (data == null && !landing.hasError) return const AsyncLoading();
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
  ref.invalidate(restaurantDishesProvider);
  try {
    await ref.read(restaurantDishesProvider.future);
  } on Object {
    // Xato menyu ekranida (retry bilan) ko'rsatiladi.
  }
}
