import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_photo_viewer.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/restaurant_dish_sheet.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';
import '../../helpers/restaurant_fixtures.dart';

class _Auth extends AuthController {
  @override
  AuthState build() => const AuthState.authenticated(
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
}

final _category = restaurantCategory('first', '1-TAOMLAR');

final _plain = restaurantDish('plain', 'Lagmon', category: _category);
final _manti = restaurantDish(
  'manti',
  'Manti',
  category: _category,
  price: '30000.00',
  configurable: true,
);
final _broken = restaurantDish(
  'broken',
  'Shashlik',
  category: _category,
  configurable: true,
);

const _sauce = AddonGroup(
  id: 'sauce',
  name: 'Sous',
  selectionType: 'single',
  isRequired: true,
  minSelect: 1,
  maxSelect: 1,
  options: [
    AddonOption(id: 'ketchup', name: 'Ketchup', price: '0', isAvailable: true),
    AddonOption(id: 'qatiq', name: 'Qatiq', price: '2000', isAvailable: true),
  ],
);

const _extras = AddonGroup(
  id: 'extras',
  name: 'Qo‘shimcha',
  selectionType: 'multiple',
  isRequired: false,
  minSelect: 0,
  maxSelect: 1,
  options: [
    AddonOption(id: 'non', name: 'Non', price: '3000', isAvailable: true),
    AddonOption(id: 'piyoz', name: 'Piyoz', price: '1000', isAvailable: true),
  ],
);

const _missing = AddonGroup(
  id: 'missing',
  name: 'Garnir',
  selectionType: 'single',
  isRequired: true,
  minSelect: 1,
  maxSelect: 1,
  options: [
    AddonOption(id: 'rice', name: 'Guruch', price: '0', isAvailable: false),
  ],
);

class _Harness {
  _Harness(this.catalog, this.cart, this.container);
  final FakeRestaurantCatalogApi catalog;
  final FakeRestaurantCartApi cart;
  final ProviderContainer container;
}

Future<_Harness> _mount(
  WidgetTester tester, {
  required Widget Function(BuildContext context) home,
  void Function(FakeRestaurantCatalogApi api)? configure,
  bool routed = false,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final dishes = [_plain, _manti, _broken];
  final catalog = FakeRestaurantCatalogApi(
    dishes,
    addonGroups: {
      'manti': [_sauce, _extras],
      'broken': [_missing],
    },
  );
  configure?.call(catalog);
  final cart = FakeRestaurantCartApi(dishes);
  final container = ProviderContainer(
    overrides: [
      prefsStoreProvider.overrideWithValue(prefs),
      apiLangProvider.overrideWithValue('uz'),
      authControllerProvider.overrideWith(_Auth.new),
      catalogApiProvider.overrideWithValue(catalog),
      cartApiProvider.overrideWithValue(cart),
      recommendationsApiProvider.overrideWithValue(FakeRecommendationsApi()),
    ],
  );
  addTearDown(container.dispose);
  final cartProvider = cartControllerProvider(StoreType.restaurant);
  final subscription = container.listen(cartProvider, (_, _) {});
  addTearDown(subscription.close);
  await container.read(cartProvider.future);
  final page = Scaffold(body: Builder(builder: home));
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => page),
      GoRoute(
        path: '/store/restaurant/cart',
        builder: (_, _) => const Scaffold(body: Text('SAVAT')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: routed
          ? MaterialApp.router(
              theme: AppTheme.light(),
              locale: const Locale('uz'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              routerConfig: router,
            )
          : MaterialApp(
              theme: AppTheme.light(),
              locale: const Locale('uz'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: page,
            ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(catalog, cart, container);
}

Widget _opener(BuildContext context, ProductSummary dish) => Center(
  child: TextButton(
    key: const ValueKey('open'),
    onPressed: () => showRestaurantDishSheet(context, dish),
    child: const Text('open'),
  ),
);

Finder get _add => find.byKey(const ValueKey('restaurant-dish-add'));

/// Tugmadagi jami summa (`35\u00a0000`).
Finder _total(String amount) =>
    find.descendant(of: _add, matching: find.text('$amount so‘m'));
FilledButton _addButton(WidgetTester tester) =>
    tester.widget<FilledButton>(_add);

void main() {
  testWidgets('oddiy taom: soni bilan qo\'shiladi, oyna yopiladi', (
    tester,
  ) async {
    final harness = await _mount(
      tester,
      home: (context) => _opener(context, _plain),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    expect(find.byType(OfiyatBackground), findsOneWidget);
    expect(find.text('Lagmon'), findsOneWidget);
    expect(_total('35\u00a0000'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('restaurant-dish-increase')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('restaurant-dish-increase')));
    await tester.pump();
    expect(_total('105\u00a0000'), findsOneWidget);

    await tester.tap(_add);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(harness.cart.adds.single.quantity, 3);
    expect(harness.cart.adds.single.configuration.productId, 'plain');
    expect(find.byType(RestaurantDishBody), findsNothing);
    expect(find.text('Mahsulot savatga qo‘shildi'), findsOneWidget);
  });

  testWidgets('detail kelguncha ro\'yxat ma\'lumoti ko\'rinadi', (
    tester,
  ) async {
    final pending = Completer<void>();
    await _mount(
      tester,
      home: (context) => _opener(context, _manti),
      configure: (api) => api.pendingDetails['manti'] = pending,
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Manti'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('restaurant-dish-loading')),
      findsOneWidget,
    );
    // Sozlanadigan taom detailsiz qo'shilmaydi.
    expect(_addButton(tester).onPressed, isNull);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Sous'), findsOneWidget);
    expect(_addButton(tester).onPressed, isNotNull);
  });

  testWidgets(
    'majburiy guruh tanlanmasa qo\'shilmaydi; tanlangach qo\'shiladi',
    (tester) async {
      final harness = await _mount(
        tester,
        home: (context) => _opener(context, _manti),
      );
      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pumpAndSettle();

      await tester.tap(_add);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('restaurant-addon-missing-sauce')),
        findsOneWidget,
      );
      expect(harness.cart.adds, isEmpty);

      await tester.tap(find.byKey(const ValueKey('restaurant-addon-qatiq')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('restaurant-addon-non')));
      await tester.pump();
      // 30 000 + 2 000 (qatiq) + 3 000 (non).
      expect(_total('35\u00a0000'), findsOneWidget);

      // multiple guruhda max=1: ikkinchisi tanlanmaydi.
      await tester.tap(find.byKey(const ValueKey('restaurant-addon-piyoz')));
      await tester.pump();
      expect(find.text('Tanlash chegarasiga yetdingiz'), findsOneWidget);
      expect(_total('35\u00a0000'), findsOneWidget);

      await tester.tap(_add);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final added = harness.cart.adds.single;
      expect(added.configuration.addons.map((a) => a.id), ['qatiq', 'non']);
      expect(added.quantity, 1);
    },
  );

  testWidgets('majburiy guruhda mavjud optsiya yo\'q — tugma o\'chiq', (
    tester,
  ) async {
    await _mount(tester, home: (context) => _opener(context, _broken));
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('restaurant-dish-unsatisfiable')),
      findsOneWidget,
    );
    expect(_addButton(tester).onPressed, isNull);
    expect(
      find.byKey(const ValueKey('restaurant-dish-increase')),
      findsNothing,
    );
  });

  testWidgets('rasm bosilsa to\'liq ekran ko\'rgich ochiladi', (tester) async {
    await _mount(
      tester,
      home: (context) => _opener(
        context,
        restaurantDish('photo', 'Somsa', category: _category),
      ),
      configure: (api) => api.dishes.add(
        ProductSummary(
          id: 'photo',
          name: 'Somsa',
          description: '',
          price: '8000.00',
          imageUrl: 'https://image.test/somsa.jpg',
          unit: 'dona',
          isPurchasable: true,
          storeTypeWire: 'restaurant',
          variants: const [],
          category: _category,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('restaurant-dish-photo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ProductPhotoViewer), findsOneWidget);
  });

  testWidgets('bir nechta rasm yonga suriladi, belgi ko\'rgichni ochadi', (
    tester,
  ) async {
    await _mount(
      tester,
      home: (context) => _opener(context, _plain),
      configure: (api) => api.images['plain'] = const [
        'https://image.test/1.jpg',
        'https://image.test/2.jpg',
        'https://image.test/3.jpg',
      ],
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    final pager = find.byKey(const ValueKey('restaurant-dish-photos'));
    expect(pager, findsOneWidget);
    expect(find.byKey(const ValueKey('restaurant-dish-zoom')), findsOneWidget);
    await tester.drag(pager, const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<PageView>(pager).controller!.page, 1);

    await tester.tap(find.byKey(const ValueKey('restaurant-dish-zoom')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final viewer = tester.widget<ProductPhotoViewer>(
      find.byType(ProductPhotoViewer),
    );
    expect(viewer.photos, hasLength(3));
    expect(viewer.initialIndex, 1);
  });

  testWidgets('bitta rasmda suriladigan galereya yo\'q', (tester) async {
    await _mount(tester, home: (context) => _opener(context, _plain));
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('restaurant-dish-photos')), findsNothing);
  });

  testWidgets('havola orqali taom sahifasi ochiladi va qo\'shadi', (
    tester,
  ) async {
    final harness = await _mount(
      tester,
      home: (context) => const RestaurantDishPage(productId: 'plain'),
    );

    expect(find.byType(OfiyatBackground), findsOneWidget);
    expect(find.text('Lagmon'), findsOneWidget);
    await tester.tap(_add);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(harness.cart.adds.single.configuration.productId, 'plain');
    expect(find.text('Mahsulot savatga qo‘shildi'), findsOneWidget);
  });

  group('havoladan ochilgan taom: xabardagi «Savatga o\'tish»', () {
    Future<_Harness> addDish(WidgetTester tester) async {
      final harness = await _mount(
        tester,
        routed: true,
        home: (context) => const RestaurantDishPage(productId: 'plain'),
      );
      await tester.tap(_add);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Mahsulot savatga qo‘shildi'), findsOneWidget);
      return harness;
    }

    testWidgets('bosilsa savat ochiladi va yoziladi', (tester) async {
      final harness = await addDish(tester);
      await tester.tap(find.text('Savatga o‘tish'));
      await tester.pumpAndSettle();
      expect(find.text('SAVAT'), findsOneWidget);
      final tap = harness.container
          .read(interactionTrackerProvider)
          .pending
          .singleWhere((e) => e['name'] == 'tap');
      expect(tap['props'], {
        'button': 'added_cart',
        'store_type': 'restaurant',
      });
    });

    testWidgets('bosilmasa xabar o\'zi yopiladi', (tester) async {
      await addDish(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Mahsulot savatga qo‘shildi'), findsNothing);
    });
  });
}
