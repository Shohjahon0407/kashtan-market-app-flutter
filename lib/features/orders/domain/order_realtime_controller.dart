import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/network/connectivity_controller.dart';
import '../../../core/network/jwt_expiry.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/store_scope/store_type.dart';
import '../../notifications/domain/notifications_controller.dart';
import 'order_live_controller.dart';
import 'order_socket_connector_io.dart'
    if (dart.library.js_interop) 'order_socket_connector_web.dart'
    as socket_transport;
import 'orders_controller.dart';

typedef OrderSocketConnector =
    WebSocketChannel Function(Uri uri, Map<String, dynamic> headers);

final orderSocketConnectorProvider = Provider<OrderSocketConnector>(
  (ref) => socket_transport.connectOrderSocket,
);

enum OrderSocketStatus { connecting, connected, reconnecting, disconnected }

class OrderRealtimeState {
  const OrderRealtimeState({
    this.status = OrderSocketStatus.connecting,
    this.revision = 0,
    this.locationRevision = 0,
    this.lastOrderId,
    this.lastEventType,
    this.lastMessageAt,
  });

  final OrderSocketStatus status;

  /// Buyurtma HOLATI hodisalari (accept/on_way/delivered/...) sanog'i —
  /// detail/tracking shuni kuzatib REST bilan reconcile qiladi.
  final int revision;

  /// Kuryer lokatsiyasi hodisalari sanog'i — REST'ga tegmaydi, faqat
  /// `orderLiveProvider` orqali xaritaga boradi.
  final int locationRevision;
  final String? lastOrderId;
  final String? lastEventType;
  final DateTime? lastMessageAt;

  bool get isConnected => status == OrderSocketStatus.connected;

  OrderRealtimeState copyWith({
    OrderSocketStatus? status,
    int? revision,
    int? locationRevision,
    String? lastOrderId,
    String? lastEventType,
    DateTime? lastMessageAt,
  }) => OrderRealtimeState(
    status: status ?? this.status,
    revision: revision ?? this.revision,
    locationRevision: locationRevision ?? this.locationRevision,
    lastOrderId: lastOrderId ?? this.lastOrderId,
    lastEventType: lastEventType ?? this.lastEventType,
    lastMessageAt: lastMessageAt ?? this.lastMessageAt,
  );
}

/// WS hodisa turi kuryer lokatsiyasimi.
bool isCourierLocationEvent(String? type) =>
    type == 'user.order_courier_location';

/// Saqlangan bildirishnoma yaratildi. Buyurtma holati o'zgarishida backend
/// bu hodisani `order_updated` bilan BIRGA yuboradi — shuning uchun u faqat
/// bildirishnomalarni yangilaydi, ro'yxat/tracking'ni ikkinchi marta emas.
bool isNotificationCreatedEvent(String? type) =>
    type == 'user.notification_created';

final orderRealtimeProvider =
    NotifierProvider.autoDispose<OrderRealtimeController, OrderRealtimeState>(
      OrderRealtimeController.new,
    );

class OrderRealtimeController extends Notifier<OrderRealtimeState> {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _heartbeat;
  Timer? _watchdog;
  Timer? _reconnect;
  Timer? _restFallback;
  Timer? _coalescedRefresh;
  var _pendingLists = false;
  var _pendingNotifications = false;
  DateTime? _lastReconcileAt;
  var _attempt = 0;

  /// Oxirgi `connection.ready` vaqti. Ulanish shundan keyin tez uzilsa
  /// (router WebSocket'ni o'ldiradi, captive Wi-Fi) urinishlar soni
  /// tiklanmaydi — aks holda har 1 s'da qayta ulanib, har safar hamma
  /// ro'yxatlar qayta yuklanardi.
  DateTime? _readyAt;
  static const stableConnection = Duration(seconds: 30);
  var _disposed = false;
  var _connecting = false;
  var _paused = false;
  var _connectionGeneration = 0;
  DateTime? _lastServerMessageAt;
  final _random = Random();

  /// Testlar uchun: `pause()` dan keyin hech qanday timer qolmaganini va
  /// `resume()` ularni qayta tiklaganini tekshirish.
  @visibleForTesting
  bool get hasScheduledWork =>
      (_heartbeat?.isActive ?? false) ||
      (_watchdog?.isActive ?? false) ||
      (_restFallback?.isActive ?? false) ||
      (_coalescedRefresh?.isActive ?? false) ||
      (_reconnect?.isActive ?? false);

  @visibleForTesting
  bool get isPaused => _paused;

  /// Bir hodisalar to'lqinidagi (status + bildirishnoma + FCM) ro'yxat va
  /// bildirishnoma yangilanishlari shu oyna ichida BITTA so'rovga yig'iladi.
  @visibleForTesting
  static const coalesceWindow = Duration(milliseconds: 750);

  /// REST fallback davri.
  static const restFallbackInterval = Duration(seconds: 30);

  /// Socket sog'lom bo'lsa ham shuncha vaqtda bir marta REST bilan
  /// solishtiriladi (yo'qolgan hodisalarga qarshi xavfsizlik to'ri).
  static const healthySocketReconcileInterval = Duration(minutes: 5);

  /// Socket sog'lom hisoblanishi uchun oxirgi server xabaridan o'tgan vaqt
  /// (heartbeat 20 s, pong shunga javob beradi).
  static const healthySocketSilence = Duration(seconds: 60);

  /// Ketma-ket reconcile'lar (resume + `connection.ready`) birlashadi.
  static const reconcileDedupWindow = Duration(seconds: 2);

  @override
  OrderRealtimeState build() {
    listenForConnectionRecovery(ref, _onConnectionRecovered);
    ref.onDispose(_dispose);
    scheduleMicrotask(_connect);
    _startRestFallback();
    return const OrderRealtimeState();
  }

  /// Socket uzilib turganda ro'yxatlar 30 soniyada bir REST orqali
  /// yangilanadi. Socket ulangan va jonli bo'lsa (pong kelib turibdi) bu
  /// takt o'tkazib yuboriladi — faqat har 5 daqiqada bir xavfsizlik uchun
  /// solishtiriladi. Fonda (`pause`) to'xtaydi, `resume` qayta yoqadi.
  void _startRestFallback() {
    _restFallback ??= Timer.periodic(
      restFallbackInterval,
      (_) => _onRestFallbackTick(),
    );
  }

  void _onRestFallbackTick() {
    if (_disposed) return;
    final now = DateTime.now();
    final lastMessage = _lastServerMessageAt;
    final socketHealthy =
        state.isConnected &&
        lastMessage != null &&
        now.difference(lastMessage) < healthySocketSilence;
    final lastReconcile = _lastReconcileAt;
    if (socketHealthy &&
        lastReconcile != null &&
        now.difference(lastReconcile) < healthySocketReconcileInterval) {
      return;
    }
    _reconcileRestState();
  }

  /// Ro'yxat/bildirishnoma yangilanishini [coalesceWindow] ichida yig'adi.
  void _scheduleRefresh({bool lists = false, bool notifications = false}) {
    if (_disposed) return;
    _pendingLists = _pendingLists || lists;
    _pendingNotifications = _pendingNotifications || notifications;
    _coalescedRefresh ??= Timer(coalesceWindow, _flushScheduledRefresh);
  }

  void _flushScheduledRefresh() {
    _coalescedRefresh = null;
    if (_disposed) return;
    final lists = _pendingLists;
    final notifications = _pendingNotifications;
    _pendingLists = false;
    _pendingNotifications = false;
    if (lists) _refreshLists();
    if (notifications) refreshCustomerNotifications(ref);
  }

  Future<void> _connect() async {
    if (_disposed || _paused || _connecting || _channel != null) return;
    if (_isOffline()) {
      // Oflaynda socket ochishga urinish besamar — keyingi rejalashtirilgan
      // urinishda (yoki online qaytganda) qayta ko'riladi.
      _scheduleReconnect();
      return;
    }
    _connecting = true;
    final generation = ++_connectionGeneration;
    _reconnect?.cancel();
    _reconnect = null;
    state = OrderRealtimeState(
      status: _attempt == 0
          ? OrderSocketStatus.connecting
          : OrderSocketStatus.reconnecting,
      revision: state.revision,
      lastOrderId: state.lastOrderId,
      lastEventType: state.lastEventType,
      lastMessageAt: state.lastMessageAt,
    );
    String? token;
    try {
      token = await _socketAccessToken();
    } on Object {
      // Refresh server/offline xatosi auth expiry emas. Mavjud sessiyani
      // saqlab, backoff bilan qayta ulanamiz.
      _scheduleReconnect();
      if (generation == _connectionGeneration) _connecting = false;
      return;
    }
    if (_disposed || generation != _connectionGeneration) return;
    if (token == null || token.isEmpty) {
      _scheduleReconnect();
      _connecting = false;
      return;
    }
    try {
      final channel = ref.read(orderSocketConnectorProvider)(
        AppConfig.orderSocketUri,
        {'Authorization': 'Bearer $token'},
      );
      if (_disposed || generation != _connectionGeneration) {
        await channel.sink.close();
        return;
      }
      _lastServerMessageAt = DateTime.now();
      _channel = channel;
      _subscription = channel.stream.listen(
        _onMessage,
        onError: (_) => _onDisconnected(),
        onDone: _onDisconnected,
        cancelOnError: true,
      );
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(
        const Duration(seconds: 20),
        (_) => _channel?.sink.add(jsonEncode({'type': 'ping'})),
      );
      _watchdog?.cancel();
      _watchdog = Timer.periodic(const Duration(seconds: 10), (_) {
        final last = _lastServerMessageAt;
        if (last != null && DateTime.now().difference(last).inSeconds > 55) {
          _forceReconnect();
        }
      });
    } on Object {
      _onDisconnected();
    } finally {
      if (generation == _connectionGeneration) _connecting = false;
    }
  }

  void _onMessage(dynamic raw) {
    if (_disposed) return;
    Map<String, dynamic>? event;
    try {
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is Map<String, dynamic>) event = decoded;
    } on FormatException {
      return;
    }
    if (event == null) return;
    final type = event['type']?.toString();
    _lastServerMessageAt = DateTime.now();
    if (type == 'connection.ready') {
      _readyAt = DateTime.now();
      state = state.copyWith(
        status: OrderSocketStatus.connected,
        lastEventType: type,
        lastMessageAt: _lastServerMessageAt,
      );
      // WebSocket faqat tezkor signal. Har yangi/recovered connectionda REST
      // source of truth bilan darhol reconcile qilamiz; shu bilan socket uzilib
      // turganda o'tkazib yuborilgan accept/location/notification tiklanadi.
      _reconcileRestState();
      return;
    }
    if (type == 'pong') {
      state = state.copyWith(
        status: OrderSocketStatus.connected,
        lastEventType: type,
        lastMessageAt: _lastServerMessageAt,
      );
      return;
    }
    if (isNotificationCreatedEvent(type)) {
      // Faqat bildirishnomalar. Ro'yxat/detail/tracking juft `order_updated`
      // hodisasidan yangilanadi; `revision`/`lastOrderId` ga tegilmaydi —
      // aks holda tracking `select`i almashib, ortiqcha GET ketardi.
      state = state.copyWith(
        status: OrderSocketStatus.connected,
        lastEventType: type,
        lastMessageAt: _lastServerMessageAt,
      );
      _scheduleRefresh(notifications: true);
      return;
    }
    final orderId = event['order_id']?.toString();
    final hasOrder = orderId != null && orderId.isNotEmpty;
    if (isCourierLocationEvent(type)) {
      // Lokatsiya 5 soniyada bir keladi — REST'ga tegilMAYDI (ilgari har
      // nuqtada detail + barcha ro'yxatlar qayta so'ralardi). Payload
      // to'g'ridan-to'g'ri ochiq buyurtmaning jonli holatiga qo'llanadi.
      if (hasOrder) _applyLive(orderId, event, location: true);
      // `lastOrderId` faqat HOLAT hodisasida almashadi: ikki faol buyurtmada
      // boshqa kuryerning lokatsiyasi tracking `select`ini (revision ↔ 0)
      // almashtirib, har 5 soniyada keraksiz GET /tracking yuborardi.
      state = state.copyWith(
        status: OrderSocketStatus.connected,
        locationRevision: state.locationRevision + 1,
        lastEventType: type,
        lastMessageAt: _lastServerMessageAt,
      );
      return;
    }
    // Holat hodisasi: avval payload darhol qo'llanadi (kechikishsiz UI),
    // keyin REST source of truth bilan reconcile.
    if (hasOrder) {
      _applyLive(orderId, event, location: false);
      ref.invalidate(orderDetailProvider(orderId));
    }
    state = OrderRealtimeState(
      status: OrderSocketStatus.connected,
      revision: state.revision + 1,
      locationRevision: state.locationRevision,
      lastOrderId: orderId,
      lastEventType: type,
      lastMessageAt: _lastServerMessageAt,
    );
    // Ochiq buyurtma detali darhol (yuqorida); ro'yxatlar va bildirishnomalar
    // esa hodisalar to'lqini tugagach bitta so'rov bilan.
    _scheduleRefresh(
      lists: true,
      notifications: type != 'order_courier_viewed',
    );
  }

  void _applyLive(
    String orderId,
    Map<String, dynamic> event, {
    required bool location,
  }) {
    // Faqat ochiq (kuzatilayotgan) buyurtma — aks holda autoDispose provider
    // bekorga yaratilib darhol o'chirilardi.
    if (!ref.exists(orderLiveProvider(orderId))) return;
    final live = ref.read(orderLiveProvider(orderId).notifier);
    if (location) {
      live.applyLocation(event);
    } else {
      live.applyLifecycle(event, language: _language());
    }
  }

  String _language() {
    try {
      return ref.read(apiLangProvider);
    } on Object {
      return 'uz';
    }
  }

  void _onDisconnected() {
    if (_disposed) return;
    _heartbeat?.cancel();
    _heartbeat = null;
    _watchdog?.cancel();
    _watchdog = null;
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    state = state.copyWith(status: OrderSocketStatus.disconnected);
    final readyAt = _readyAt;
    _readyAt = null;
    if (readyAt != null &&
        DateTime.now().difference(readyAt) >= stableConnection) {
      _attempt = 0;
    }
    // Qayta ulanish (`connection.ready`) baribir to'liq reconcile qiladi;
    // tez qayta ulansa ikkalasi bitta so'rovga birlashadi.
    _scheduleRefresh(lists: true);
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_disposed || _paused || _reconnect?.isActive == true) return;
    _attempt++;
    final seconds = switch (_attempt) {
      <= 1 => 1,
      2 => 2,
      3 => 4,
      4 => 8,
      _ => 30,
    };
    final jitter = _attempt <= 1
        ? Duration.zero
        : Duration(milliseconds: _random.nextInt(500));
    _reconnect = Timer(Duration(seconds: seconds) + jitter, _connect);
  }

  /// Ilova foregroundga qaytganda socketni tekshiradi va REST source of
  /// truth bilan darhol reconcile qiladi. `pause()` dan keyin REST fallback,
  /// socket va heartbeat/watchdog'ni qayta tiklaydi. Idempotent.
  /// Faqat [pause] qilingan (ilova fonda bo'lgan) bo'lsa [resume]. Tizim
  /// oynasidan (ruxsat, GPS) qaytishda buyurtmalar qayta yuklanmaydi.
  void resumeIfPaused() {
    if (_paused) resume();
  }

  void resume() {
    if (_disposed) return;
    _paused = false;
    _startRestFallback();
    _reconcileRestState();
    if (_channel == null) {
      _reconnect?.cancel();
      _reconnect = null;
      scheduleMicrotask(_connect);
    } else {
      _channel?.sink.add(jsonEncode({'type': 'ping'}));
    }
  }

  /// Ilova fonga tushganda (paused/hidden): heartbeat, watchdog va REST
  /// fallback to'xtaydi, socket yopiladi, qayta ulanish rejalashtirilMAYDI —
  /// fonda batareya/radio behuda ketmasin. `resume()` teskarisi. Idempotent.
  void pause() {
    if (_disposed || _paused) return;
    _paused = true;
    // Token kutayotgan uchayotgan _connect natijasi e'tiborsiz qoladi.
    _connectionGeneration++;
    _connecting = false;
    _reconnect?.cancel();
    _reconnect = null;
    _restFallback?.cancel();
    _restFallback = null;
    _coalescedRefresh?.cancel();
    _coalescedRefresh = null;
    _pendingLists = false;
    _pendingNotifications = false;
    _heartbeat?.cancel();
    _heartbeat = null;
    _watchdog?.cancel();
    _watchdog = null;
    // Avval subscription bekor qilinadi — sink.close() onDone orqali
    // _onDisconnected/_scheduleReconnect'ni uyg'otmasin.
    _subscription?.cancel();
    _subscription = null;
    final channel = _channel;
    _channel = null;
    channel?.sink.close();
    state = state.copyWith(status: OrderSocketStatus.disconnected);
  }

  /// Internet qaytdi. Fonda bo'lsak hech narsa qilmaymiz — foregroundga
  /// qaytganda `resume()` o'zi tiklaydi.
  void _onConnectionRecovered() {
    if (_paused) return;
    // Socket tirik va xabarlar kelib turibdi: bitta sekin REST so'rov
    // "tarmoq qaytdi" deb hamma narsani qayta yuklatmasin.
    final last = _lastServerMessageAt;
    if (state.isConnected &&
        last != null &&
        DateTime.now().difference(last) < healthySocketSilence) {
      return;
    }
    resume();
  }

  void _forceReconnect() {
    if (_disposed) return;
    _channel?.sink.close();
    _onDisconnected();
  }

  void _refreshLists() {
    if (_disposed) return;
    for (final storeType in StoreType.values) {
      for (final query in orderQueriesAffectedBy(storeType)) {
        ref.invalidate(ordersControllerProvider(query));
      }
    }
  }

  bool _isOffline() {
    try {
      return ref.read(isOfflineProvider);
    } on Object {
      return false; // holat o'qilmasa — online deb davom etamiz
    }
  }

  void _reconcileRestState() {
    if (_disposed) return;
    // OFLAYN: har 30 soniyada barcha buyurtma so'rovlarini otish — batareya va
    // radioni behuda yeyish. Internet qaytganda ConnectivityController'ning
    // reconnect oqimi baribir yangilanish beradi.
    if (_isOffline()) return;
    // resume() darhol reconcile qiladi, qayta ochilgan socket'ning
    // `connection.ready`si esa bir zumdan keyin yana — ikkinchisi ortiqcha.
    final now = DateTime.now();
    final last = _lastReconcileAt;
    if (last != null && now.difference(last) < reconcileDedupWindow) return;
    _lastReconcileAt = now;
    // To'liq reconcile kutilayotgan yig'ma yangilanishni ham qamraydi.
    _coalescedRefresh?.cancel();
    _coalescedRefresh = null;
    _pendingLists = false;
    _pendingNotifications = false;
    _refreshLists();
    ref.invalidate(orderDetailProvider);
    ref.invalidate(orderTrackingControllerProvider);
    refreshCustomerNotifications(ref);
  }

  /// Qayta ulanishda token faqat shu muddatdan kam qolgan bo'lsa yangilanadi.
  static const socketTokenMinValidity = Duration(seconds: 60);

  Future<String?> _socketAccessToken() async {
    final store = ref.read(tokenStoreProvider);
    var access = await store.readAccess();
    // Birinchi urinishda saqlangan token ishlatiladi — FAQAT muddati aniq
    // o'tmagan bo'lsa. Ilova soatlab fonda turib qaytganda eskirgan JWT bilan
    // ulanish rad etilib, backoff kutilgach qayta ulanardi (jonli holat bir
    // necha soniya kechikardi). JWT bo'lmagan qiymat (testlar) o'zgarishsiz.
    final knownExpired =
        jwtExpiry(access) != null &&
        !jwtValidFor(access, socketTokenMinValidity);
    if (_attempt == 0 && !knownExpired) return access;
    // Ilgari HAR qayta ulanish urinishi refresh POST qilardi (uzilish
    // paytida har mijozdan 30 s'da bir). Amal qilayotgan token bilan
    // to'g'ridan-to'g'ri ulanamiz.
    if (jwtValidFor(access, socketTokenMinValidity)) return access;

    // A socket 401 cannot pass through Dio's AuthInterceptor. On reconnect we
    // therefore refresh access explicitly, but keep the old token on a mere
    // offline/transport failure; the normal REST reconciliation decides
    // whether the session is actually expired.
    final refreshToken = await store.readRefresh();
    if (refreshToken == null || refreshToken.isEmpty) return access;
    final refreshed = await ref
        .read(tokenRefreshClientProvider)
        .refresh(refreshToken);
    if (refreshed == null || refreshed.isEmpty) {
      await ref.read(onSessionExpiredProvider)();
      return null;
    }
    await store.saveAccess(refreshed);
    access = refreshed;
    return access;
  }

  void _dispose() {
    _disposed = true;
    _connectionGeneration++;
    _connecting = false;
    _heartbeat?.cancel();
    _watchdog?.cancel();
    _reconnect?.cancel();
    _restFallback?.cancel();
    _coalescedRefresh?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
  }
}
