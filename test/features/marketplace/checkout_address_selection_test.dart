import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/connectivity_controller.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/storage/account_scope.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/cart/domain/offline_cart_queue.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_api.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/domain/addresses_controller.dart';
import 'package:beshkashtan_customer/features/checkout/domain/checkout_controller.dart';
import 'package:beshkashtan_customer/features/checkout/domain/delivery_address_selection.dart';
import 'package:beshkashtan_customer/features/checkout/domain/device_location.dart';
import 'package:beshkashtan_customer/features/checkout/domain/order_draft_controller.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/checkout_screen.dart';
import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/domain/order_live_controller.dart';
import 'package:beshkashtan_customer/features/orders/domain/orders_controller.dart';
import 'package:beshkashtan_customer/features/orders/presentation/order_detail_screen.dart';
import 'package:beshkashtan_customer/features/payments/data/payment_models.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _type = StoreType.household;
const _address = UserAddress(
  id: 'home',
  title: 'Uy',
  isDefault: true,
  latitude: 41.3,
  longitude: 69.2,
);
const _quote = DeliveryEstimate(
  available: true,
  detail: '',
  deliveryPrice: '5000',
);

class _CartApi extends Mock implements CartApi {}

class _Api extends Mock implements CheckoutApi {}

class _Queue extends Mock implements OfflineCartQueue {}

class _Submission extends CheckoutController {
  _Submission(super.type, this.onSubmit);
  final Future<OrderData?> Function() onSubmit;
  int calls = 0;
  void publish(CheckoutSubmissionState value) => state = value;
  @override
  Future<OrderData?> submit({
    String? expectedDeliveryFee,
    required FulfillmentType fulfillmentType,
    required PaymentMethod paymentMethod,
    String? addressId,
    String? pickupBranchId,
    String note = '',
    String? recipientName,
    String? recipientPhone,
  }) async {
    calls++;
    return onSubmit();
  }
}

class _Cart extends CartController {
  _Cart(super.type, this.initial, {this.afterRefresh, this.refreshFailure});
  final CartData initial;
  final CartData? afterRefresh;
  final ApiFailure? refreshFailure;
  @override
  Future<CartState> build() async => CartState(cart: initial);
  @override
  Future<void> refresh() async {
    if (refreshFailure != null) throw refreshFailure!;
    if (afterRefresh != null) state = AsyncData(CartState(cart: afterRefresh!));
  }

  void empty() =>
      state = AsyncData(CartState(cart: CartData.empty(storeType.wire)));
}

class _Tracking extends OrderTrackingController {
  _Tracking(super.id, this.order);
  final OrderData order;
  @override
  Future<OrderTrackingData> build() async => OrderTrackingData.fromJson({
    'status': order.status,
    'user_status': order.userStatus,
    'store_type': order.storeTypeWire,
    'fulfillment_type': order.fulfillmentType,
  });
}

class _Addresses extends AddressesController {
  _Addresses(this.items);
  final List<UserAddress> items;
  @override
  Future<List<UserAddress>> build() async => items;
  @override
  Future<void> refresh() async {}
}

CartData _cart({
  String amount = '17000',
  String store = 'store',
  String minimum = '20000',
  bool empty = false,
}) => CartData(
  id: 'cart',
  storeTypeWire: _type.wire,
  subtotal: amount,
  minimumDeliveryOrderAmount: minimum,
  totalItems: empty ? 0 : 1,
  totalQuantity: empty ? 0 : 1,
  items: empty
      ? const []
      : [
          CartItem(
            id: 'item',
            quantity: 1,
            subtotal: amount,
            selectedAddons: const [],
            note: '',
            product: ProductSummary.fromJson({
              'id': 'product',
              'name': 'Mahsulot',
              'price': amount,
              'unit': 'dona',
              'store': {
                'id': store,
                'name': 'Xozmak',
                'store_type': _type.wire,
              },
            }),
          ),
        ],
);

class _Fixture {
  _Fixture(this.container, this.router, this.api);
  final ProviderContainer container;
  final GoRouter router;
  final _Api api;
  OrderDraftController get draft =>
      container.read(orderDraftProvider(_type).notifier);
}

Future<_Fixture> _mount(
  WidgetTester tester, {
  CartData? cart,
  CartData? afterRefresh,
  DeliveryEstimate quote = _quote,
  Future<DeliveryEstimate> Function()? estimate,
  ApiFailure? refreshFailure,
  bool confirmed = true,
  bool pickup = false,
  List<StoreBranch> branches = const [],
  List<UserAddress> addresses = const [_address],
  String? initialLocation,
  bool settle = true,
  _Submission? submission,
  OrderData? placedOrder,
}) async {
  final fixture = cart ?? _cart();
  final api = _Api();
  final cartApi = _CartApi();
  final queue = _Queue();
  when(() => queue.flush()).thenAnswer((_) async {});
  when(() => queue.isEmpty).thenReturn(true);
  when(() => cartApi.mergeGuestCart()).thenAnswer((_) async => false);
  when(
    () => api.estimate(
      storeType: any(named: 'storeType'),
      latitude: any(named: 'latitude'),
      longitude: any(named: 'longitude'),
    ),
  ).thenAnswer((_) => estimate?.call() ?? Future.value(quote));
  when(() => api.fetchBranches(any())).thenAnswer((_) async => branches);
  final container = ProviderContainer(
    overrides: [
      prefsStoreProvider.overrideWithValue(_reliabilityPrefs),
      isOfflineProvider.overrideWithValue(false),
      offlineCartQueueProvider.overrideWithValue(queue),
      if (submission != null)
        checkoutControllerProvider(_type).overrideWith(() => submission),
      if (placedOrder != null) ...[
        orderDetailProvider(
          placedOrder.id,
        ).overrideWith((ref) async => placedOrder),
        orderTrackingControllerProvider(
          placedOrder.id,
        ).overrideWith(() => _Tracking(placedOrder.id, placedOrder)),
      ],
      accountScopeProvider.overrideWithValue('user_review'),
      apiLangProvider.overrideWithValue('uz'),
      cartApiProvider.overrideWithValue(cartApi),
      checkoutApiProvider.overrideWithValue(api),
      cartControllerProvider.overrideWith2(
        (type) => _Cart(
          type,
          fixture,
          afterRefresh: afterRefresh,
          refreshFailure: refreshFailure,
        ),
      ),
      addressesControllerProvider.overrideWith(() => _Addresses(addresses)),
      addressLocationStatusProvider.overrideWithValue(() async {
        throw StateError('Final review must not request GPS permission');
      }),
    ],
  );
  final draft = container.read(orderDraftProvider(_type).notifier);
  await container.read(cartControllerProvider(_type).future);
  await container.read(addressesControllerProvider.future);
  if (confirmed) {
    await draft.acceptAddress(
      DeliveryAddressSelection(
        address: _address,
        estimate: _quote,
        storeScope: deliveryStoreScope(fixture),
      ),
    );
  }
  if (pickup) draft.setFulfillment(FulfillmentType.pickup);
  final router = GoRouter(
    initialLocation: initialLocation ?? Routes.checkout(_type.wire),
    routes: [
      GoRoute(
        path: '${Routes.storeOrders(_type.wire)}/:orderId',
        builder: (_, state) => OrderDetailScreen(
          storeType: _type,
          orderId: state.pathParameters['orderId']!,
        ),
      ),
      GoRoute(
        path: Routes.storeCart(_type.wire),
        builder: (context, state) => Scaffold(
          body: Column(
            children: [
              Text(
                'CART:${state.uri.queryParameters['focus'] ?? ''}',
                key: const ValueKey('cart-root'),
              ),
              TextButton(
                onPressed: () => context.push(Routes.checkout(_type.wire)),
                child: const Text('Open review'),
              ),
            ],
          ),
        ),
        routes: [
          GoRoute(
            path: 'checkout',
            builder: (context, state) => const CheckoutScreen(storeType: _type),
            routes: [
              GoRoute(
                path: 'address/select',
                builder: (context, state) =>
                    const Scaffold(body: Text('LEGACY ADDRESS')),
              ),
              GoRoute(
                path: 'address/new',
                builder: (context, state) =>
                    const Scaffold(body: Text('LEGACY NEW')),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }
  return _Fixture(container, router, api);
}

late PrefsStore _reliabilityPrefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _reliabilityPrefs = await PrefsStore.load();
  });
  testWidgets(
    'successful order shows tracking stages despite cart/draft clearing before navigation',
    (tester) async {
      final order = OrderData.fromJson({
        'id': 'new-order',
        'order_number': 'TEST',
        'store_type': 'household',
        'fulfillment_type': 'delivery',
        'status': 'preparing',
        'user_status': 'preparing',
        'payment_method': 'cash_to_courier',
        'payment_status': 'pending',
        'subtotal': '17000',
        'delivery_fee': '5000',
        'total': '22000',
        'items': <Map<String, dynamic>>[],
      });
      final response = Completer<OrderData?>();
      late _Fixture f;
      late _Submission submission;
      submission = _Submission(_type, () async {
        submission.publish(const CheckoutSubmissionState(isSubmitting: true));
        (f.container.read(cartControllerProvider(_type).notifier) as _Cart)
            .empty();
        submission.publish(CheckoutSubmissionState(lastOrder: order));
        return response.future;
      });
      f = await _mount(tester, submission: submission, placedOrder: order);
      await tester.tap(find.byKey(const ValueKey('checkout-submit')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(submission.calls, 1);
      expect(f.container.read(orderDraftProvider(_type)).preparing, isFalse);
      expect(f.container.read(orderDraftProvider(_type)).estimating, isFalse);
      expect(f.container.read(orderDraftProvider(_type)).failure, isNull);
      expect(
        f.container.read(cartControllerProvider(_type)).requireValue.cart.items,
        isEmpty,
      );
      expect(
        f.container.read(checkoutControllerProvider(_type)).lastOrder?.id,
        order.id,
      );
      expect(
        find.byType(OrderDetailScreen),
        findsOneWidget,
        reason:
            'Published successful order must take priority over empty cart, without waiting for cleanup continuation',
      );
      response.complete(order);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(
        f.router.routeInformationProvider.value.uri.path,
        Routes.orderDetail(_type.wire, order.id),
      );
      expect(find.byKey(const ValueKey('order-stage-title')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('order-stage-current-accepted')),
        findsOneWidget,
      );
      f.container.read(orderLiveProvider(order.id).notifier).applyLifecycle({
        'status': 'out_for_delivery',
        'user_status': 'out_for_delivery',
      }, language: 'uz');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.byKey(const ValueKey('order-stage-current-onWay')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('cart-root')), findsNothing);
      expect(submission.calls, 1);
      expect(f.container.read(orderDraftProvider(_type)).selection, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('fresh quote (≤30 s) goes straight to submit, no re-estimate', (
    tester,
  ) async {
    final submission = _Submission(_type, () async => null);
    var estimates = 0;
    await _mount(
      tester,
      submission: submission,
      estimate: () async {
        estimates++;
        return _quote;
      },
    );
    final before = estimates;
    await tester.tap(find.byKey(const ValueKey('checkout-submit')));
    await tester.pumpAndSettle();
    expect(submission.calls, 1);
    expect(estimates, before, reason: 'server narxni o‘zi qayta hisoblaydi');
  });

  testWidgets(
    'stale quote is revalidated on submit and stops when radius changed',
    (tester) async {
      final submission = _Submission(_type, () async => null);
      var quote = _quote;
      final f = await _mount(
        tester,
        submission: submission,
        estimate: () async => quote,
      );
      quote = const DeliveryEstimate(
        available: false,
        detail: '',
        reasonCode: 'outside_delivery_radius',
      );
      // 30 s'lik oyna o'tdi (yoki ilova fondan qaytdi).
      f.draft.invalidatePrepared();
      await tester.tap(find.byKey(const ValueKey('checkout-submit')));
      await tester.pumpAndSettle();
      // Endi savatga qaytmaydi — hudud xatosi shu yerda, manzil kartasida.
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('checkout-location-error')),
        findsOneWidget,
      );
      expect(submission.calls, 0);
    },
  );

  testWidgets('two taps during submit preflight create only one intent', (
    tester,
  ) async {
    final submission = _Submission(_type, () async => null);
    final f = await _mount(tester, submission: submission);
    // Tayyorlov eskirgan — tugma preflight'dan o'tadi.
    f.draft.invalidatePrepared();
    final pending = Completer<DeliveryEstimate>();
    when(
      () => f.api.estimate(
        storeType: any(named: 'storeType'),
        latitude: any(named: 'latitude'),
        longitude: any(named: 'longitude'),
      ),
    ).thenAnswer((_) => pending.future);
    final button = find.byKey(const ValueKey('checkout-submit'));
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(submission.calls, 0);
    pending.complete(_quote);
    await tester.pumpAndSettle();
    expect(submission.calls, 1);
  });

  testWidgets('order network failure retains review draft for retry', (
    tester,
  ) async {
    final submission = _Submission(
      _type,
      () async => throw const NetworkFailure(),
    );
    final f = await _mount(tester, submission: submission);
    f.draft.setNote('Saqlansin');
    await tester.tap(find.byKey(const ValueKey('checkout-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(f.container.read(orderDraftProvider(_type)).addressId, 'home');
    expect(f.container.read(orderDraftProvider(_type)).note, 'Saqlansin');
    expect(submission.calls, 1);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets(
    'direct link picks saved default address without GPS or selector',
    (tester) async {
      final f = await _mount(tester, confirmed: false);
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(f.container.read(orderDraftProvider(_type)).addressId, 'home');
      expect(
        f.container.read(orderDraftProvider(_type)).fulfillment,
        FulfillmentType.delivery,
      );
      expect(
        find.byKey(const ValueKey('delivery-address-confirm')),
        findsNothing,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('entry revalidates a confirmed quote before enabling order', (
    tester,
  ) async {
    final pending = Completer<DeliveryEstimate>();
    final f = await _mount(
      tester,
      estimate: () => pending.future,
      settle: false,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('checkout-submit-total')))
          .data,
      '—',
    );
    pending.complete(_quote);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
          .onPressed,
      isNotNull,
    );
    verify(
      () => f.api.estimate(
        storeType: _type.wire,
        latitude: _address.latitude!,
        longitude: _address.longitude!,
      ),
    ).called(1);
    expect(find.byKey(const ValueKey('cart-root')), findsNothing);
  });

  for (final amount in ['8000', '15000', '17000', '20000']) {
    testWidgets('fresh quote minimum routes correctly at $amount', (
      tester,
    ) async {
      final f = await _mount(tester, cart: _cart(amount: amount));
      if (amount == '8000') {
        // A stale/direct-link checkout returns to the cart's recommendations.
        expect(find.text('CART:recommendations'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('checkout-delivery-minimum')),
          findsNothing,
        );
        expect(
          f.container
              .read(cartControllerProvider(_type))
              .value!
              .cart
              .deliveryMinimumRemaining(deliveryFee: '5000'),
          '7000.00',
        );
      } else {
        expect(find.byType(CheckoutScreen), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const ValueKey('checkout-submit')),
              )
              .onPressed,
          isNotNull,
        );
      }
    });
  }

  testWidgets('minimum increased on refresh returns to products with notice', (
    tester,
  ) async {
    await _mount(tester, afterRefresh: _cart(minimum: '30000'));
    expect(
      find.byKey(const ValueKey('checkout-delivery-minimum')),
      findsNothing,
    );
    expect(find.text('CART:recommendations'), findsOneWidget);
  });

  for (final invalidQuote in [
    const DeliveryEstimate(
      available: false,
      detail: 'Outside radius',
      reasonCode: 'outside_delivery_radius',
    ),
    const DeliveryEstimate(available: true, detail: '', deliveryPrice: null),
    const DeliveryEstimate(available: true, detail: '', deliveryPrice: 'bad'),
  ]) {
    testWidgets('unavailable or invalid delivery price returns to address', (
      tester,
    ) async {
      final f = await _mount(tester, quote: invalidQuote);
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('checkout-location-error')),
        findsOneWidget,
      );
      expect(
        f.container.read(orderDraftProvider(_type)).quoteFor(
          f.container.read(cartControllerProvider(_type)).value!.cart,
          const [_address],
        ),
        isNull,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('checkout-submit-total')))
            .data,
        '—',
      );
    });
  }

  testWidgets('deleted/coordinate-less selected address cannot enter review', (
    tester,
  ) async {
    final f = await _mount(
      tester,
      addresses: const [UserAddress(id: 'home', title: '', isDefault: true)],
    );
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(f.container.read(orderDraftProvider(_type)).selection, isNull);
    expect(find.text('Manzil tanlash'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'changed physical store re-estimates instead of adopting stale quote',
    (tester) async {
      final f = await _mount(
        tester,
        afterRefresh: _cart(store: 'another-store'),
        quote: const DeliveryEstimate(
          available: true,
          detail: '',
          deliveryPrice: '9000',
        ),
      );
      final state = f.container.read(orderDraftProvider(_type));
      expect(state.selection!.storeScope, 'another-store');
      expect(state.estimate!.deliveryPrice, '9000');
      expect(find.byType(CheckoutScreen), findsOneWidget);
    },
  );

  testWidgets(
    'estimate network error stays in review, retry keeps selected address',
    (tester) async {
      var fail = true;
      final f = await _mount(
        tester,
        estimate: () async {
          if (fail) throw const NetworkFailure();
          return _quote;
        },
      );
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('checkout-retry')), findsOneWidget);
      expect(f.container.read(orderDraftProvider(_type)).addressId, 'home');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNull,
      );
      fail = false;
      await tester.tap(find.byKey(const ValueKey('checkout-retry')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'cart refresh network error stays retryable instead of redirecting',
    (tester) async {
      await _mount(tester, refreshFailure: const NetworkFailure());
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('checkout-retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('cart-root')), findsNothing);
    },
  );

  testWidgets('kuryer standart: manzil, oluvchi va vaqt bloki ko\'rinadi', (
    tester,
  ) async {
    await _mount(tester);
    expect(find.byKey(const ValueKey('checkout-fulfillment')), findsOneWidget);
    final segment = tester.widget<SegmentedButton<FulfillmentType>>(
      find.byType(SegmentedButton<FulfillmentType>),
    );
    expect(segment.selected, {FulfillmentType.delivery});
    expect(find.text('Boshqasini tanlash'), findsOneWidget);
    expect(find.byKey(const ValueKey('checkout-recipient')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('checkout-delivery-time')),
    );
    expect(find.text('Taxminiy yetkazish vaqti'), findsOneWidget);
    expect(find.textContaining('40–60'), findsNothing);
  });

  testWidgets('legacy address URL is not covered by checkout redirect', (
    tester,
  ) async {
    final f = await _mount(
      tester,
      confirmed: false,
      initialLocation: Routes.deliveryAddressSelect(_type.wire),
    );
    expect(find.text('LEGACY ADDRESS'), findsOneWidget);
    expect(
      f.router.routeInformationProvider.value.uri.path,
      Routes.deliveryAddressSelect(_type.wire),
    );
    f.router.pop();
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
  });

  testWidgets(
    'single pickup branch skips minimum and does not estimate delivery',
    (tester) async {
      final f = await _mount(
        tester,
        cart: _cart(amount: '8000'),
        confirmed: false,
        pickup: true,
        branches: [
          StoreBranch.fromJson({
            'id': 'branch',
            'name': 'Pickup filial',
            'address': 'Real address',
            'is_active': true,
            'is_pickup_available': true,
            'store': {'id': 'store', 'store_type': 'household'},
          }),
        ],
      );
      expect(find.text('Pickup filial'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNotNull,
      );
      verifyNever(
        () => f.api.estimate(
          storeType: any(named: 'storeType'),
          latitude: any(named: 'latitude'),
          longitude: any(named: 'longitude'),
        ),
      );
    },
  );

  testWidgets(
    'multiple pickup branches without selection return to fulfillment',
    (tester) async {
      final f = await _mount(
        tester,
        confirmed: false,
        pickup: true,
        branches: [
          for (final id in ['a', 'b'])
            StoreBranch.fromJson({
              'id': id,
              'name': id,
              'address': 'Real address',
              'is_active': true,
              'is_pickup_available': true,
              'store': {'id': 'store', 'store_type': 'household'},
            }),
        ],
      );
      // Savatga qaytmaydi: filial shu ekranda tanlanadi.
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('checkout-change-location')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('checkout-pickup-option-b')));
      await tester.pumpAndSettle();
      expect(f.container.read(orderDraftProvider(_type)).pickupBranchId, 'b');
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('checkout-submit')))
            .onPressed,
        isNotNull,
      );
    },
  );

  StoreBranch branch({bool pickup = true}) => StoreBranch.fromJson({
    'id': 'branch',
    'name': 'Pickup filial',
    'address': 'Real address',
    'is_active': true,
    'is_pickup_available': pickup,
    'store': {'id': 'store', 'store_type': 'household'},
  });

  Finder pickupSegment() => find.descendant(
    of: find.byKey(const ValueKey('checkout-fulfillment')),
    matching: find.text('Olib ketish'),
  );

  testWidgets(
    'pickup option is shown only when the store has a pickup branch',
    (tester) async {
      await _mount(tester, branches: [branch()]);
      expect(pickupSegment(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _mount(tester, branches: [branch(pickup: false)]);
      expect(pickupSegment(), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('checkout-fulfillment')),
          matching: find.text('Kuryer'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('chosen pickup in a store without pickup branch falls back', (
    tester,
  ) async {
    final f = await _mount(
      tester,
      pickup: true,
      branches: [branch(pickup: false)],
    );
    expect(
      f.container.read(orderDraftProvider(_type)).fulfillment,
      FulfillmentType.delivery,
    );
    expect(pickupSegment(), findsNothing);
  });

  testWidgets(
    'pickup_requires_cashier shows the server message and switches to delivery',
    (tester) async {
      const server = 'Bu do\'konda olib ketish mavjud emas.';
      final submission = _Submission(
        _type,
        () async => throw const ValidationFailure(server, {
          'pickup_branch_id': [server],
          'reason_code': ['pickup_requires_cashier'],
        }),
      );
      final f = await _mount(
        tester,
        confirmed: false,
        pickup: true,
        submission: submission,
        branches: [branch()],
      );
      await tester.tap(find.byKey(const ValueKey('checkout-submit')));
      await tester.pumpAndSettle();
      expect(submission.calls, 1);
      expect(find.text(server), findsOneWidget);
      expect(
        f.container.read(orderDraftProvider(_type)).fulfillment,
        FulfillmentType.delivery,
      );
      expect(find.byType(CheckoutScreen), findsOneWidget);
    },
  );

  testWidgets('outside delivery radius names the branch radius', (
    tester,
  ) async {
    await _mount(
      tester,
      quote: const DeliveryEstimate(
        available: false,
        detail: 'Manzil yetkazib berish hududidan tashqarida.',
        reasonCode: 'outside_delivery_radius',
        coverageRadiusKm: 8,
      ),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('checkout-location-error')))
          .data,
      'Manzil yetkazib berish hududidan tashqarida (radius 8 km). '
      'Boshqa manzilni tanlang.',
    );
  });
}
