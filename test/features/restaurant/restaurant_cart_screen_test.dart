import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/routing/auth_gate.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/core/ui/theme/ofiyat_theme.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_api.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/domain/addresses_controller.dart';
import 'package:beshkashtan_customer/features/checkout/domain/device_location.dart';
import 'package:beshkashtan_customer/features/checkout/domain/order_draft_controller.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/address_form_screen.dart'
    show addressLocationResolverProvider;
import 'package:beshkashtan_customer/features/orders/data/order_models.dart';
import 'package:beshkashtan_customer/features/orders/data/orders_api.dart';
import 'package:beshkashtan_customer/features/orders/domain/orders_controller.dart';
import 'package:beshkashtan_customer/features/payments/data/payment_models.dart';
import 'package:beshkashtan_customer/features/payments/data/payments_api.dart';
import 'package:beshkashtan_customer/features/payments/domain/payment_availability.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/restaurant_cart_screen.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';
import '../../helpers/restaurant_fixtures.dart';

const _signedIn = AuthState.authenticated(
  AuthUser(
    id: 'user',
    phoneNumber: '+998900000000',
    firstName: 'Ali',
    lastName: '',
    role: UserRole.customer,
    isPhoneVerified: true,
    requiresOnboarding: false,
    missingFields: [],
  ),
);

class _Auth extends AuthController {
  _Auth({required this.guest});
  final bool guest;
  @override
  AuthState build() => guest ? const AuthState.unauthenticated() : _signedIn;
  void signIn() => state = _signedIn;
}

class _SignInPrompt extends AuthPromptCoordinator {
  _SignInPrompt(super.ref, this.onSignIn);

  /// `false` — odam kirish oynasini yopdi.
  final bool Function(String? reason) onSignIn;
  @override
  Future<bool> require(
    BuildContext context,
    WidgetRef ref, {
    String? reason,
  }) async => onSignIn(reason);
}

const _address = UserAddress(
  id: 'home',
  title: 'Uy',
  isDefault: true,
  latitude: 41.31,
  longitude: 69.24,
  street: 'Navoiy ko‘chasi',
);

const _branch = DeliveryCoverageBranch(
  id: 'branch',
  name: 'Ofiyat',
  latitude: 41.31,
  longitude: 69.24,
  radiusKm: 5,
);

const _priced = DeliveryEstimate(
  available: true,
  detail: '',
  deliveryPrice: '5000',
  branch: _branch,
);

class _CheckoutApi extends Fake implements CheckoutApi {
  int addressCalls = 0;
  int pickupBranches = 0;
  List<UserAddress> addresses = const [_address];
  DeliveryEstimate quote = _priced;

  /// Berilsa manzillar shu Completer tugaguncha kelmaydi.
  Completer<void>? slowAddresses;

  @override
  Future<List<UserAddress>> fetchAddresses() async {
    addressCalls++;
    await slowAddresses?.future;
    return addresses;
  }

  @override
  Future<DeliveryEstimate> estimate({
    required String storeType,
    required double latitude,
    required double longitude,
    String? branchId,
  }) async => quote;

  @override
  Future<List<DeliveryCoverageBranch>> fetchCoverage(String storeType) async =>
      const [_branch];

  @override
  Future<List<StoreBranch>> fetchBranches(String storeId) async => [
    for (var i = 0; i < pickupBranches; i++)
      StoreBranch.fromJson({
        'id': 'branch-$i',
        'name': 'Ofiyat filiali',
        'address': 'Navoiy 1',
        'is_active': true,
        'is_pickup_available': true,
        'store': {'id': storeId, 'name': 'Ofiyat', 'store_type': 'restaurant'},
      }),
  ];
}

class _OrdersApi extends Fake implements OrdersApi {
  final created =
      <
        ({
          FulfillmentType type,
          String? pickupBranchId,
          String note,
          String payment,
        })
      >[];

  @override
  Future<OrderData> create({
    required String storeType,
    required FulfillmentType fulfillmentType,
    String? addressId,
    String? pickupBranchId,
    required String paymentMethod,
    String note = '',
    String? recipientName,
    String? recipientPhone,
    String? idempotencyKey,
    String? expectedDeliveryFee,
    int? expectedCartRevision,
  }) async {
    created.add((
      type: fulfillmentType,
      pickupBranchId: pickupBranchId,
      note: note,
      payment: paymentMethod,
    ));
    return OrderData.fromJson({
      'id': 'order-1',
      'order_number': 'BK-1',
      'store_type': 'restaurant',
      'fulfillment_type': fulfillmentType.name,
      'status': 'pending',
      'payment_method': paymentMethod,
      'payment_status': 'pending',
      'subtotal': '35000.00',
      'delivery_fee': '5000.00',
      'total': '40000.00',
      'items': <Map<String, dynamic>>[],
      'created_at': '2026-11-19T10:00:00Z',
    });
  }

  @override
  Future<OrderData?> byCheckoutKey(String key) async => null;
}

class _PaymentsApi extends Fake implements PaymentsApi {
  _PaymentsApi(this.restaurantLive);
  final ValueNotifier<bool> restaurantLive;

  @override
  Future<PaymentCapabilities> availability() async => PaymentCapabilities(
    stores: const {'household': true, 'restaurant': true},
    productionReadyByStore: {
      'household': true,
      'restaurant': restaurantLive.value,
    },
  );
}

class _Harness {
  _Harness(this.cart, this.checkout, this.orders, this.log, this.router);
  final FakeRestaurantCartApi cart;
  final _CheckoutApi checkout;
  final _OrdersApi orders;
  final List<String> log;
  final GoRouter router;
}

final _category = restaurantCategory('first', '1-TAOMLAR');
final _lagmon = restaurantDish('lagmon', 'Lagmon', category: _category);
final _somsa = restaurantDish(
  'somsa',
  'Somsa',
  category: _category,
  price: '8000.00',
);

Future<_Harness> _mount(
  WidgetTester tester, {
  bool guest = false,
  List<ProductSummary> items = const [],
  int pickupBranches = 0,
  ValueNotifier<bool>? restaurantLive,
  List<UserAddress> addresses = const [_address],
  DeliveryEstimate quote = _priced,
  bool loginCancelled = false,
  void Function(FakeRestaurantCartApi cart)? onSignIn,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final cart = FakeRestaurantCartApi([_lagmon, _somsa]);
  for (final dish in items) {
    cart.lines.add(cart.line(dish, 1));
  }
  final checkout = _CheckoutApi()
    ..pickupBranches = pickupBranches
    ..addresses = addresses
    ..quote = quote;
  final orders = _OrdersApi();
  final log = <String>[];
  final router = GoRouter(
    initialLocation: Routes.storeCart('restaurant'),
    routes: [
      GoRoute(
        path: Routes.storeCatalog('restaurant'),
        builder: (_, _) => const Scaffold(body: Text('Menu page')),
      ),
      GoRoute(
        path: Routes.storeCart('restaurant'),
        builder: (_, state) => RestaurantCartScreen(
          initialFocus: state.uri.queryParameters['focus'],
        ),
      ),
      GoRoute(
        path: Routes.cartDeliveryAddressSelect('restaurant'),
        builder: (_, _) => const Scaffold(body: Text('MANZIL TANLASH')),
      ),
      GoRoute(
        path: '${Routes.storeOrders('restaurant')}/:orderId',
        builder: (_, state) => Scaffold(
          body: Text(
            'Order ${state.pathParameters['orderId']}'
            '${state.uri.queryParameters['autopay'] == '1' ? ' payme' : ''}',
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        apiLangProvider.overrideWithValue('uz'),
        authControllerProvider.overrideWith(() => _Auth(guest: guest)),
        authPromptCoordinatorProvider.overrideWith(
          (ref) => _SignInPrompt(ref, (reason) {
            log.add('login:$reason');
            if (loginCancelled) return false;
            onSignIn?.call(cart);
            (ref.read(authControllerProvider.notifier) as _Auth).signIn();
            return true;
          }),
        ),
        recommendationsApiProvider.overrideWithValue(FakeRecommendationsApi()),
        addressLocationStatusProvider.overrideWithValue(() async {}),
        addressLocationResolverProvider.overrideWithValue(
          () async => throw StateError('GPS yo\'q'),
        ),
        cartApiProvider.overrideWithValue(cart),
        checkoutApiProvider.overrideWithValue(checkout),
        ordersApiProvider.overrideWithValue(orders),
        if (restaurantLive != null) ...[
          paymeEnabledProvider.overrideWithValue(true),
          paymeAllowsSandboxProvider.overrideWithValue(false),
          paymentsApiProvider.overrideWithValue(_PaymentsApi(restaurantLive)),
        ],
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        builder: (context, child) => OfiyatTheme.wrap(context, child!),
        routerConfig: router,
        locale: const Locale('uz'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(cart, checkout, orders, log, router);
}

/// «Faollik»ka yozilgan [name] harakatlarining props'lari.
List<Object?> _recorded(WidgetTester tester, String name) => [
  for (final event in ProviderScope.containerOf(
    tester.element(find.byType(RestaurantCartScreen, skipOffstage: false)),
  ).read(interactionTrackerProvider).pending)
    if (event['name'] == name) event['props'],
];

final _addressPage = find.text('MANZIL TANLASH');

Finder get _submit => find.byKey(const ValueKey('restaurant-cart-submit'));
FilledButton _submitButton(WidgetTester tester) =>
    tester.widget<FilledButton>(_submit);
String _submitLabel(WidgetTester tester) => tester
    .widgetList<Text>(find.descendant(of: _submit, matching: find.byType(Text)))
    .map((text) => text.data)
    .join();

void main() {
  testWidgets('bo\'sh savat menyuga qaytaradi', (tester) async {
    await _mount(tester);
    expect(find.byType(OfiyatBackground), findsOneWidget);
    expect(find.byKey(const ValueKey('empty-cart-view')), findsOneWidget);
    expect(_submit, findsNothing);
  });

  testWidgets('mehmon taomlarni ko\'radi; buyurtma uchun login so\'raladi', (
    tester,
  ) async {
    final harness = await _mount(tester, guest: true, items: [_lagmon]);

    expect(find.text('Lagmon'), findsOneWidget);
    final cartCard = find.ancestor(
      of: find.text('Lagmon'),
      matching: find.byType(Card),
    );
    expect(cartCard, findsOneWidget);
    expect(CardTheme.of(tester.element(cartCard)).color, Colors.white);
    expect(
      find.byKey(const ValueKey('restaurant-cart-location')),
      findsNothing,
    );
    expect(harness.checkout.addressCalls, 0);
    expect(find.byKey(const ValueKey('restaurant-cart-minimum')), findsNothing);

    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(harness.log, ['login:order']);
    expect(harness.checkout.addressCalls, greaterThan(0));
    // Saqlangan manzil narxi tayyor — manzil sahifasi ochilmaydi.
    expect(_addressPage, findsNothing);
    expect(
      find.byKey(const ValueKey('restaurant-cart-location')),
      findsOneWidget,
    );
    // Login avtomatik buyurtma yubormaydi.
    expect(harness.orders.created, isEmpty);
  });

  testWidgets('bitta sahifada buyurtma beriladi va kuzatuv ochiladi', (
    tester,
  ) async {
    final harness = await _mount(tester, items: [_lagmon]);

    expect(find.text('Uy'), findsOneWidget);
    expect(_submitLabel(tester), contains('40 000'));
    expect(find.text('Kuryerga naqd'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('restaurant-cart-note')),
      'Piyozsiz',
    );
    await tester.pumpAndSettle();

    final tracker = ProviderScope.containerOf(
      tester.element(find.byType(RestaurantCartScreen)),
    ).read(interactionTrackerProvider);
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(tracker.pending.where((e) => e['name'] == 'tap').single['props'], {
      'button': 'order_submit',
      'store_type': 'restaurant',
    });
    expect(harness.orders.created.single.type, FulfillmentType.delivery);
    expect(harness.orders.created.single.note, 'Piyozsiz');
    expect(find.text('Order order-1'), findsOneWidget);
  });

  testWidgets('minimal summa yetmasa buyurtma tugmasi o\'chiq', (tester) async {
    final harness = await _mount(tester, items: [_somsa]);

    expect(find.byKey(const ValueKey('cart-minimum-progress')), findsOneWidget);
    expect(_submitButton(tester).onPressed, isNull);
    await tester.tap(_submit, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(harness.orders.created, isEmpty);
  });

  testWidgets(
    'live Ofiyat checkout submits Payme and opens order with auto-pay',
    (tester) async {
      final live = ValueNotifier(true);
      addTearDown(live.dispose);
      final harness = await _mount(
        tester,
        items: [_lagmon],
        restaurantLive: live,
      );
      final payme = find.byKey(const ValueKey('checkout-payment-payme'));
      await tester.ensureVisible(payme);
      await tester.tap(payme);
      await tester.pumpAndSettle();
      final paymentCard = tester.widget<Material>(
        find.descendant(of: payme, matching: find.byType(Material)),
      );
      expect(
        (paymentCard.shape! as RoundedRectangleBorder).side.color,
        OfiyatTheme.primary,
      );
      expect(_submitLabel(tester), contains('Payme'));
      final tracker = ProviderScope.containerOf(
        tester.element(find.byType(RestaurantCartScreen)),
      ).read(interactionTrackerProvider);
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(tracker.pending.where((e) => e['name'] == 'tap').single['props'], {
        'button': 'order_submit_payme',
        'store_type': 'restaurant',
      });
      expect(harness.orders.created.single.payment, 'payme');
      expect(find.text('Order order-1 payme'), findsOneWidget);
    },
  );

  testWidgets('Ofiyat readiness revocation is not a silent cash order', (
    tester,
  ) async {
    final live = ValueNotifier(true);
    addTearDown(live.dispose);
    final harness = await _mount(
      tester,
      items: [_lagmon],
      restaurantLive: live,
    );
    final payme = find.byKey(const ValueKey('checkout-payment-payme'));
    await tester.ensureVisible(payme);
    await tester.tap(payme);
    await tester.pumpAndSettle();
    live.value = false;
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(harness.orders.created, isEmpty);
    expect(_submitButton(tester).onPressed, isNull);
    final cash = find.byKey(const ValueKey('checkout-payment-cash'));
    await tester.ensureVisible(cash);
    await tester.tap(cash);
    await tester.pumpAndSettle();
    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(harness.orders.created.single.payment, 'cash_to_courier');
  });

  testWidgets('olib ketish: filial bo\'lsa tanlanadi va yuboriladi', (
    tester,
  ) async {
    final harness = await _mount(tester, items: [_somsa], pickupBranches: 1);

    expect(
      find.byKey(const ValueKey('restaurant-cart-fulfillment')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('restaurant-cart-pickup')));
    await tester.pumpAndSettle();

    expect(find.text('Ofiyat filiali'), findsOneWidget);
    expect(find.text('Do‘konda naqd'), findsOneWidget);
    // Olib ketishda minimal summa talab qilinmaydi.
    expect(_submitButton(tester).onPressed, isNotNull);

    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(harness.orders.created.single.type, FulfillmentType.pickup);
    expect(harness.orders.created.single.pickupBranchId, 'branch-0');
  });

  testWidgets('soni o\'zgartiriladi va jami yangilanadi', (tester) async {
    final harness = await _mount(tester, items: [_lagmon]);
    final line = harness.cart.lines.single;

    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('restaurant-cart-stepper-${line.id}')),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(harness.cart.lines.single.quantity, 2);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('restaurant-cart-total')),
        matching: find.text('75 000 so‘m'),
      ),
      findsOneWidget,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(RestaurantCartScreen)),
    );
    expect(
      container
          .read(cartControllerProvider(StoreType.restaurant))
          .value
          ?.cart
          .totalQuantity,
      2,
    );
  });

  group('kirgandan keyin manzil tanlash o\'zi ochiladi', () {
    testWidgets('saqlangan manzil yo\'q; buyurtma o\'zi yuborilmaydi', (
      tester,
    ) async {
      final harness = await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        addresses: const [],
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();

      expect(harness.log, ['login:order']);
      expect(_addressPage, findsOneWidget);
      expect(harness.orders.created, isEmpty);
      expect(_recorded(tester, 'tap'), [
        {'button': 'cart_login', 'store_type': 'restaurant'},
      ]);

      // Orqaga qaytgan odam savatda qoladi — sahifa qayta ochilmaydi.
      harness.router.pop();
      await tester.pumpAndSettle();
      expect(_addressPage, findsNothing);
      expect(_submitLabel(tester), 'Manzil tanlash');
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(_addressPage, findsOneWidget);
      expect(_recorded(tester, 'tap').last, {
        'button': 'cart_address',
        'store_type': 'restaurant',
      });
    });

    testWidgets('saqlangan manzilga yetkazib bo\'lmasa ham ochiladi', (
      tester,
    ) async {
      await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        quote: const DeliveryEstimate(
          available: false,
          detail: 'Uzoq',
          reasonCode: 'outside_delivery_radius',
        ),
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(_addressPage, findsOneWidget);
    });

    testWidgets('kirish oynasi yopilsa hech narsa ochilmaydi', (tester) async {
      final harness = await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        addresses: const [],
        loginCancelled: true,
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(harness.log, ['login:order']);
      expect(_addressPage, findsNothing);
      expect(harness.checkout.addressCalls, 0);
      expect(_submitLabel(tester), 'Buyurtma berish uchun kiring');
    });

    testWidgets('kirgach savat bo\'sh chiqsa ochilmaydi', (tester) async {
      await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        addresses: const [],
        onSignIn: (cart) => cart.lines.clear(),
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(_addressPage, findsNothing);
      expect(find.byKey(const ValueKey('empty-cart-view')), findsOneWidget);
    });

    testWidgets('tayyorlash paytida boshqa sahifaga o\'tgan odam bezovta '
        'qilinmaydi', (tester) async {
      final harness = await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        addresses: const [],
      );
      harness.checkout.slowAddresses = Completer<void>();
      await tester.tap(_submit);
      await tester.pump(const Duration(milliseconds: 300));
      unawaited(harness.router.push(Routes.storeCatalog('restaurant')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Menu page'), findsOneWidget);
      harness.checkout.slowAddresses!.complete();
      await tester.pumpAndSettle();
      expect(_addressPage, findsNothing);
      expect(find.text('Menu page'), findsOneWidget);
    });

    testWidgets('tayyorlash paytida o\'zi ochib yopgan odamga qayta '
        'ochilmaydi', (tester) async {
      final harness = await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        addresses: const [],
      );
      harness.checkout.slowAddresses = Completer<void>();
      await tester.tap(_submit);
      await tester.pump(const Duration(milliseconds: 300));
      tester
          .widget<InkWell>(
            find.descendant(
              of: find.byKey(const ValueKey('restaurant-cart-location')),
              matching: find.byType(InkWell),
            ),
          )
          .onTap!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(_addressPage, findsOneWidget);
      harness.router.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      harness.checkout.slowAddresses!.complete();
      await tester.pumpAndSettle();
      expect(_addressPage, findsNothing);
    });

    testWidgets('mehmon yozgan izoh savat qo\'shilguncha yo\'qolmaydi', (
      tester,
    ) async {
      final harness = await _mount(
        tester,
        guest: true,
        items: [_lagmon],
        // Akkaunt savati bo'sh; mehmonniki biroz keyin qo'shiladi.
        onSignIn: (cart) {
          final lines = List.of(cart.lines);
          cart.lines.clear();
          cart.onMerge = () async {
            await Future<void>.delayed(const Duration(milliseconds: 250));
            if (cart.lines.isEmpty) cart.lines.addAll(lines);
            return false;
          };
        },
      );
      final note = find.byKey(const ValueKey('restaurant-cart-note'));
      await tester.ensureVisible(note);
      await tester.enterText(note, 'Piyozsiz');
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('empty-cart-view')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Piyozsiz'), findsOneWidget);
      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(RestaurantCartScreen)),
        ).read(orderDraftProvider(StoreType.restaurant)).note,
        'Piyozsiz',
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(harness.orders.created.single.note, 'Piyozsiz');
    });
  });

  testWidgets('tarifi 0 bo\'lgan yetkazish ham «Bepul»', (tester) async {
    await _mount(
      tester,
      items: [_lagmon],
      quote: const DeliveryEstimate(
        available: true,
        detail: '',
        deliveryPrice: '0.00',
        branch: _branch,
      ),
    );
    expect(find.text('Bepul'), findsOneWidget);
    expect(find.text('0\u00a0so‘m'), findsNothing);
  });

  testWidgets('bepul yetkazish «0 so\'m» emas, «Bepul» deb ko\'rinadi', (
    tester,
  ) async {
    await _mount(
      tester,
      items: [_lagmon],
      quote: const DeliveryEstimate(
        available: true,
        detail: '',
        deliveryPrice: '0.00',
        originalFee: '5000.00',
        discount: '5000.00',
        remaining: 2,
        branch: _branch,
      ),
    );
    expect(find.textContaining('Bepul'), findsWidgets);
    expect(find.textContaining('Yetkazib berish: 0'), findsNothing);
    expect(_submitLabel(tester), contains('35\u00a0000'));
  });

  testWidgets('tugma nega yopiqligi bir marta yoziladi', (tester) async {
    final harness = await _mount(tester, items: [_somsa]);
    const blocked = {
      'reason': 'minimum_delivery_order_not_met',
      'store_type': 'restaurant',
    };
    expect(_recorded(tester, 'checkout_blocked'), [blocked]);

    final line = harness.cart.lines.single;
    final stepper = find.byKey(ValueKey('restaurant-cart-stepper-${line.id}'));
    Future<void> step(IconData icon) async {
      await tester.tap(
        find.descendant(of: stepper, matching: find.byIcon(icon)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    }

    // 16 000 + 5 000: minimal summa bajarildi, yangi yozuv yo'q.
    await step(Icons.add);
    expect(_submitButton(tester).onPressed, isNotNull);
    expect(_recorded(tester, 'checkout_blocked'), [blocked]);

    await tester.tap(_submit);
    await tester.pumpAndSettle();
    expect(harness.orders.created, hasLength(1));
  });
}
