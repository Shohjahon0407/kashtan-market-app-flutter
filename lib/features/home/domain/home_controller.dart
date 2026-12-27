import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/storage/json_disk_cache.dart';
import '../data/home_api.dart';
import '../data/home_models.dart';

final homeApiProvider = Provider<HomeApi>(
  (ref) => HomeApi(
    ref.watch(apiClientProvider),
    cache: ref.watch(jsonDiskCacheProvider),
    cacheKeySuffix: ref.watch(cacheKeySuffixProvider),
  ),
);

/// Bosh ekran ma'lumoti.
///
/// Til o'zgarganda avtomatik qayta yuklanadi (`watch(apiLangProvider)` —
/// provider qayta quriladi va yangi `lang` bilan so'raydi).
///
/// Tezlik: HomeApi har muvaffaqiyatli javobni diskka yozadi — app ochilganda
/// avval o'sha kesh DARHOL ko'rsatiladi, yangisi fonda kelib almashtiradi
/// (stale-while-revalidate). Internet ishlamasa kesh ko'rsatilib turaveradi.
final homeControllerProvider = AsyncNotifierProvider<HomeController, HomeData>(
  HomeController.new,
  // GET transport already retries network failures; reveal the retry action
  // on terminal failure instead of restarting the whole page request.
  retry: (_, _) => null,
);

class HomeController extends AsyncNotifier<HomeData> {
  var _buildRevision = 0;

  @override
  Future<HomeData> build() async {
    listenForConnectionRecovery(ref, () async {
      if (!state.isLoading) await refresh();
    });
    ref.watch(apiLangProvider);
    ref.watch(uzScriptProvider);
    final revision = ++_buildRevision;

    final cachedRaw = await ref
        .read(jsonDiskCacheProvider)
        .read(
          homeCacheKey(ref.read(cacheKeySuffixProvider)()),
          maxAge: const Duration(days: 3),
        );
    if (cachedRaw != null) {
      HomeData? cached;
      try {
        cached = HomeData.fromJson(cachedRaw);
      } on Object {
        cached = null; // eski format — keshni e'tiborsiz qoldiramiz
      }
      if (cached != null) {
        unawaited(_revalidate(revision));
        return cached;
      }
    }
    return ref.read(homeApiProvider).fetch();
  }

  /// Kesh ko'rsatilgandan keyin fonda yangilash. Xato bo'lsa jim qolamiz —
  /// ekranda kesh bor.
  Future<void> _revalidate(int revision) async {
    try {
      final fresh = await ref.read(homeApiProvider).fetch();
      if (revision == _buildRevision) state = AsyncData(fresh);
    } on Object {
      // Oflayn — keshdagi ko'rinish qoladi.
    }
  }

  /// Pull-to-refresh: eski ma'lumot ekranda qoladi (RefreshIndicator o'z
  /// spinnerini ko'rsatadi), xato bo'lsa ham eski ro'yxat yo'qolmaydi.
  ///
  /// Bir vaqtda bitta so'rov; xato ekranidan qayta urinishda spinner
  /// ko'rinadi (aks holda tugma hech narsa qilmayotgandek tuyulib, ketma-ket
  /// bosishlar parallel GET'lar yuborardi).
  Future<void> refresh() => _refreshInFlight ??= _refresh().whenComplete(
    () => _refreshInFlight = null,
  );

  Future<void>? _refreshInFlight;

  Future<void> _refresh() async {
    final previous = state.value;
    if (previous == null) state = const AsyncLoading();
    try {
      final fresh = await ref.read(homeApiProvider).fetch();
      if (!ref.mounted) return;
      state = AsyncData(fresh);
    } on Object catch (error, stack) {
      if (!ref.mounted) return;
      if (previous != null) {
        state = AsyncData(previous);
      } else {
        state = AsyncError(error, stack);
      }
    }
  }
}
