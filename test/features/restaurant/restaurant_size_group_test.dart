import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/restaurant_dish_sheet.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/widgets/restaurant_cart_line.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/widgets/restaurant_dish_card.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/widgets/restaurant_menu_layout.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

final _osh = restaurantCategory('osh', 'Oshlar');

List<ProductSummary> _achchiq({bool kiloSoldOut = false}) =>
    sizeGroupDishes('g-achchiq', 'Achchiq osh', [
      sizeMember(
        restaurantDish(
          'small',
          'Achchiq osh 0.7',
          category: _osh,
          price: '40000.00',
        ),
        '0.7 porsiya',
        grams: 300,
      ),
      sizeMember(
        restaurantDish(
          'plain',
          'Achchiq osh',
          category: _osh,
          price: '50000.00',
        ),
        '1 porsiya',
        grams: 450,
      ),
      sizeMember(
        restaurantDish(
          'kilo',
          'Achchiq osh 1kg',
          category: _osh,
          price: '100000.00',
          soldOut: kiloSoldOut,
        ),
        '1 kg',
        grams: 1000,
      ),
    ], defaultId: 'plain');

class _Harness {
  _Harness(this.cart, this.dishes);
  final FakeRestaurantCartApi cart;
  final List<ProductSummary> dishes;

  ProductSummary dish(String id) => dishes.firstWhere((dish) => dish.id == id);
}

Future<_Harness> _mount(
  WidgetTester tester, {
  required Widget Function(BuildContext context, List<ProductSummary> dishes)
  home,
  bool kiloSoldOut = false,
}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final dishes = _achchiq(kiloSoldOut: kiloSoldOut);
  final catalog = FakeRestaurantCatalogApi(dishes);
  final cart = FakeRestaurantCartApi(dishes);
  final container = ProviderContainer(
    overrides: [
      prefsStoreProvider.overrideWithValue(prefs),
      apiLangProvider.overrideWithValue('uz'),
      authControllerProvider.overrideWith(_Auth.new),
      catalogApiProvider.overrideWithValue(catalog),
      cartApiProvider.overrideWithValue(cart),
    ],
  );
  addTearDown(container.dispose);
  final cartProvider = cartControllerProvider(StoreType.restaurant);
  final subscription = container.listen(cartProvider, (_, _) {});
  addTearDown(subscription.close);
  await container.read(cartProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('uz'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(builder: (context) => home(context, dishes)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(cart, dishes);
}

Widget _opener(BuildContext context, ProductSummary dish) => Center(
  child: TextButton(
    key: const ValueKey('open'),
    onPressed: () => showRestaurantDishSheet(context, dish),
    child: const Text('open'),
  ),
);

Finder get _add => find.byKey(const ValueKey('restaurant-dish-add'));
Finder _total(String amount) =>
    find.descendant(of: _add, matching: find.text('$amount so‘m'));
Finder _size(String id) => find.byKey(ValueKey('restaurant-size-$id'));

void main() {
  testWidgets('karta: guruh nomi, «…dan» narx, o‘lchamlar soni; «+» oynani '
      'ochadi', (tester) async {
    final harness = await _mount(
      tester,
      home: (context, dishes) {
        final layout = RestaurantMenuLayout.compute(
          width: 400,
          textTheme: Theme.of(context).textTheme,
          textScaler: TextScaler.noScaling,
        );
        final dish = dishes.firstWhere((dish) => dish.id == 'plain');
        return Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: layout.cardWidth,
            child: RestaurantDishCard(
              dish: dish,
              layout: layout,
              nameLines: 1,
              onOpen: () => showRestaurantDishSheet(context, dish),
            ),
          ),
        );
      },
    );

    expect(find.text('Achchiq osh'), findsOneWidget);
    expect(find.text('40 000 so‘mdan'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('restaurant-dish-sizes-plain')),
        matching: find.text('3 o‘lcham'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('restaurant-add-plain')));
    await tester.pumpAndSettle();
    expect(find.byType(RestaurantDishBody), findsOneWidget);
    expect(harness.cart.adds, isEmpty);
  });

  testWidgets('oyna: o‘lchamlar ro‘yxati, tanlangani savatga ketadi, '
      'soni saqlanadi', (tester) async {
    final harness = await _mount(
      tester,
      home: (context, dishes) =>
          _opener(context, dishes.firstWhere((dish) => dish.id == 'plain')),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    expect(_size('small'), findsOneWidget);
    expect(_size('plain'), findsOneWidget);
    expect(_size('kilo'), findsOneWidget);
    expect(find.text('≈ 450 g'), findsOneWidget);
    // 1 kg narxi va «Foydali» ko‘rsatilmaydi (restoran so‘rovi).
    expect(find.textContaining('1 kg ≈'), findsNothing);
    expect(find.text('Foydali'), findsNothing);
    expect(_total('50 000'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('restaurant-dish-increase')));
    await tester.pump();
    expect(_total('100 000'), findsOneWidget);

    await tester.tap(_size('small'));
    await tester.pumpAndSettle();
    expect(_total('80 000'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('restaurant-dish-title')))
          .data,
      'Achchiq osh',
    );

    await tester.tap(_add);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(harness.cart.adds.single.configuration.productId, 'small');
    expect(harness.cart.adds.single.quantity, 2);
  });

  testWidgets('tugagan o‘lcham tanlanmaydi', (tester) async {
    final harness = await _mount(
      tester,
      kiloSoldOut: true,
      home: (context, dishes) =>
          _opener(context, dishes.firstWhere((dish) => dish.id == 'plain')),
    );
    await tester.tap(find.byKey(const ValueKey('open')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: _size('kilo'), matching: find.text('Tugadi')),
      findsOneWidget,
    );
    await tester.ensureVisible(_size('kilo'));
    await tester.pumpAndSettle();
    await tester.tap(_size('kilo'));
    await tester.pumpAndSettle();
    expect(_total('50 000'), findsOneWidget);

    await tester.tap(_add);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(harness.cart.adds.single.configuration.productId, 'plain');
  });

  testWidgets('to‘g‘ridan-to‘g‘ri sahifa (menyusiz): o‘lcham almashadi', (
    tester,
  ) async {
    final harness = await _mount(
      tester,
      home: (context, _) => const RestaurantDishPage(productId: 'kilo'),
    );

    expect(_size('kilo'), findsOneWidget);
    expect(_total('100 000'), findsOneWidget);
    await tester.tap(_size('small'));
    await tester.pumpAndSettle();
    expect(_total('40 000'), findsOneWidget);

    await tester.tap(_add);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(harness.cart.adds.single.configuration.productId, 'small');
  });

  testWidgets('savat qatori: guruh nomi va o‘lcham', (tester) async {
    await _mount(
      tester,
      home: (context, dishes) => SingleChildScrollView(
        child: RestaurantCartLine(
          item: FakeRestaurantCartApi(
            dishes,
          ).line(dishes.firstWhere((dish) => dish.id == 'small'), 1),
        ),
      ),
    );
    expect(find.text('Achchiq osh · 0.7 porsiya'), findsOneWidget);
  });
}
