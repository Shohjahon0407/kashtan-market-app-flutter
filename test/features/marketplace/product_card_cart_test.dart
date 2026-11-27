import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_card.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_image.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_image_magnifier.dart';
import 'package:beshkashtan_customer/features/favorites/data/favorite_models.dart';
import 'package:beshkashtan_customer/features/favorites/data/favorites_api.dart';
import 'package:beshkashtan_customer/features/favorites/domain/favorites_controller.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCartApi extends Mock implements CartApi {}

class _MockFavoritesApi extends Mock implements FavoritesApi {}

final _product = ProductSummary.fromJson({
  'id': 'product-1',
  'name': 'Temir choynak',
  'description': '',
  'price': '15000.00',
  'old_price': '22000.00',
  'main_image': null,
  'image_count': 2,
  'unit_display': 'dona',
  'is_purchasable': true,
  'store_type': 'household',
  'variants': <Map<String, dynamic>>[],
});

final _restaurantProduct = ProductSummary.fromJson({
  'id': 'dish-1',
  'name': "Lag'mon uyg'ur",
  'description': '',
  'price': '35000.00',
  'main_image': null,
  'unit_display': 'dona',
  'is_purchasable': true,
  'store_type': 'restaurant',
  'variants': <Map<String, dynamic>>[],
});

CartData _cart(int quantity) => CartData(
  id: 'cart-1',
  storeTypeWire: 'household',
  items: quantity == 0
      ? const []
      : [
          CartItem(
            id: 'line-1',
            product: _product,
            quantity: quantity,
            selectedAddons: const [],
            note: '',
            subtotal: '${15000 * quantity}.00',
          ),
        ],
  totalItems: quantity == 0 ? 0 : 1,
  totalQuantity: quantity,
  subtotal: '${15000 * quantity}.00',
);

late PrefsStore _reliabilityPrefs;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    _reliabilityPrefs = await PrefsStore.load();
  });
  setUpAll(() {
    registerFallbackValue(
      const CartConfiguration(productId: 'fallback-product'),
    );
  });

  Future<void> pumpCard(
    WidgetTester tester, {
    required CartApi cartApi,
    bool browsing = false,
    double scale = 1,
    Locale locale = const Locale('uz'),
  }) async {
    final favoritesApi = _MockFavoritesApi();
    when(() => favoritesApi.fetch()).thenAnswer((_) async => <FavoriteEntry>[]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsStoreProvider.overrideWithValue(_reliabilityPrefs),
          apiLangProvider.overrideWithValue('uz'),
          cartApiProvider.overrideWithValue(cartApi),
          favoritesApiProvider.overrideWithValue(favoritesApi),
        ],
        child: MaterialApp(
          theme: browsing ? AppTheme.light() : null,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Scaffold(
            body: browsing
                ? LayoutBuilder(
                    builder: (context, constraints) => GridView(
                      padding: const EdgeInsets.all(16),
                      gridDelegate: ProductCard.browsingGrid(
                        context,
                        width: constraints.maxWidth - 32,
                        spacing: 8,
                      ),
                      children: [
                        ProductCard(
                          key: const ValueKey('browse-card'),
                          product: _product,
                          storeType: StoreType.household,
                          browsingLayout: true,
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: SizedBox(
                      width: 180,
                      height: 310,
                      child: ProductCard(
                        product: _product,
                        storeType: StoreType.household,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final (size, locale) in [
    (const Size(320, 640), const Locale('uz')),
    (
      const Size(430, 800),
      const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
    ),
    (const Size(800, 360), const Locale('ru')),
  ]) {
    testWidgets(
      'browsing card keeps price and an accessible action at 200% on $size / $locale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final cartApi = _MockCartApi();
        var quantity = 0;
        when(
          () => cartApi.fetch('household'),
        ).thenAnswer((_) async => _cart(quantity));
        when(
          () => cartApi.addItem(
            storeType: 'household',
            configuration: any(named: 'configuration'),
            quantity: 1,
            idempotencyKey: any(named: 'idempotencyKey'),
          ),
        ).thenAnswer((_) async => quantity = 1);
        await pumpCard(
          tester,
          cartApi: cartApi,
          browsing: true,
          scale: 2,
          locale: locale,
        );
        final card = find.byKey(const ValueKey('browse-card'));
        final plus = find.byKey(const ValueKey('product-card-buy-product-1'));
        final price = find.byKey(const ValueKey('browse-price-product-1'));
        await tester.ensureVisible(plus);
        await tester.pumpAndSettle();
        final bounds = tester.getRect(card);
        expect(tester.getSize(plus), const Size.square(48));
        expect(
          tester.getTopLeft(plus).dy,
          greaterThan(tester.getBottomLeft(price).dy),
        );
        expect(
          tester.widget<ProductImageView>(find.byType(ProductImageView)).fit,
          BoxFit.contain,
        );
        await tester.tap(plus);
        await tester.pumpAndSettle();
        final stepper = find.byKey(
          const ValueKey('product-card-stepper-product-1'),
        );
        expect(tester.getSize(stepper).height, 48);
        expect(tester.getRect(card), bounds);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('oddiy restoran taomida plus bevosita savatga qo‘shadi', (
    tester,
  ) async {
    final cartApi = _MockCartApi();
    var quantity = 0;
    CartData restaurantCart() => CartData(
      id: 'restaurant-cart',
      storeTypeWire: 'restaurant',
      items: quantity == 0
          ? const []
          : [
              CartItem(
                id: 'dish-line-1',
                product: _restaurantProduct,
                quantity: quantity,
                selectedAddons: const [],
                note: '',
                subtotal: '${35000 * quantity}.00',
              ),
            ],
      totalItems: quantity == 0 ? 0 : 1,
      totalQuantity: quantity,
      subtotal: '${35000 * quantity}.00',
    );

    when(
      () => cartApi.fetch('restaurant'),
    ).thenAnswer((_) async => restaurantCart());
    when(
      () => cartApi.addItem(
        storeType: any(named: 'storeType'),
        configuration: any(named: 'configuration'),
        quantity: any(named: 'quantity'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => quantity = 1);

    final favoritesApi = _MockFavoritesApi();
    when(() => favoritesApi.fetch()).thenAnswer((_) async => <FavoriteEntry>[]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsStoreProvider.overrideWithValue(_reliabilityPrefs),
          apiLangProvider.overrideWithValue('uz'),
          cartApiProvider.overrideWithValue(cartApi),
          favoritesApiProvider.overrideWithValue(favoritesApi),
        ],
        child: MaterialApp(
          locale: const Locale('uz'),
          supportedLocales: const [Locale('uz')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 480,
                child: ProductCard(
                  product: _restaurantProduct,
                  storeType: StoreType.restaurant,
                  catalogStyle: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(_restaurantProduct.requiresConfiguration, isFalse);
    await tester.tap(find.byKey(const ValueKey('product-card-buy-dish-1')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    verify(
      () => cartApi.addItem(
        storeType: 'restaurant',
        configuration: any(named: 'configuration'),
        quantity: 1,
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).called(1);
    expect(
      find.byKey(const ValueKey('product-card-stepper-dish-1')),
      findsOneWidget,
    );
    // Restoranda sevimlilar yo'q — kartada yurakcha chiqmaydi.
    expect(find.byIcon(Icons.favorite_border), findsNothing);
  });

  testWidgets('Xarid qilish add, snackbar, stepper va delete oqimi ishlaydi', (
    tester,
  ) async {
    final cartApi = _MockCartApi();
    var quantity = 0;
    when(
      () => cartApi.fetch('household'),
    ).thenAnswer((_) async => _cart(quantity));
    when(
      () => cartApi.addItem(
        storeType: any(named: 'storeType'),
        configuration: any(named: 'configuration'),
        quantity: any(named: 'quantity'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenAnswer((_) async => quantity = 1);
    when(() => cartApi.updateQuantity('line-1', any())).thenAnswer((
      call,
    ) async {
      quantity = call.positionalArguments[1] as int;
    });
    when(() => cartApi.deleteItem('line-1')).thenAnswer((_) async {
      quantity = 0;
    });

    await pumpCard(tester, cartApi: cartApi);

    expect(find.text('Xarid qilish'), findsOneWidget);
    final photo = tester.widget<ProductImageView>(
      find.byType(ProductImageView),
    );
    expect(photo.fit, BoxFit.contain);
    // The custom magnifier builder renders the actual image, so its fit must
    // match too (setting only CachedNetworkImage.fit would not fix cropping).
    final magnifier =
        photo.imageBuilder!(
              tester.element(find.byType(ProductImageView)),
              const AssetImage('test-product.png'),
            )
            as ProductImageMagnifier;
    expect((magnifier.child as Image).fit, BoxFit.contain);
    expect(find.text('dona'), findsNothing);
    expect(
      find.byKey(const ValueKey('product-card-image-count-product-1')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('product-card-buy-product-1')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text("Tovar savatga qo'shildi"), findsOneWidget);
    expect(
      find.byKey(const ValueKey('product-card-stepper-product-1')),
      findsOneWidget,
    );
    expect(find.text('1'), findsOneWidget);
    verify(
      () => cartApi.addItem(
        storeType: 'household',
        configuration: any(named: 'configuration'),
        quantity: 1,
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).called(1);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('product-card-stepper-product-1')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.remove));
    await tester.pumpAndSettle();
    expect(find.text('Xarid qilish'), findsOneWidget);
    verify(() => cartApi.deleteItem('line-1')).called(1);
  });

  testWidgets('add xatosida success snackbar va stepper chiqmaydi', (
    tester,
  ) async {
    final cartApi = _MockCartApi();
    when(() => cartApi.fetch('household')).thenAnswer((_) async => _cart(0));
    when(
      () => cartApi.addItem(
        storeType: any(named: 'storeType'),
        configuration: any(named: 'configuration'),
        quantity: any(named: 'quantity'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    ).thenThrow(const ServerFailure('server yiqildi', 500));

    await pumpCard(tester, cartApi: cartApi);
    await tester.tap(find.byKey(const ValueKey('product-card-buy-product-1')));
    await tester.pumpAndSettle();

    expect(find.text("Tovar savatga qo'shildi"), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Xarid qilish'), findsOneWidget);
  });
}
