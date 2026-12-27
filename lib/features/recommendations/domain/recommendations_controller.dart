import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/store_scope/store_type.dart';
import '../../auth/domain/auth_controller.dart';
import '../../catalog/data/product_models.dart';
import 'interaction_tracker.dart';

/// Tavsiya lentasi holati.
class ForYouFeed {
  const ForYouFeed({
    this.items = const [],
    this.nextOffset,
    this.isLoadingMore = false,
  });

  final List<ProductSummary> items;
  final int? nextOffset;
  final bool isLoadingMore;

  bool get hasMore => nextOffset != null;

  ForYouFeed _withLoadingMore(bool loading) =>
      ForYouFeed(items: items, nextOffset: nextOffset, isLoadingMore: loading);
}

/// Buyurtmalar ekranidagi barcha do'konlar tavsiyalari.
final forYouControllerProvider =
    AsyncNotifierProvider<ForYouController, ForYouFeed>(ForYouController.new);

/// Bosh ekranda faqat Ofiyat taomlari. Sahifalash buyurtmalardan mustaqil.
final homeForYouControllerProvider =
    AsyncNotifierProvider<ForYouController, ForYouFeed>(
      () => ForYouController(storeType: StoreType.restaurant),
    );

class ForYouController extends AsyncNotifier<ForYouFeed> {
  ForYouController({StoreType? storeType}) : _storeType = storeType;

  static const refreshEveryActivity = 3;
  static const pageSize = 20;

  final StoreType? _storeType;
  int _loadedAtActivity = 0;
  int _session = _newSession();
  int _generation = 0;
  bool _refreshing = false;

  static int _newSession() =>
      DateTime.now().microsecondsSinceEpoch % 1000000 + 1;

  @override
  Future<ForYouFeed> build() async {
    ref.watch(apiLangProvider);
    // Login/logout — boshqa identity, boshqa tavsiya.
    ref.watch(authControllerProvider.select((auth) => auth.isAuthenticated));
    ref.listen<int>(recoActivityProvider, (_, next) {
      if (next - _loadedAtActivity >= refreshEveryActivity) {
        unawaited(refresh());
      }
    });
    _loadedAtActivity = ref.read(recoActivityProvider);
    _generation++;
    _refreshing = false;
    _session = _newSession();
    return await _firstPage(_session) ?? const ForYouFeed();
  }

  Future<ForYouFeed?> _firstPage(int session) async {
    try {
      // Yangi ko'rishlar serverga yetib borsin — keyin so'raymiz. Lekin
      // ko'pi bilan 1 s: sekin tarmoqda bu POST 8–15 s osilib, «Siz uchun»
      // qatorini shuncha kechiktirardi. Flush fonda tugaydi.
      await ref
          .read(interactionTrackerProvider)
          .flush()
          .timeout(const Duration(seconds: 1), onTimeout: () {})
          .catchError((Object _) {});
      return await _fetchPage(offset: 0, session: session);
    } on Object {
      return null;
    }
  }

  Future<ForYouFeed> _fetchPage({
    required int offset,
    required int session,
    List<ProductSummary> existing = const [],
  }) async {
    final page = await ref
        .read(recommendationsApiProvider)
        .forYou(
          storeType: _storeType?.wire,
          limit: pageSize,
          offset: offset,
          session: session,
        );
    final known = existing.map((item) => item.id).toSet();
    // Use the server's offset, not the number displayed after filtering.
    final next = page.nextOffset ?? offset + page.items.length;
    return ForYouFeed(
      items: [
        ...existing,
        for (final item in page.items)
          if ((_storeType == null || item.storeType == _storeType) &&
              item.isAvailableForBrowsing &&
              known.add(item.id))
            item,
      ],
      nextOffset: page.hasMore && next > offset ? next : null,
    );
  }

  /// Yangi sessiya: so'nggi ko'rishlar hisobga olingan yangi tartib.
  Future<void> refresh() async {
    if (_refreshing || !ref.mounted) return;
    _refreshing = true;
    final generation = ++_generation;
    try {
      _loadedAtActivity = ref.read(recoActivityProvider);
      final session = _newSession();
      final feed = await _firstPage(session);
      if (!ref.mounted || generation != _generation) return;
      if (feed != null) {
        _session = session;
        state = AsyncData(feed);
      } else if (state.value case final current? when current.isLoadingMore) {
        state = AsyncData(current._withLoadingMore(false));
      }
    } finally {
      if (generation == _generation) _refreshing = false;
    }
  }

  /// Keyingi bo'lak (rail oxiriga yaqinlashganda).
  Future<void> loadMore() async {
    if (_refreshing) return;
    final current = state.value;
    final offset = current?.nextOffset;
    if (current == null || offset == null || current.isLoadingMore) return;
    final generation = _generation;
    state = AsyncData(current._withLoadingMore(true));
    try {
      final feed = await _fetchPage(
        offset: offset,
        session: _session,
        existing: current.items,
      );
      if (!ref.mounted || generation != _generation) return;
      state = AsyncData(feed);
    } on Object {
      if (!ref.mounted || generation != _generation) return;
      // Xato — keyingi scroll'da yana urinadi.
      state = AsyncData(current._withLoadingMore(false));
    }
  }
}

/// Bitta mahsulotga o'xshashlar (katalogdagi "«X»ga o'xshashlar" qatori).
final similarProductsProvider = FutureProvider.autoDispose
    .family<List<ProductSummary>, String>((ref, productId) async {
      ref.watch(apiLangProvider);
      try {
        return await ref.read(recommendationsApiProvider).similar(productId);
      } on Object {
        return const [];
      }
    });

/// Katalog sessiyasi: backend shu son bo'yicha userning qiziqish
/// snapshot'ini oladi (cursor sahifalari orasida tartib o'zgarmaydi).
/// Pull-to-refresh yangi son oladi — yangi ko'rishlar hisobga olinadi.
final catalogRecoSessionProvider =
    NotifierProvider<CatalogRecoSessionController, int>(
      CatalogRecoSessionController.new,
    );

class CatalogRecoSessionController extends Notifier<int> {
  static int _next() => DateTime.now().microsecondsSinceEpoch % 1000000 + 1;

  @override
  int build() => _next();

  void renew() {
    var next = _next();
    if (next == state) next = next % 1000000 + 1;
    state = next;
  }
}
