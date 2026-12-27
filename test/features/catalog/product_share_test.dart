import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/platform/product_link_bridge.dart';
import 'package:beshkashtan_customer/core/routing/app_router.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/catalog_api.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:beshkashtan_customer/features/catalog/domain/product_share.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/product_detail_screen.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/shared_product_bootstrap.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/product_share_button.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_recommendations_api.dart';

class _MockCatalogApi extends Mock implements CatalogApi {}

class _MockCartApi extends Mock implements CartApi {}

const _id = '0b6d3c1e-52a4-4f0e-9d1b-7a2c5e8f9a10';
const _otherId = '11111111-2222-4333-8444-555555555555';

ProductDetail _detail(String id, {String store = 'household'}) => ProductDetail(
  product: ProductSummary.fromJson({
    'id': id,
    'name': 'Elektr choynak',
    'description': '',
    'price': '120000.00',
    'unit_display': 'dona',
    'is_purchasable': true,
    'store_type': store,
    'variants': <Map<String, dynamic>>[],
  }),
  images: const [],
  addonGroups: const [],
  relatedProducts: const [],
);

class _Bridge implements ProductLinkBridge {
  _Bridge({this.referrer});

  final links = StreamController<String>.broadcast();
  String? referrer;
  var referrerReads = 0;

  Future<void> dispose() => links.close();

  @override
  Stream<String> get productIds => links.stream;

  @override
  Future<String?> takeInstallReferrer() async {
    referrerReads++;
    final value = referrer;
    referrer = null;
    return value;
  }
}

class _Auth extends AuthController {
  _Auth(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void finishCheck() => state = const AuthState.unauthenticated();
}

void main() {
  group('ProductShareLink', () {
    test('havola formati va matn', () {
      expect(
        ProductShareLink.uriFor(_id).toString(),
        'https://api.beshkashtan.uz/p/$_id',
      );
      expect(
        ProductShareLink.message(
          productId: _id,
          name: ' Elektr choynak ',
          price: '120 000 so‘m',
        ),
        'Elektr choynak — 120 000 so‘m\nhttps://api.beshkashtan.uz/p/$_id',
      );
      // Mahsulot hali yuklanmagan: faqat havola.
      expect(
        ProductShareLink.message(productId: _id),
        'https://api.beshkashtan.uz/p/$_id',
      );
    });

    test('havoladan faqat uuid qabul qilinadi', () {
      Uri uri(String path) => Uri.parse('https://api.beshkashtan.uz$path');
      expect(ProductShareLink.idFromUri(uri('/p/$_id')), _id);
      expect(ProductShareLink.idFromUri(uri('/p/$_id/')), _id);
      expect(ProductShareLink.idFromUri(uri('/p/${_id.toUpperCase()}')), _id);
      expect(ProductShareLink.idFromUri(uri('/p/123')), isNull);
      expect(ProductShareLink.idFromUri(uri('/p/$_id/extra')), isNull);
      expect(ProductShareLink.idFromUri(uri('/app/')), isNull);
      expect(ProductShareLink.normalizeId('../../auth/logout'), isNull);
    });

    test('install referrer satridan id ajratiladi', () {
      expect(ProductShareLink.idFromInstallReferrer('share_product=$_id'), _id);
      expect(
        ProductShareLink.idFromInstallReferrer(
          'utm_source=google-play&share_product%3D$_id&utm_medium=organic',
        ),
        isNull,
        reason: 'kalit=qiymat juftligi bo‘lmagan bo‘lak e’tiborga olinmaydi',
      );
      expect(
        ProductShareLink.idFromInstallReferrer(
          'utm_source=x&share_product=$_id&utm_medium=y',
        ),
        _id,
      );
      // Oddiy (havolasiz) o'rnatish.
      expect(
        ProductShareLink.idFromInstallReferrer(
          'utm_source=google-play&utm_medium=organic',
        ),
        isNull,
      );
      expect(
        ProductShareLink.idFromInstallReferrer('share_product=abc'),
        isNull,
      );
      expect(ProductShareLink.idFromInstallReferrer(null), isNull);
    });
  });

  testWidgets('mahsulot sahifasidagi tugma nom, narx va havolani ulashadi', (
    tester,
  ) async {
    final catalogApi = _MockCatalogApi();
    final cartApi = _MockCartApi();
    when(
      () => catalogApi.fetchDetail(_id),
    ).thenAnswer((_) async => _detail(_id));
    when(
      () => cartApi.fetch('household'),
    ).thenAnswer((_) async => CartData.empty('household'));
    final shared = <String>[];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiLangProvider.overrideWithValue('uz'),
          catalogApiProvider.overrideWithValue(catalogApi),
          cartApiProvider.overrideWithValue(cartApi),
          recommendationsApiProvider.overrideWithValue(
            FakeRecommendationsApi(),
          ),
          productSharerProvider.overrideWithValue((text, {origin}) async {
            shared.add(text);
          }),
        ],
        child: const MaterialApp(
          locale: Locale('uz'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: ProductDetailScreen(
            storeType: StoreType.household,
            productId: _id,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final button = find.byKey(const ValueKey('product-share-button'));
    expect(button, findsOneWidget);
    expect(find.byTooltip('Ulashish'), findsOneWidget);
    await tester.tap(button);
    await tester.pump();

    expect(shared, [
      'Elektr choynak — 120\u00a0000 so‘m\nhttps://api.beshkashtan.uz/p/$_id',
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  group('SharedProductBootstrap', () {
    late _MockCatalogApi catalogApi;
    late _Bridge bridge;
    late GoRouter router;
    late _Auth auth;

    Future<void> pump(
      WidgetTester tester, {
      AuthState initial = const AuthState.unauthenticated(),
      String? referrer,
      void Function(_MockCatalogApi api)? stub,
    }) async {
      catalogApi = _MockCatalogApi();
      stub?.call(catalogApi);
      bridge = _Bridge(referrer: referrer);
      addTearDown(bridge.dispose);
      router = GoRouter(
        initialLocation: initial.isCheckingSession ? Routes.splash : '/',
        routes: [
          GoRoute(
            path: Routes.splash,
            builder: (_, _) => const Scaffold(body: Text('SPLASH')),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('HOME')),
          ),
          GoRoute(
            path: '/store/:wire/catalog/product/:id',
            builder: (_, state) => Scaffold(
              body: Text(
                'PRODUCT ${state.pathParameters['wire']} '
                '${state.pathParameters['id']}',
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authControllerProvider.overrideWith(() => auth = _Auth(initial)),
            catalogApiProvider.overrideWithValue(catalogApi),
            productLinkBridgeProvider.overrideWithValue(bridge),
            appRouterProvider.overrideWithValue(router),
            recommendationsApiProvider.overrideWithValue(
              FakeRecommendationsApi(),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('uz'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            builder: (context, child) =>
                SharedProductBootstrap(child: child ?? const SizedBox.shrink()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// «Faollik»ka yozilgan `link_open` hodisalarining props'lari.
    List<Object?> linkOpens(WidgetTester tester) => [
      for (final event in ProviderScope.containerOf(
        tester.element(find.byType(SharedProductBootstrap)),
      ).read(interactionTrackerProvider).pending)
        if (event['name'] == 'link_open') event['props'],
    ];

    testWidgets('havola joriy ekran ustiga mahsulotni ochadi', (tester) async {
      await pump(tester);
      when(
        () => catalogApi.fetchDetail(_id),
      ).thenAnswer((_) async => _detail(_id, store: 'meat'));

      bridge.links.add(_id.toUpperCase());
      await tester.pumpAndSettle();

      expect(find.text('PRODUCT meat $_id'), findsOneWidget);
      expect(linkOpens(tester), [
        {'product_id': _id, 'via': 'app_link'},
      ]);
      // Push: «orqaga» mijoz turgan joyga qaytaradi.
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('havola mahsulot javobidan keyin yoziladi', (tester) async {
      await pump(tester);
      final answer = Completer<ProductDetail>();
      when(() => catalogApi.fetchDetail(_id)).thenAnswer((_) => answer.future);
      bridge.links.add(_id);
      await tester.pumpAndSettle();
      // Shu orada `resumed` kelib, yangi tashrif boshlanadi.
      expect(linkOpens(tester), isEmpty);
      answer.complete(_detail(_id));
      await tester.pumpAndSettle();
      expect(linkOpens(tester), hasLength(1));
    });

    testWidgets('uuid bo‘lmagan qiymat serverga yuborilmaydi', (tester) async {
      await pump(tester);
      bridge.links.add('../../auth/logout');
      bridge.links.add('123');
      await tester.pumpAndSettle();

      verifyNever(() => catalogApi.fetchDetail(any()));
      expect(find.text('HOME'), findsOneWidget);
      expect(linkOpens(tester), isEmpty);
    });

    testWidgets('sessiya tekshirilayotganda kutadi, keyin ochadi', (
      tester,
    ) async {
      await pump(tester, initial: const AuthState.checking());
      when(
        () => catalogApi.fetchDetail(_id),
      ).thenAnswer((_) async => _detail(_id));

      bridge.links.add(_id);
      await tester.pumpAndSettle();
      verifyNever(() => catalogApi.fetchDetail(any()));
      expect(find.text('SPLASH'), findsOneWidget);
      expect(linkOpens(tester), isEmpty);

      auth.finishCheck();
      router.go('/');
      await tester.pumpAndSettle();

      expect(find.text('PRODUCT household $_id'), findsOneWidget);
      expect(linkOpens(tester), hasLength(1));
    });

    testWidgets('o‘rnatishdan keyin install referrer mahsulotni ochadi', (
      tester,
    ) async {
      await pump(
        tester,
        referrer: 'utm_source=share&share_product=$_otherId',
        stub: (api) => when(
          () => api.fetchDetail(_otherId),
        ).thenAnswer((_) async => _detail(_otherId, store: 'grocery')),
      );

      expect(find.text('PRODUCT grocery $_otherId'), findsOneWidget);
      expect(bridge.referrerReads, 1);
      expect(linkOpens(tester), [
        {'product_id': _otherId, 'via': 'install'},
      ]);
    });

    testWidgets('topilmagan mahsulot: xabar chiqadi, ekran o‘zgarmaydi', (
      tester,
    ) async {
      await pump(tester);
      when(
        () => catalogApi.fetchDetail(_id),
      ).thenThrow(const NotFoundFailure());

      bridge.links.add(_id);
      await tester.pumpAndSettle();

      expect(
        find.text('Mahsulot topilmadi yoki sotuvdan olingan.'),
        findsOneWidget,
      );
      expect(find.text('HOME'), findsOneWidget);
      // Odam havoladan kirgani mahsulot topilmasa ham yoziladi.
      expect(linkOpens(tester), hasLength(1));
    });
  });
}
