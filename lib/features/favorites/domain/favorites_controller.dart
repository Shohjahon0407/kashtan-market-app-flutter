import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/store_scope/store_type.dart';
import '../../auth/domain/auth_controller.dart';
import '../../catalog/data/product_models.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../data/favorite_models.dart';
import '../data/favorites_api.dart';

final favoritesApiProvider = Provider<FavoritesApi>(
  (ref) => FavoritesApi(
    ref.watch(apiClientProvider),
    cache: ref.watch(privateJsonCacheProvider),
    cacheKeySuffix: ref.watch(cacheKeySuffixProvider),
  ),
);

class FavoritesState {
  const FavoritesState({
    required this.items,
    this.busyProductIds = const {},
    this.mutationFailure,
  });

  final List<FavoriteEntry> items;
  final Set<String> busyProductIds;
  final ApiFailure? mutationFailure;

  bool contains(String productId) =>
      items.any((entry) => entry.product.id == productId);

  List<FavoriteEntry> forStore(StoreType storeType) => items
      .where((entry) => entry.product.storeType == storeType)
      .toList(growable: false);

  FavoritesState copyWith({
    List<FavoriteEntry>? items,
    Set<String>? busyProductIds,
    ApiFailure? Function()? mutationFailure,
  }) => FavoritesState(
    items: items ?? this.items,
    busyProductIds: busyProductIds ?? this.busyProductIds,
    mutationFailure: mutationFailure != null
        ? mutationFailure()
        : this.mutationFailure,
  );
}

/// Backend favorites ro'yxati global. Bitta provider uni bir marta yuklaydi,
/// store ekranlari esa [FavoritesState.forStore] bilan client-side ajratadi.
final favoritesControllerProvider =
    AsyncNotifierProvider<FavoritesController, FavoritesState>(
      FavoritesController.new,
    );

class FavoritesController extends AsyncNotifier<FavoritesState> {
  int _generation = 0;
  @override
  Future<FavoritesState> build() async {
    _generation++;
    _refreshInFlight = null;
    ref.watch(accountScopeProvider);
    ref.onDispose(() => _generation++);
    listenForConnectionRecovery(ref, () async {
      if (!state.isLoading &&
          ref.read(authControllerProvider).isAuthenticated &&
          state.value?.busyProductIds.isNotEmpty != true) {
        await refresh();
      }
    });
    ref.watch(apiLangProvider);
    ref.watch(uzScriptProvider);
    if (!ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    )) {
      return const FavoritesState(items: []);
    }
    final api = ref.watch(favoritesApiProvider);
    try {
      return FavoritesState(items: await api.fetch());
    } on ApiFailure {
      // Oflayn: oxirgi ro'yxat diskdan.
      final cached = await api.cachedFavorites();
      if (cached == null) rethrow;
      return FavoritesState(items: cached);
    }
  }

  /// Yangilash ro'yxatni BO'SHATMAYDI: xato bo'lsa ko'rinib turgan ro'yxat
  /// ekranda qoladi (ilgari `AsyncLoading` qo'yilib, oflaynda ekran
  /// tozalanardi). Bir vaqtda bitta so'rov: "Qayta urinish"ni ketma-ket
  /// bosish parallel GET'lar yubormaydi.
  Future<void> refresh() {
    if (state.value?.busyProductIds.isNotEmpty == true) return Future.value();
    final generation = _generation;
    return _refreshInFlight ??= _refresh().whenComplete(() {
      if (_generation == generation) _refreshInFlight = null;
    });
  }

  Future<void>? _refreshInFlight;

  Future<void> _refresh() async {
    final generation = _generation;
    // Xato ekranidan qayta urinish: spinner ko'rinsin (aks holda bosish
    // hech narsa qilmayotgandek tuyuladi).
    if (state.value == null) state = const AsyncLoading();
    try {
      final items = await ref.read(favoritesApiProvider).fetch();
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(
        FavoritesState(
          items: items,
          busyProductIds: state.value?.busyProductIds ?? const {},
        ),
      );
    } on Object catch (error, stack) {
      if (!ref.mounted || generation != _generation) return;
      final shown = state.value;
      state = shown != null
          ? AsyncData(shown.copyWith(busyProductIds: const {}))
          : AsyncError(error, stack);
    }
  }

  Future<void> toggle(ProductSummary product) async {
    final current = state.value;
    if (current == null || current.busyProductIds.isNotEmpty) return;
    // Ignore any list response that predates this mutation.
    final generation = ++_generation;
    _refreshInFlight = null;
    final wasFavorite = current.contains(product.id);
    if (!wasFavorite) {
      // Analitika: sevimlilarga qo'shish — qiziqish belgisi.
      ref
          .read(interactionTrackerProvider)
          .recordFavorite(product.id, storeType: product.storeType);
    } else {
      ref
          .read(interactionTrackerProvider)
          .recordAction(
            'favorite_remove',
            props: {
              'product_id': product.id,
              'store_type': ?product.storeType?.wire,
            },
          );
    }
    List<FavoriteEntry> withFavorite(
      FavoritesState base, {
      required bool favorite,
    }) {
      final without = base.items
          .where((entry) => entry.product.id != product.id)
          .toList(growable: false);
      if (!favorite) return without;
      final existing = base.items
          .where((entry) => entry.product.id == product.id)
          .firstOrNull;
      return [
        existing ??
            FavoriteEntry(id: 'optimistic:${product.id}', product: product),
        ...without,
      ];
    }

    state = AsyncData(
      current.copyWith(
        items: withFavorite(current, favorite: !wasFavorite),
        busyProductIds: {...current.busyProductIds, product.id},
        mutationFailure: () => null,
      ),
    );
    final bool isFavorite;
    try {
      isFavorite = await ref.read(favoritesApiProvider).toggle(product.id);
    } on ApiFailure catch (failure) {
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(current.copyWith(mutationFailure: () => failure));
      return;
    }
    if (!ref.mounted || generation != _generation) return;
    // Server javobi — haqiqat. Tugma darhol bo'shaydi; to'liq ro'yxat fonda
    // yangilanadi va uning xatosi tanlovni orqaga qaytarmaydi (ilgari GET
    // xato bo'lsa yurak eski holatga qaytib, server bilan farq qilardi).
    final base = state.value ?? current;
    state = AsyncData(
      base.copyWith(
        items: withFavorite(base, favorite: isFavorite),
        busyProductIds: {...base.busyProductIds}..remove(product.id),
      ),
    );
    unawaited(refresh());
  }
}
