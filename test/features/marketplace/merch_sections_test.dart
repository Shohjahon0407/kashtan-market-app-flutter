import 'package:beshkashtan_customer/core/config/api_endpoints.dart';
import 'package:beshkashtan_customer/core/network/api_client.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/collection_products_controller.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/household_shelf.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Client extends Mock implements ApiClient {}

Map<String, dynamic> productJson(String id) => {
  'id': id,
  'name': 'Mahsulot $id',
  'price': '35000.00',
  'main_image': '/media/$id.jpg',
  'is_purchasable': true,
  'store_type': 'household',
  'store': {'id': 'store-1', 'name': 'Xozmak', 'store_type': 'household'},
  'category': {
    'id': 'category-1',
    'name': 'Isitgichlar',
    'store_type': 'household',
  },
};

ProductSummary product(String id) => ProductSummary.fromJson(productJson(id));

Map<String, dynamic> landingJson({List<Map<String, dynamic>>? sections}) => {
  'store': {'store_type': 'household', 'label': 'Xozmak', 'is_enabled': true},
  'categories': <Map<String, dynamic>>[],
  'stores': <Map<String, dynamic>>[],
  'featured_products': [productJson('featured-1')],
  'popular_products': [productJson('popular-1')],
  'promotions': [
    {
      'id': 'promo-1',
      'title': 'Aksiya',
      'description': '',
      'promotion_products': [
        {'product': productJson('promo-product')},
      ],
    },
  ],
  'sections': ?sections,
};

void main() {
  test(
    'collection filters unavailable items and stops before sold-out pages',
    () async {
      final client = _Client();
      when(
        () => client.get(Api.products, query: any(named: 'query')),
      ).thenAnswer(
        (_) async => {
          'results': [
            productJson('available'),
            {...productJson('sold'), 'is_sold_out': true},
            {...productJson('zero'), 'stock_left': 0},
            {...productJson('blocked'), 'in_review': true},
          ],
          'next': '/api/user/catalog/products/?cursor=sold',
          'next_phase': 'image_sold_out',
        },
      );
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          interactionTrackerProvider.overrideWithValue(
            InteractionTracker(send: (_) async {}),
          ),
        ],
      );
      addTearDown(container.dispose);
      final provider = collectionProductsProvider((
        storeType: StoreType.household,
        collectionId: 'sample',
      ));
      container.listen(provider, (_, _) {});
      final page = await container.read(provider.future);
      expect(page.items.map((p) => p.id), ['available']);
      expect(page.hasMore, isFalse);
    },
  );

  group('StoreLandingData.sections (server vitrinasi)', () {
    test('server bo‘limlari eski qat’iy bo‘limlar o‘rniga chiqadi', () {
      final landing = StoreLandingData.fromJson(
        landingJson(
          sections: [
            {
              'id': '12',
              'kind': 'season',
              'title': 'Uyni isitamiz',
              'subtitle': 'Isitgichlar va ko‘mir',
              'see_all': {'collection': '12'},
              'products': [productJson('a'), productJson('b')],
            },
            // Sarlavhasiz yoki bo‘sh bo‘lim tashlab yuboriladi.
            {
              'id': '13',
              'title': '',
              'products': [productJson('c')],
            },
            {
              'id': '14',
              'title': 'Bo‘sh',
              'products': <Map<String, dynamic>>[],
            },
          ],
        ),
      );

      expect(landing.sections.map((s) => s.id), [
        'merch-12',
        'promotion-promo-1',
      ]);
      final heat = landing.sections.first;
      expect(heat.isMerch, isTrue);
      expect(heat.title, 'Uyni isitamiz');
      expect(heat.subtitle, 'Isitgichlar va ko‘mir');
      expect(heat.collectionId, '12');
      expect(heat.products.map((p) => p.id), ['a', 'b']);
    });

    test('sections yo‘q yoki bo‘sh — eski bo‘limlar ishlaydi', () {
      for (final sections in [null, <Map<String, dynamic>>[]]) {
        final landing = StoreLandingData.fromJson(
          landingJson(sections: sections),
        );
        expect(landing.sections.map((s) => s.id), [
          'featured',
          'popular',
          'promotion-promo-1',
        ]);
        expect(landing.sections.first.isMerch, isFalse);
      }
    });
  });

  group('HouseholdShelf.collections', () {
    late AppLocalizations l10n;

    setUpAll(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('uz'));
    });

    List<ProductSection> merch(int count) => [
      for (var i = 0; i < count; i++)
        ProductSection(
          id: 'merch-$i',
          title: 'Bo‘lim $i',
          subtitle: 'Izoh $i',
          collectionId: '$i',
          products: [product('s$i-a'), product('s$i-b'), product('shared')],
        ),
    ];

    test(
      'server bo‘limlari 3 tadan ko‘p chiqadi, izoh va to‘plam saqlanadi',
      () {
        final shelves = HouseholdShelf.collections(l10n, merch(10), const []);

        expect(shelves, hasLength(HouseholdShelf.merchLimit));
        expect(shelves.first.title, 'Bo‘lim 0');
        expect(shelves.first.subtitle, 'Izoh 0');
        expect(shelves[4].collectionId, '4');
        // Bitta tovar faqat birinchi uchragan bo‘limda.
        expect(shelves.first.products.map((p) => p.id), contains('shared'));
        expect(shelves[1].products.map((p) => p.id), isNot(contains('shared')));
      },
    );

    test('eski bo‘limlar 3 ta bilan cheklanadi', () {
      final legacy = [
        for (final id in ['featured', 'discounted', 'popular', 'new'])
          ProductSection(
            id: id == 'discounted' ? 'promotion-x' : id,
            title: id == 'discounted' ? 'Aksiya' : '',
            products: [product('$id-a'), product('$id-b')],
          ),
      ];

      final shelves = HouseholdShelf.collections(l10n, legacy, const []);

      expect(shelves, hasLength(HouseholdShelf.legacyLimit));
      expect(shelves.first.collectionId, isNull);
    });
  });

  testWidgets('bo‘lim sarlavhasi: izoh va «Barchasi» tugmasi', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('uz'),
        supportedLocales: const [Locale('uz')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: ListView(
            children: [
              // 3 dan katta indeks ham ranglar ro‘yxatidan chiqib ketmaydi.
              HouseholdShelf(
                index: 7,
                section: const ProductSection(
                  id: 'merch-12',
                  title: 'Uyni isitamiz',
                  subtitle: 'Isitgichlar va ko‘mir',
                  collectionId: '12',
                  products: [],
                ),
                onSeeAll: () => opened++,
              ),
              const HouseholdShelf(
                index: 1,
                section: ProductSection(
                  id: 'popular',
                  title: 'Ommabop',
                  products: [],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Uyni isitamiz'), findsOneWidget);
    expect(find.text('Isitgichlar va ko‘mir'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('xozmak-shelf-all-popular')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('xozmak-shelf-all-merch-12')));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  test('to‘plam yo‘li sarlavhani query’da olib yuradi', () {
    expect(
      Routes.storeCollectionProducts('household', '12', title: 'Uyni isitamiz'),
      '/store/household/catalog/collection/12?title=Uyni+isitamiz',
    );
    expect(
      Routes.storeCollectionProducts('household', '12'),
      '/store/household/catalog/collection/12',
    );
  });
}
