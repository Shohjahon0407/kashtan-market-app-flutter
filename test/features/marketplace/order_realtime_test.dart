import 'dart:async';
import 'dart:convert';

import 'package:beshkashtan_customer/core/network/api_client.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/features/notifications/domain/notifications_controller.dart';
import 'package:beshkashtan_customer/features/orders/domain/order_realtime_controller.dart';
import 'package:beshkashtan_customer/features/orders/domain/order_socket_connector_web.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _MockChannel extends Mock implements WebSocketChannel {}

class _FakeRefreshClient extends Fake implements TokenRefreshClient {
  final calls = <String>[];

  @override
  Future<String?> refresh(String refreshToken) async {
    calls.add(refreshToken);
    return 'fresh-access';
  }
}

/// Imzosiz test JWT'si: faqat `exp` o'qiladi.
String _jwt(DateTime expiresAt) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final exp = expiresAt.millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'none'})}.${part({'exp': exp})}.sig';
}

class _MockSink extends Mock implements WebSocketSink {}

class _CountingUnread extends NotificationUnreadCountController {
  int refreshes = 0;

  @override
  Future<int> build() async => 0;

  @override
  Future<void> refresh() async => refreshes++;
}

class _DelayedTokenStore implements TokenStore {
  final access = Completer<String?>();
  int accessReads = 0;

  @override
  Future<String?> readAccess() {
    accessReads++;
    return access.future;
  }

  @override
  Future<String?> readRefresh() async => 'refresh';

  @override
  Future<void> save({required String access, required String refresh}) async {}

  @override
  Future<void> saveAccess(String access) async {}

  @override
  Future<void> clear() async {}
}

({_MockChannel channel, _MockSink sink, StreamController<dynamic> stream})
socket() {
  final channel = _MockChannel();
  final sink = _MockSink();
  // Returned to the test; every caller registers its close in addTearDown.
  // ignore: close_sinks
  final stream = StreamController<dynamic>();
  when(() => channel.stream).thenAnswer((_) => stream.stream);
  when(() => channel.sink).thenReturn(sink);
  when(() => sink.close(any(), any())).thenAnswer((_) async {});
  when(() => sink.close()).thenAnswer((_) async {});
  return (channel: channel, sink: sink, stream: stream);
}

void main() {
  test('web socket JWTni query fallbackga xavfsiz ko‘chiradi', () {
    final uri = webSocketUriWithBearer(
      Uri.parse('wss://api.beshkashtan.uz/ws/user/orders/?lang=uz'),
      {'Authorization': 'Bearer jwt-access'},
    );

    expect(uri.queryParameters['lang'], 'uz');
    expect(uri.queryParameters['token'], 'jwt-access');
  });

  test(
    'birinchi ulanishda muddati o‘tgan JWT avval yangilanadi (rad + backoff emas)',
    () async {
      final fake = socket();
      final refresher = _FakeRefreshClient();
      final tokens = InMemoryTokenStore(
        access: _jwt(DateTime.now().subtract(const Duration(hours: 3))),
        refresh: 'refresh-token',
      );
      Map<String, dynamic>? headers;
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(tokens),
          tokenRefreshClientProvider.overrideWithValue(refresher),
          orderSocketConnectorProvider.overrideWithValue((uri, value) {
            headers = value;
            return fake.channel;
          }),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await fake.stream.close();
      });
      final subscription = container.listen(orderRealtimeProvider, (_, _) {});
      addTearDown(subscription.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(refresher.calls, ['refresh-token']);
      expect(headers?['Authorization'], 'Bearer fresh-access');
      expect(await tokens.readAccess(), 'fresh-access');
    },
  );

  test(
    'birinchi ulanishda amal qilayotgan JWT bilan refresh qilinmaydi',
    () async {
      final fake = socket();
      final refresher = _FakeRefreshClient();
      final valid = _jwt(DateTime.now().add(const Duration(hours: 1)));
      Map<String, dynamic>? headers;
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(
            InMemoryTokenStore(access: valid, refresh: 'refresh-token'),
          ),
          tokenRefreshClientProvider.overrideWithValue(refresher),
          orderSocketConnectorProvider.overrideWithValue((uri, value) {
            headers = value;
            return fake.channel;
          }),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await fake.stream.close();
      });
      final subscription = container.listen(orderRealtimeProvider, (_, _) {});
      addTearDown(subscription.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(refresher.calls, isEmpty);
      expect(headers?['Authorization'], 'Bearer $valid');
    },
  );

  test('JWT header, lifecycle event va revision ishlaydi', () async {
    final fake = socket();
    Map<String, dynamic>? headers;
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          InMemoryTokenStore(access: 'jwt-access'),
        ),
        orderSocketConnectorProvider.overrideWithValue((uri, value) {
          headers = value;
          return fake.channel;
        }),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await fake.stream.close();
    });
    final subscription = container.listen(orderRealtimeProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);

    fake.stream.add('{"type":"connection.ready","user_id":"u-1"}');
    await Future<void>.delayed(Duration.zero);
    expect(headers?['Authorization'], 'Bearer jwt-access');
    expect(
      container.read(orderRealtimeProvider).status,
      OrderSocketStatus.connected,
    );

    fake.stream.add(
      '{"type":"order_accepted","order_id":"order-1",'
      '"status":"accepted"}',
    );
    await Future<void>.delayed(Duration.zero);
    final state = container.read(orderRealtimeProvider);
    expect(state.revision, 1);
    expect(state.lastOrderId, 'order-1');

    // Lokatsiya hodisasi holat revision'iga tegmaydi (REST qayta
    // so'ralmaydi) — faqat locationRevision oshadi.
    fake.stream.add(
      '{"type":"user.order_courier_location","order_id":"order-1",'
      '"status":"out_for_delivery","location":{"latitude":"41.3",'
      '"longitude":"69.5","client_sequence":1}}',
    );
    await Future<void>.delayed(Duration.zero);
    final after = container.read(orderRealtimeProvider);
    expect(after.revision, 1);
    expect(after.locationRevision, 1);
    expect(after.lastEventType, 'user.order_courier_location');
  });

  test(
    'status + notification_created to‘lqini bitta yangilanishga yig‘iladi',
    () async {
      final fake = socket();
      final unread = _CountingUnread();
      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(
            InMemoryTokenStore(access: 'jwt-access'),
          ),
          orderSocketConnectorProvider.overrideWithValue(
            (_, _) => fake.channel,
          ),
          notificationUnreadCountProvider.overrideWith(() => unread),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await fake.stream.close();
      });
      final subscription = container.listen(orderRealtimeProvider, (_, _) {});
      addTearDown(subscription.close);
      await Future<void>.delayed(Duration.zero);

      fake.stream.add('{"type":"connection.ready","user_id":"u-1"}');
      await Future<void>.delayed(Duration.zero);
      expect(unread.refreshes, 1, reason: 'connection.ready reconcile');

      fake.stream.add(
        '{"type":"order_accepted","order_id":"order-1","status":"accepted"}',
      );
      fake.stream.add(
        '{"type":"user.notification_created","notification_id":"n-1",'
        '"related_order_id":"order-1"}',
      );
      await Future<void>.delayed(Duration.zero);
      expect(unread.refreshes, 1, reason: 'hali yig‘ilmoqda');

      await Future<void>.delayed(
        OrderRealtimeController.coalesceWindow +
            const Duration(milliseconds: 100),
      );
      expect(unread.refreshes, 2, reason: 'bitta yig‘ma yangilanish');

      final state = container.read(orderRealtimeProvider);
      expect(state.revision, 1, reason: 'notification revision oshirmaydi');
      expect(state.lastOrderId, 'order-1');
      expect(state.lastEventType, 'user.notification_created');
    },
  );

  test('socket uzilganda backoff bilan qayta ulanadi', () async {
    final first = socket();
    final second = socket();
    var connections = 0;
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(
          InMemoryTokenStore(access: 'jwt-access'),
        ),
        orderSocketConnectorProvider.overrideWithValue((uri, headers) {
          connections++;
          return connections == 1 ? first.channel : second.channel;
        }),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await first.stream.close();
      await second.stream.close();
    });
    final subscription = container.listen(orderRealtimeProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(connections, 1);

    await first.stream.close();
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(connections, 2);
  });

  test('resume token await paytida ikkinchi socket ochmaydi', () async {
    final fake = socket();
    final tokens = _DelayedTokenStore();
    var connections = 0;
    final container = ProviderContainer(
      overrides: [
        tokenStoreProvider.overrideWithValue(tokens),
        orderSocketConnectorProvider.overrideWithValue((uri, headers) {
          connections++;
          return fake.channel;
        }),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await fake.stream.close();
    });
    final subscription = container.listen(orderRealtimeProvider, (_, _) {});
    addTearDown(subscription.close);

    await Future<void>.delayed(Duration.zero);
    expect(tokens.accessReads, 1);
    container.read(orderRealtimeProvider.notifier).resume();
    await Future<void>.delayed(Duration.zero);
    expect(tokens.accessReads, 1, reason: 'parallel token read boshlandi');

    tokens.access.complete('jwt-access');
    await Future<void>.delayed(Duration.zero);
    expect(connections, 1);
  });
}
