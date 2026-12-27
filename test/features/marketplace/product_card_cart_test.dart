import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/core/ui/theme/xozmak_theme.dart';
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

/// Xozmak mahsuloti ombor qoldig'i bilan (`stock_left`).
ProductSummary _stockProduct(int stockLeft, {bool purchasable = true}) =>
    ProductSummary.fromJson({
      'id': 'product-1',
      'name': 'Temir choynak',
      'description': '',
      'price': '15000.00',
      'main_image': null,
      'unit_display': 'dona',
      'is_purchasable': purchasable,
      'store_type': 'household',
      'stock_left': stockLeft,
      'variants': <Map<String, dynamic>>[],
    });

CartData _cart(int quantity, {ProductSummary? product}) => CartData(
  id: 'cart-1',
  storeTypeWire: 'household',
  items: quantity == 0
      ? const []
      : [
          CartItem(
            id: 'line-1',
            product: product ?? _product,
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
    bool marketplace = false,
    double scale = 1,
    Locale locale = const Locale('uz'),
    ProductSummary? product,
  }) async {
    final shown = product ?? _product;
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
                      gridDelegate: ProductCard.browsingGridDelegate(
                        context,
                        spacing: 8,
                        hasStockLine: shown.stockLeft != null,
                        marketplace: marketplace,
                      ),
                      children: [
                        ProductCard(
                          key: const ValueKey('browse-card'),
                          product: shown,
                          storeType: StoreType.household,
                          browsingLayout: true,
                          marketplace: marketplace,
                        ),
                      ],
                    ),
                  )
                : Center(
                    child: SizedBox(
                      width: 180,
                      height: 310,
                      child: ProductCard(
                        product: shown,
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

  testWidgets('Xozmak price, discount and mint cart button fit at 200%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cartApi = _MockCartApi();
    when(() => cartApi.fetch('household')).thenAnswer((_) async => _cart(0));
    await pumpCard(
      tester,
      cartApi: cartApi,
      browsing: true,
      marketplace: true,
      scale: 2,
    );
    final badge = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('xozmak-discount-product-1')),
    );
    expect((badge.decoration as BoxDecoration).color, XozmakTheme.sun);
    expect(find.text('−31%'), findsOneWidget);
    final add = find.byKey(const ValueKey('product-card-buy-product-1'));
    final price = find.byKey(const ValueKey('browse-price-product-1'));
    expect(tester.getRect(add).top, greaterThan(tester.getRect(price).bottom));
    expect(tester.getRect(add).height, greaterThanOrEqualTo(48));
    final button = tester.widget<FilledButton>(add);
    expect(button.style?.backgroundColor?.resolve({}), XozmakTheme.soft);
    expect(button.style?.foregroundColor?.resolve({}), XozmakTheme.ink);
    expect(tester.takeException(), isNull);
  });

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

  testWidgets(
    'ixcham kartada katta shriftda ham narx va tugma kesilmaydi (130%)',
    (tester) async {
      final cartApi = _MockCartApi();
      when(() => cartApi.fetch('household')).thenAnswer((_) async => _cart(0));
      final favoritesApi = _MockFavoritesApi();
      when(
        () => favoritesApi.fetch(),
      ).thenAnswer((_) async => <FavoriteEntry>[]);
      final pricey = ProductSummary.fromJson({
        'id': 'p-big',
        'name': 'Achchiq gosht',
        'price': '1250000.00',
        'is_purchasable': true,
        'store_type': 'household',
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsStoreProvider.overrideWithValue(_reliabilityPrefs),
            apiLangProvider.overrideWithValue('uz'),
            cartApiProvider.overrideWithValue(cartApi),
            favoritesApiProvider.overrideWithValue(favoritesApi),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            locale: const Locale('uz'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            // Bosh sahifa "Siz uchun" qatoridagi karta kengligi (~113 dp).
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 113,
                  height: 330,
                  child: ProductCard(
                    product: pricey,
                    storeType: StoreType.household,
                    compact: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Narx va tugma yozuvi to'liq (ellipsis yo'q) — sig'guncha kichrayadi.
      final price = tester.widget<Text>(
        find.textContaining(RegExp(r'1\s250\s000')),
      );
      expect(price.overflow, isNot(TextOverflow.ellipsis));
      final buy = tester.widget<Text>(find.text('Savatga'));
      expect(buy.overflow, isNot(TextOverflow.ellipsis));
    },
  );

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

    expect(find.text('Savatga'), findsOneWidget);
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
    // Rasm soni belgisi kartochkada yo'q (galereya mahsulot sahifasida).
    expect(
      find.byKey(const ValueKey('product-card-image-count-product-1')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('product-card-buy-product-1')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('Mahsulot savatga qo‘shildi'), findsOneWidget);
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
    expect(find.text('Savatga'), findsOneWidget);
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

    expect(find.text('Mahsulot savatga qo‘shildi'), findsNothing);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Savatga'), findsOneWidget);
  });

  IconButton stepperPlus(WidgetTester tester) => tester.widget<IconButton>(
    find.descendant(
      of: find.byKey(const ValueKey('product-card-stepper-product-1')),
      matching: find.widgetWithIcon(IconButton, Icons.add),
    ),
  );

  testWidgets(
    'Xozmak: "Qoldiq: 3 ta" ko‘rinadi, qoldiqqa yetganda "+" o‘chadi',
    (tester) async {
      final product = _stockProduct(3);
      final cartApi = _MockCartApi();
      var quantity = 2;
      when(
        () => cartApi.fetch('household'),
      ).thenAnswer((_) async => _cart(quantity, product: product));
      when(() => cartApi.updateQuantity('line-1', any())).thenAnswer((
        call,
      ) async {
        quantity = call.positionalArguments[1] as int;
      });

      await pumpCard(tester, cartApi: cartApi, product: product);
      expect(find.text('Qoldiq: 3 ta'), findsOneWidget);
      expect(stepperPlus(tester).onPressed, isNotNull);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      verify(() => cartApi.updateQuantity('line-1', 3)).called(1);
      expect(stepperPlus(tester).onPressed, isNull);

      // O'chiq "+" so'rov ham, xato snackbar ham bermaydi; "−" ishlaydi.
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      verifyNever(() => cartApi.updateQuantity('line-1', 4));
      expect(find.byType(SnackBar), findsNothing);
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      verify(() => cartApi.updateQuantity('line-1', 2)).called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('qoldiq 0: «Tugadi» pardasi, xarid tugmasi o‘chiq', (
    tester,
  ) async {
    // Server is_purchasable=false yuborishi kerak; true kelsa ham 0 qoldiq
    // sotib olinmaydi.
    final product = _stockProduct(0);
    final cartApi = _MockCartApi();
    when(() => cartApi.fetch('household')).thenAnswer((_) async => _cart(0));

    await pumpCard(tester, cartApi: cartApi, product: product);
    expect(find.text('Tugadi'), findsOneWidget);
    expect(find.text('Hozir xarid qilib bo‘lmaydi'), findsNothing);
    expect(find.textContaining('Qoldiq'), findsNothing);
    final buy = tester.widget<FilledButton>(
      find.byKey(const ValueKey('product-card-buy-product-1')),
    );
    expect(buy.onPressed, isNull);
    verifyNever(
      () => cartApi.addItem(
        storeType: any(named: 'storeType'),
        configuration: any(named: 'configuration'),
        quantity: any(named: 'quantity'),
        idempotencyKey: any(named: 'idempotencyKey'),
      ),
    );
  });

  for (final (size, locale) in [
    (const Size(320, 640), const Locale('uz')),
    (const Size(800, 360), const Locale('ru')),
  ]) {
    testWidgets(
      'qoldiq qatori bilan browsing karta 200% da sig‘adi: $size / $locale',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Kam qoldiq (<= 5) — qator ko'rinadi.
        final product = _stockProduct(3);
        final cartApi = _MockCartApi();
        var quantity = 0;
        when(
          () => cartApi.fetch('household'),
        ).thenAnswer((_) async => _cart(quantity, product: product));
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
          product: product,
        );
        final stock = find.byKey(
          const ValueKey('product-stock-left-product-1'),
        );
        final price = find.byKey(const ValueKey('browse-price-product-1'));
        final plus = find.byKey(const ValueKey('product-card-buy-product-1'));
        expect(stock, findsOneWidget);
        expect(
          tester.getTopLeft(stock).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(price).dy),
        );
        await tester.ensureVisible(plus);
        await tester.pumpAndSettle();
        expect(tester.getSize(plus), const Size.square(48));
        await tester.tap(plus);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('product-card-stepper-product-1')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
