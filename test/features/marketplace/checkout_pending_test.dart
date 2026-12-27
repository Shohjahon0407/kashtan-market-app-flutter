import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/domain/checkout_controller.dart';
import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/data/orders_api.dart';
import 'package:beshkashtan_customer/features/orders/domain/orders_controller.dart';
import 'package:beshkashtan_customer/features/payments/data/payment_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCartApi extends Mock implements CartApi {}

class _MockOrdersApi extends Mock implements OrdersApi {}

class _MockPrefs extends Mock implements PrefsStore {}

const _emptyCart = CartData(
  id: 'cart-1',
  storeTypeWire: 'household',
  items: [],
  totalItems: 0,
  totalQuantity: 0,
  subtotal: '0.00',
);

final _order = OrderData.fromJson({
  'id': 'order-1',
  'order_number': 'BK-1',
  'store_type': 'household',
  'fulfillment_type': 'delivery',
  'status': 'pending',
  'status_label': 'Ko‘rib chiqilmoqda',
  'payment_method': 'payme',
  'payment_status': 'pending',
  'subtotal': '12000.00',
  'delivery_fee': '5000.00',
  'total': '17000.00',
  'items': <Map<String, dynamic>>[],
  'created_at': '2026-11-19T10:00:00Z',
});

typedef _Fixture = ({
  ProviderContainer container,
  CheckoutController controller,
  CheckoutIdempotencyStore keys,
  _MockOrdersApi orders,
});

Future<_Fixture> _fixture({PrefsStore? checkoutPrefs}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final cartApi = _MockCartApi();
  final orders = _MockOrdersApi();
  when(() => cartApi.fetch(any())).thenAnswer((_) async => _emptyCart);
  final container = ProviderContainer(
    overrides: [
      prefsStoreProvider.overrideWithValue(prefs),
      if (checkoutPrefs != null)
        checkoutIdempotencyStoreProvider.overrideWithValue(
          CheckoutIdempotencyStore(checkoutPrefs),
        ),
      cartApiProvider.overrideWithValue(cartApi),
      ordersApiProvider.overrideWithValue(orders),
    ],
  );
  addTearDown(container.dispose);
  final provider = checkoutControllerProvider(StoreType.household);
  final subscription = container.listen(provider, (_, _) {});
  addTearDown(subscription.close);
  return (
    container: container,
    controller: container.read(provider.notifier),
    keys: container.read(checkoutIdempotencyStoreProvider),
    orders: orders,
  );
}

void _stubCreate(
  _MockOrdersApi orders,
  Object /* OrderData | ApiFailure */ result,
) {
  when(
    () => orders.create(
      storeType: any(named: 'storeType'),
      fulfillmentType: any(named: 'fulfillmentType'),
      paymentMethod: any(named: 'paymentMethod'),
      addressId: any(named: 'addressId'),
      pickupBranchId: any(named: 'pickupBranchId'),
      note: any(named: 'note'),
      recipientName: any(named: 'recipientName'),
      recipientPhone: any(named: 'recipientPhone'),
      idempotencyKey: any(named: 'idempotencyKey'),
      expectedCartRevision: any(named: 'expectedCartRevision'),
    ),
  ).thenAnswer((_) async {
    if (result is OrderData) return result;
    throw result as ApiFailure;
  });
}

void main() {
  test('a failed write cannot be retried from the preferences cache', () async {
    final prefs = _MockPrefs();
    String? cached;
    when(() => prefs.getString(any())).thenAnswer((_) => cached);
    when(() => prefs.setString(any(), any())).thenAnswer((call) async {
      cached = call.positionalArguments[1] as String;
      throw StateError('write failed');
    });
    when(() => prefs.remove(any())).thenAnswer((_) async {
      cached = null;
    });
    final f = await _fixture(checkoutPrefs: prefs);
    for (var i = 0; i < 2; i++) {
      await expectLater(
        f.controller.submit(
          fulfillmentType: FulfillmentType.delivery,
          paymentMethod: PaymentMethod.cash,
          addressId: 'home',
        ),
        throwsA(isA<UnknownFailure>()),
      );
      expect(f.keys.pending(StoreType.household), isNull);
    }
    verifyNever(() => f.orders.byCheckoutKey(any()));
  });

  test('a failed cleanup after rejection does not lock checkout', () async {
    final prefs = _MockPrefs();
    when(() => prefs.getString(any())).thenReturn(null);
    when(() => prefs.setString(any(), any())).thenAnswer((_) async {});
    when(() => prefs.remove(any())).thenThrow(StateError('remove failed'));
    final f = await _fixture(checkoutPrefs: prefs);
    _stubCreate(f.orders, const ForbiddenFailure());
    await expectLater(
      f.controller.submit(
        fulfillmentType: FulfillmentType.delivery,
        paymentMethod: PaymentMethod.cash,
        addressId: 'home',
      ),
      throwsA(isA<ForbiddenFailure>()),
    );
    expect(
      f.container
          .read(checkoutControllerProvider(StoreType.household))
          .isSubmitting,
      isFalse,
    );
  });

  test('incomplete checkout cannot be persisted', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CheckoutIdempotencyStore(await PrefsStore.load());
    await expectLater(
      store.prepare(StoreType.household, {'note': '', 'revision': 1}),
      throwsA(isA<UnknownFailure>()),
    );
    expect(store.isDamaged(StoreType.household), isFalse);
    expect(store.pending(StoreType.household), isNull);
  });

  test('invalid pending field types require review instead of replay', () async {
    SharedPreferences.setMockInitialValues({
      'checkout.pending.v1.test.household':
          '{"key":"key","payload":{"fulfillment":"delivery","payment":"payme","note":"","revision":"oops"}}',
    });
    final store = CheckoutIdempotencyStore(await PrefsStore.load());
    expect(store.isDamaged(StoreType.household), isTrue);
    expect(store.pending(StoreType.household), isNull);
  });

  test(
    'a denied status lookup must not discard an uncertain order key',
    () async {
      final f = await _fixture();
      _stubCreate(f.orders, const NetworkFailure());
      await expectLater(
        f.controller.submit(
          fulfillmentType: FulfillmentType.delivery,
          paymentMethod: PaymentMethod.cash,
          addressId: 'home',
        ),
        throwsA(isA<NetworkFailure>()),
      );
      final pending = f.keys.pending(StoreType.household)!;
      when(
        () => f.orders.byCheckoutKey(any()),
      ).thenThrow(const ForbiddenFailure());
      await expectLater(
        f.controller.retryPending(),
        throwsA(isA<ForbiddenFailure>()),
      );
      expect(f.keys.pending(StoreType.household), pending);
    },
  );

  test(
    'unreadable intent cannot be overwritten by another submission',
    () async {
      SharedPreferences.setMockInitialValues({
        'checkout.pending.v1.test.household': '{',
      });
      final store = CheckoutIdempotencyStore(await PrefsStore.load());
      expect(store.isDamaged(StoreType.household), isTrue);
      await expectLater(
        store.prepare(StoreType.household, {}),
        throwsA(isA<UnknownFailure>()),
      );
      await store.acknowledge(StoreType.household);
      expect(store.isDamaged(StoreType.household), isFalse);
    },
  );
  setUpAll(() => registerFallbackValue(FulfillmentType.delivery));

  for (final failure in <ApiFailure>[
    const NotFoundFailure('address'),
    const ForbiddenFailure(),
  ]) {
    test('${failure.runtimeType} on create clears the pending key', () async {
      final f = await _fixture();
      when(() => f.orders.byCheckoutKey(any())).thenAnswer((_) async => null);
      _stubCreate(f.orders, failure);
      await expectLater(
        f.controller.submit(
          fulfillmentType: FulfillmentType.delivery,
          paymentMethod: PaymentMethod.cash,
          addressId: 'deleted-address',
        ),
        throwsA(same(failure)),
      );
      expect(
        f.keys.pending(StoreType.household),
        isNull,
        reason: 'aks holda har bosishda shu 404 payload qayta ketardi',
      );
    });
  }

  test('network failure keeps the key for an exact retry', () async {
    final f = await _fixture();
    _stubCreate(f.orders, const NetworkFailure());
    await expectLater(
      f.controller.submit(
        fulfillmentType: FulfillmentType.delivery,
        paymentMethod: PaymentMethod.cash,
        addressId: 'home',
        note: 'eshik oldida',
      ),
      throwsA(isA<NetworkFailure>()),
    );
    expect(f.keys.pending(StoreType.household), isNotNull);
    expect(
      f.controller.pendingMatches(
        fulfillmentType: FulfillmentType.delivery,
        paymentMethod: PaymentMethod.cash,
        addressId: 'home',
        note: 'eshik oldida',
      ),
      isTrue,
    );
    expect(
      f.controller.pendingMatches(
        fulfillmentType: FulfillmentType.delivery,
        paymentMethod: PaymentMethod.cash,
        addressId: 'work',
        note: 'eshik oldida',
      ),
      isFalse,
      reason: 'manzil o‘zgardi',
    );
  });

  test(
    'changed draft: resolvePending drops an attempt the server never created',
    () async {
      final f = await _fixture();
      _stubCreate(f.orders, const NetworkFailure());
      await expectLater(
        f.controller.submit(
          fulfillmentType: FulfillmentType.delivery,
          paymentMethod: PaymentMethod.cash,
          addressId: 'home',
        ),
        throwsA(isA<NetworkFailure>()),
      );
      when(() => f.orders.byCheckoutKey(any())).thenAnswer((_) async => null);
      expect(await f.controller.resolvePending(), isNull);
      expect(f.keys.pending(StoreType.household), isNull);
    },
  );

  test(
    'changed draft: resolvePending returns an order the server made',
    () async {
      final f = await _fixture();
      _stubCreate(f.orders, const NetworkFailure());
      await expectLater(
        f.controller.submit(
          fulfillmentType: FulfillmentType.delivery,
          paymentMethod: PaymentMethod.cash,
          addressId: 'home',
        ),
        throwsA(isA<NetworkFailure>()),
      );
      when(() => f.orders.byCheckoutKey(any())).thenAnswer((_) async => _order);
      expect(await f.controller.resolvePending(), same(_order));
    },
  );

  test('retryPending keeps the Payme payment method', () async {
    final f = await _fixture();
    await f.keys.prepare(StoreType.household, {
      'fulfillment': 'delivery',
      'payment': 'payme',
      'address': 'home',
      'branch': null,
      'note': '',
      'revision': 3,
    });
    when(() => f.orders.byCheckoutKey(any())).thenAnswer((_) async => null);
    _stubCreate(f.orders, _order);
    expect(await f.controller.retryPending(), same(_order));
    verify(
      () => f.orders.create(
        storeType: 'household',
        fulfillmentType: FulfillmentType.delivery,
        paymentMethod: 'payme',
        addressId: 'home',
        pickupBranchId: null,
        note: '',
        recipientName: null,
        recipientPhone: null,
        idempotencyKey: any(named: 'idempotencyKey'),
        expectedCartRevision: 3,
      ),
    ).called(1);
  });

  test('created order seed is served once, then the API is used', () async {
    final f = await _fixture();
    when(() => f.orders.detail('order-1')).thenAnswer((_) async => _order);
    f.container.read(createdOrderSeedProvider).put(_order);
    final sub = f.container.listen(orderDetailProvider('order-1'), (_, _) {});
    addTearDown(sub.close);
    expect(
      await f.container.read(orderDetailProvider('order-1').future),
      same(_order),
    );
    verifyNever(() => f.orders.detail(any()));
    f.container.invalidate(orderDetailProvider('order-1'));
    await f.container.read(orderDetailProvider('order-1').future);
    verify(() => f.orders.detail('order-1')).called(1);
  });
}
