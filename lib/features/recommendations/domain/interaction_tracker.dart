import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/store_scope/store_type.dart';
import '../../analytics/domain/app_session.dart';
import '../../analytics/domain/device_info.dart';
import '../data/recommendations_api.dart';

final recommendationsApiProvider = Provider<RecommendationsApi>(
  (ref) => RecommendationsApi(ref.watch(apiClientProvider)),
);

/// Analitika konteksti: mahsulot kartasi qayerda va nechanchi o'rinda
/// turibdi. Berilsa — karta ko'rsatilishi (`impression`) va bosilishi
/// (`click` / qidiruvda `search_click`) serverga yoziladi.
class ProductTrack {
  const ProductTrack({
    required this.source,
    this.position,
    this.collectionId,
    this.query,
  });

  /// `grid`, `shelf`, `for_you`, `search`, `category`, `collection`, …
  final String source;
  final int? position;

  /// Vitrina bo'limi (`landing.sections[].id`) — qaysi bo'lim ishlayotganini
  /// o'lchash uchun.
  final String? collectionId;

  /// Qidiruv natijasi bo'lsa — so'rov matni.
  final String? query;
}

/// Oxirgi ochib ko'rilgan mahsulot — katalog shu signal bilan "«X»ga
/// o'xshashlar" qatorini qo'yadi.
class ProductViewSignal {
  const ProductViewSignal({
    required this.productId,
    required this.name,
    required this.storeType,
    required this.at,
  });

  final String productId;
  final String name;
  final StoreType? storeType;
  final DateTime at;
}

final lastProductViewProvider =
    NotifierProvider<LastProductViewController, ProductViewSignal?>(
      LastProductViewController.new,
    );

class LastProductViewController extends Notifier<ProductViewSignal?> {
  @override
  ProductViewSignal? build() {
    ref.watch(accountScopeProvider);
    return null;
  }

  void set(ProductViewSignal signal) => state = signal;
}

/// Shu sessiyadagi qiziqish hodisalari soni — "Siz uchun" qachon qayta
/// yuklanishini biladi.
final recoActivityProvider = NotifierProvider<RecoActivityController, int>(
  RecoActivityController.new,
);

class RecoActivityController extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

// Tur ochiq yozilgan: `appSessionProvider` bilan o'zaro murojaat (ikkalasi
// ham yopilma ichida) tur chiqarishda sikl bermasin.
final Provider<InteractionTracker> interactionTrackerProvider = Provider((ref) {
  PrefsStore? prefs;
  try {
    prefs = ref.watch(prefsStoreProvider);
  } on Object {
    prefs = null; // ba'zi testlar prefs ulamaydi — navbat faqat xotirada
  }
  final owner = ref.watch(accountScopeProvider);
  if (prefs?.getString('reco.event_queue') != null) {
    unawaited(prefs?.remove('reco.event_queue'));
  }
  final tracker = InteractionTracker(
    owner: owner,
    isCurrent: () => ref.mounted && ref.read(accountScopeProvider) == owner,
    send: (events) => ref
        .read(recommendationsApiProvider)
        .postEvents(events, device: ref.read(deviceInfoProvider)),
    sessionId: () => ref.mounted ? ref.read(appSessionProvider).id : null,
    prefs: prefs,
    onActivity: (signal) {
      if (!ref.mounted) return;
      ref.read(recoActivityProvider.notifier).bump();
      if (signal != null) {
        ref.read(lastProductViewProvider.notifier).set(signal);
      }
    },
  );
  return tracker;
});

/// Foydalanuvchi qiziqishi hodisalarini yig'ib, serverga paketlab yuboradi.
///
/// **Taymer ishlatilmaydi** (testlarda osilib qolmasin, fonda batareya
/// yemasin): navbat ≥ [batchSize] bo'lsa, oxirgi yuborishdan ≥ [minInterval]
/// o'tib yangi hodisa kelsa yoki ilova fonga ketganda ([flush]) yuboriladi.
/// Xato bo'lsa navbatda qoladi; prefs'ga ham yoziladi — ilova yopilsa ham
/// yo'qolmaydi.
class InteractionTracker {
  InteractionTracker({
    required Future<void> Function(List<Map<String, Object?>>) send,
    this.owner = 'guest',
    this.isCurrent,
    String? Function()? sessionId,
    PrefsStore? prefs,
    void Function(ProductViewSignal? signal)? onActivity,
    DateTime Function()? clock,
  }) : _send = send,
       _sessionId = sessionId,
       _prefs = prefs,
       _onActivity = onActivity,
       _clock = clock ?? DateTime.now {
    _lastFlushAt = _clock();
    _restore();
  }

  static const batchSize = 8;

  /// Ko'rsatilishlar (impression) ko'p bo'ladi: ular navbatni tez to'ldiradi,
  /// lekin shoshilinch emas — shuncha yig'ilganda yoki [minInterval] o'tganda
  /// ketadi (har scroll'da so'rov yubormaslik uchun).
  static const quietBatchSize = 40;

  /// Muhim hodisalar (ko'rish, qidiruv, bosish, savat…) navbati.
  static const maxQueue = 100;

  /// Ko'rsatilishlar alohida chegaralanadi — ular ko'payib, muhim
  /// hodisalarni navbatdan siqib chiqarmasin.
  static const maxImpressions = 200;

  /// Ilova faolligi (sessiya, ekran, harakat) ham alohida navbatda: uzoq
  /// oflayn sessiya ko'rish/qidiruv hodisalarini siqib chiqarmasin.
  static const maxActivity = 200;
  static const _activityTypes = {
    'session_start',
    'app_background',
    'app_foreground',
    'screen_view',
    'action',
  };

  /// Server bitta so'rovda shuncha hodisa qabul qiladi.
  static const sendLimit = 100;
  static const _maxSeen = 4000;
  static const minInterval = Duration(seconds: 15);
  static const _searchMergeWindow = Duration(seconds: 20);

  /// Mehmon navbatidan akkauntga faqat shuncha yangi hodisalar o'tadi.
  static const _guestEventsAge = Duration(days: 7);
  static const _guestOwner = 'guest';
  final String owner;
  final bool Function()? isCurrent;
  static String _keyOf(String owner) => 'reco.event_queue.v2.$owner';
  String get _prefsKey => _keyOf(owner);

  final Future<void> Function(List<Map<String, Object?>>) _send;

  /// Joriy ilova sessiyasi (`AppSessionController.id`) — har hodisaga
  /// qo'shiladi, server shu bo'yicha sessiyani yig'adi.
  final String? Function()? _sessionId;
  final PrefsStore? _prefs;
  final void Function(ProductViewSignal? signal)? _onActivity;
  final DateTime Function() _clock;
  final List<Map<String, Object?>> _queue = [];

  /// Shu sessiyada allaqachon yozilgan ko'rsatilish/ochilishlar — bitta karta
  /// har rebuild yoki qayta scroll'da takror yozilmaydi.
  final Set<String> _seen = {};
  late DateTime _lastFlushAt;
  bool _sending = false;
  bool _flushAgain = false;

  List<Map<String, Object?>> get pending => List.unmodifiable(_queue);

  /// Mahsulot sahifasidan chiqilganda: qancha qaradi va qancha pastga tushdi.
  void recordView({
    required String productId,
    required Duration dwell,
    required double scrollDepth,
    String name = '',
    StoreType? storeType,
    String source = 'detail',
    bool notify = true,
  }) {
    if (productId.isEmpty) return;
    final now = _clock();
    _enqueue({
      'type': 'view',
      'product_id': productId,
      'dwell_ms': dwell.inMilliseconds.clamp(0, 30 * 60 * 1000),
      'scroll_depth': double.parse(
        scrollDepth.clamp(0.0, 1.0).toStringAsFixed(2),
      ),
      'source': source,
      'at': now.toUtc().toIso8601String(),
    });
    // [notify] = false: faqat analitika (restoran taomi) — «Siz uchun» va
    // "o'xshashlar" qatori bu ko'rishdan qayta qurilmaydi.
    if (notify) {
      _onActivity?.call(
        ProductViewSignal(
          productId: productId,
          name: name,
          storeType: storeType,
          at: now,
        ),
      );
    }
    _maybeFlush();
  }

  /// Karta ro'yxatda ko'rsatildi (sessiyada bir joyda bir marta).
  void recordImpression(
    String productId,
    ProductTrack track, {
    StoreType? storeType,
  }) {
    if (productId.isEmpty) return;
    final key = 'i:${track.source}:${track.collectionId ?? ''}:$productId';
    if (!_markSeen(key)) return;
    _enqueue(_interaction('impression', productId, track, storeType));
    _maybeFlush(quiet: true);
  }

  /// Karta bosildi. Qidiruv natijasi bo'lsa — `search_click`, va o'sha
  /// qidiruv "yakuniy" deb belgilanadi (yozish paytidagi yarim so'z emas).
  void recordClick(
    String productId,
    ProductTrack track, {
    StoreType? storeType,
  }) {
    if (productId.isEmpty) return;
    final query = track.query?.trim() ?? '';
    if (query.isNotEmpty) _markSearchFinal(query);
    _enqueue(
      _interaction(
        query.isEmpty ? 'click' : 'search_click',
        productId,
        track,
        storeType,
      ),
    );
    _maybeFlush();
  }

  /// Savatga qo'shildi / sevimlilarga qo'shildi — kuchli qiziqish belgisi.
  void recordCartAdd(String productId, {StoreType? storeType}) =>
      _recordIntent('add_to_cart', productId, storeType);

  void recordFavorite(String productId, {StoreType? storeType}) =>
      _recordIntent('favorite', productId, storeType);

  void _recordIntent(String type, String productId, StoreType? storeType) {
    if (productId.isEmpty) return;
    _enqueue({
      'type': type,
      'product_id': productId,
      'store_type': ?storeType?.wire,
      'at': _clock().toUtc().toIso8601String(),
    });
    _onActivity?.call(null);
    _maybeFlush();
  }

  /// Kategoriya sahifasi ochildi (sessiyada bir marta).
  void recordCategoryView(String categoryId, {StoreType? storeType}) {
    if (categoryId.isEmpty || !_markSeen('c:$categoryId')) return;
    _enqueue({
      'type': 'category_view',
      'category_id': categoryId,
      'store_type': ?storeType?.wire,
      'at': _clock().toUtc().toIso8601String(),
    });
    _maybeFlush();
  }

  /// Vitrina bo'limining to'liq ro'yxati ochildi («Barchasi»).
  void recordCollectionView(String collectionId, {StoreType? storeType}) {
    final id = int.tryParse(collectionId);
    if (id == null || !_markSeen('s:$collectionId')) return;
    _enqueue({
      'type': 'collection_view',
      'collection_id': id,
      'store_type': ?storeType?.wire,
      'at': _clock().toUtc().toIso8601String(),
    });
    _maybeFlush();
  }

  Map<String, Object?> _interaction(
    String type,
    String productId,
    ProductTrack track,
    StoreType? storeType,
  ) {
    final query = track.query?.trim() ?? '';
    return {
      'type': type,
      'product_id': productId,
      'source': track.source,
      'position': ?track.position,
      'collection_id': ?int.tryParse(track.collectionId ?? ''),
      if (query.isNotEmpty) 'query': query,
      'store_type': ?storeType?.wire,
      'at': _clock().toUtc().toIso8601String(),
    };
  }

  bool _markSeen(String key) {
    if (_seen.length >= _maxSeen) _seen.clear();
    return _seen.add(key);
  }

  void _markSearchFinal(String query) {
    final lower = query.toLowerCase();
    for (final event in _queue.reversed) {
      if (event['type'] != 'search') continue;
      if ((event['query'] as String? ?? '').toLowerCase() == lower) {
        event['final'] = true;
        _persist();
      }
      return;
    }
  }

  /// Qidiruv so'zi. Debounce ketma-ketligi ("cho" → "choy" → "choynak")
  /// bitta hodisaga birlashadi. [resultCount] — nechta natija chiqdi
  /// (0 — mijoz so'ragan narsa topilmadi).
  void recordSearch(String query, {StoreType? storeType, int? resultCount}) {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    final now = _clock();
    final last = _queue.isEmpty ? null : _queue.last;
    if (last != null && last['type'] == 'search') {
      final previous = (last['query'] as String? ?? '').toLowerCase();
      final at = DateTime.tryParse(last['at'] as String? ?? '');
      final lower = trimmed.toLowerCase();
      final related = lower.startsWith(previous) || previous.startsWith(lower);
      if (related &&
          at != null &&
          now.toUtc().difference(at) <= _searchMergeWindow) {
        _queue.removeLast();
      }
    }
    _enqueue({
      'type': 'search',
      'query': trimmed,
      'store_type': ?storeType?.wire,
      'result_count': ?resultCount,
      'at': now.toUtc().toIso8601String(),
    });
    _onActivity?.call(null);
    _maybeFlush();
  }

  /// Sessiya boshlandi / ilova fonga ketdi / qaytdi (`AppSessionController`).
  void recordLifecycle(String type, {Map<String, Object?> props = const {}}) {
    _enqueue({
      'type': type,
      if (props.isNotEmpty) 'props': props,
      'at': _clock().toUtc().toIso8601String(),
    });
    // Fonga ketishda `flush()`ni chaqiruvchi o'zi bajaradi.
    if (type == 'session_start') _maybeFlush();
  }

  /// Ekran ochildi. [name] — `home`, `catalog`, `product_detail`, `cart`…
  void recordScreen(String name, {Map<String, Object?> props = const {}}) {
    if (name.isEmpty) return;
    _enqueue({
      'type': 'screen_view',
      'name': name,
      if (props.isNotEmpty) 'props': props,
      'at': _clock().toUtc().toIso8601String(),
    });
    _maybeFlush(quiet: true);
  }

  /// Ekran bo'lmagan harakat: `order_placed`, `banner_click`, `store_switch`…
  /// [name] — faqat kichik lotin harflari, raqam va `_` (40 belgigacha).
  void recordAction(String name, {Map<String, Object?> props = const {}}) {
    if (name.isEmpty) return;
    _enqueue({
      'type': 'action',
      'name': name,
      if (props.isNotEmpty) 'props': props,
      'at': _clock().toUtc().toIso8601String(),
    });
    _maybeFlush();
  }

  /// Buyurtma yo'lidagi asosiy tugma bosildi. [button] nomlari admin
  /// paneldagi «Faollik»da o'zbekcha ko'rsatiladi (`cart_login`,
  /// `order_submit`…) — yangi nom qo'shilsa, u yerga ham qo'shiladi.
  void recordTap(String button, {StoreType? storeType}) => recordAction(
    'tap',
    props: {'button': button, 'store_type': ?storeType?.wire},
  );

  static bool _isImpression(Map<String, Object?> event) =>
      event['type'] == 'impression';

  /// Navbat sinfi: 0 — muhim hodisalar, 1 — ko'rsatilish, 2 — ilova faolligi.
  static int _classOf(Map<String, Object?> event) {
    if (_isImpression(event)) return 1;
    return _activityTypes.contains(event['type']) ? 2 : 0;
  }

  void _enqueue(Map<String, Object?> event) {
    final sessionId = _sessionId?.call();
    if (sessionId != null) event['session_id'] = sessionId;
    _queue.add(event);
    final kind = _classOf(event);
    final limit = const [maxQueue, maxImpressions, maxActivity][kind];
    var count = _queue.where((e) => _classOf(e) == kind).length;
    while (count > limit) {
      _queue.removeAt(_queue.indexWhere((e) => _classOf(e) == kind));
      count--;
    }
    // Ko'rsatilish har kartada keladi — har safar diskka yozish qimmat;
    // ular keyingi muhim hodisa bilan birga saqlanadi (yo'qolsa ham zarar yo'q).
    if (kind != 1) _persist();
  }

  void _maybeFlush({bool quiet = false}) {
    if (_queue.length >= (quiet ? quietBatchSize : batchSize) ||
        _clock().difference(_lastFlushAt) >= minInterval) {
      unawaited(_flush());
    }
  }

  /// Navbatni yuboradi (ilova fonga ketganda ham chaqiriladi).
  Future<void> flush() async {
    if (_sending) {
      // Yuborish ketayotganda ilova fonga ketsa, shu orada kelgan hodisalar
      // ("fonga ketdi" ham) keyingi ochilishni kutib qolmasin.
      _flushAgain = true;
      return;
    }
    await _flush();
  }

  Future<void> _flush() async {
    if (isCurrent?.call() == false || _sending || _queue.isEmpty) return;
    _sending = true;
    var delivered = false;
    final batch = _queue.take(sendLimit).toList();
    try {
      await _send(batch);
      _queue.removeRange(0, batch.length.clamp(0, _queue.length));
      _lastFlushAt = _clock();
      _persist();
      delivered = true;
    } on Object {
      // Oflayn/eski backend — navbatda qoladi, keyingi safar.
      _lastFlushAt = _clock();
    } finally {
      _sending = false;
    }
    final again = _flushAgain;
    _flushAgain = false;
    if (again && delivered) await _flush();
  }

  void _persist() {
    if (isCurrent?.call() == false) return;
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      if (_queue.isEmpty) {
        unawaited(prefs.remove(_prefsKey));
      } else {
        unawaited(prefs.setString(_prefsKey, jsonEncode(_queue)));
      }
    } on Object {
      // Prefs yozilmasa ham asosiy oqim ishlayveradi.
    }
  }

  void _restore() {
    _queue.addAll(_saved(_prefsKey));
    if (owner != _guestOwner) _adoptGuestQueue();
    while (_queue.length > maxQueue + maxImpressions + maxActivity) {
      _queue.removeAt(0);
    }
  }

  List<Map<String, Object?>> _saved(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map) Map<String, Object?>.from(item),
      ];
    } on Object {
      unawaited(_prefs?.remove(key));
      return const [];
    }
  }

  /// Ilova ochilib, saqlangan sessiya tekshirilguncha (va kirishdan oldin)
  /// hodisalar mehmon navbatiga tushadi. Kirgan foydalanuvchida u navbat
  /// boshqa yuborilmasdi — `session_start` har ochilishda yo'qolardi.
  void _adoptGuestQueue() {
    final key = _keyOf(_guestOwner);
    final guest = _saved(key);
    if (guest.isEmpty) return;
    final oldest = _clock().toUtc().subtract(_guestEventsAge);
    _queue.addAll(
      guest.where((event) {
        final at = DateTime.tryParse('${event['at']}');
        return at != null && !at.isBefore(oldest);
      }),
    );
    unawaited(_prefs?.remove(key));
    _persist();
  }
}
