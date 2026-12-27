import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/catalog_api.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/home/data/home_models.dart';
import 'package:beshkashtan_customer/features/home/domain/home_controller.dart';
import 'package:beshkashtan_customer/features/search/domain/search_controller.dart';
import 'package:beshkashtan_customer/features/search/presentation/search_screen.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockCartApi extends Mock implements CartApi {}

class _FakeSearchController extends ProductSearchController {
  _FakeSearchController(this.initial);

  final SearchState initial;
  String? latestQuery;
  int loads = 0;

  @override
  SearchState build() => initial;

  @override
  Future<void> search(String query) async {
    latestQuery = query;
    if (query.trim().isEmpty) state = const SearchState();
  }

  @override
  Future<void> loadMore() async {
    loads++;
    state = state.copyWith(items: [_product], nextUrl: () => null);
  }
}

class _FakeHome extends HomeController {
  @override
  Future<HomeData> build() async => const HomeData(
    banners: [],
    storeHub: [
      StoreHubItem(
        storeType: StoreType.shashlik,
        storeTypeWire: 'shashlik',
        label: 'Shashlik marenovka',
        subtitle: '',
        imageUrl: null,
        accentColor: null,
        sortOrder: 1,
      ),
    ],
  );
}

const _product = ProductSummary(
  id: 'product-1',
  name: 'Mol go‘shti marinovka, 1 kg',
  description: '',
  price: '89000',
  imageUrl: null,
  unit: 'dona',
  isPurchasable: true,
  storeTypeWire: 'shashlik',
  variants: [],
);

void main() {
  Future<_FakeSearchController> pumpSearch(
    WidgetTester tester,
    SearchState state, {
    bool homeLoaded = false,
    String? store,
    CatalogOptions options = defaultCatalogOptions,
  }) async {
    final cartApi = _MockCartApi();
    when(() => cartApi.fetch(any())).thenAnswer(
      (invocation) async =>
          CartData.empty(invocation.positionalArguments.first as String),
    );
    late _FakeSearchController fake;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cartApiProvider.overrideWithValue(cartApi),
          searchControllerProvider.overrideWith(() {
            fake = _FakeSearchController(state)
              ..store = store
              ..options = options;
            return fake;
          }),
          if (homeLoaded) homeControllerProvider.overrideWith(_FakeHome.new),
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
          // Ilovada bosh sahifa doim qidiruvdan oldin yuklangan bo'ladi.
          home: Consumer(
            builder: (context, ref, _) {
              if (homeLoaded) ref.watch(homeControllerProvider);
              return const SearchScreen();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('quick price sorting keeps query, store and budget', (
    tester,
  ) async {
    final controller = await pumpSearch(
      tester,
      const SearchState(searched: true, query: 'mol', items: [_product]),
      store: 'shashlik',
      options: (
        order: CatalogOrder.standard,
        discounted: true,
        inStock: true,
        minPrice: 50000,
        maxPrice: 100000,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('household-filter-cheapest')));
    await tester.pumpAndSettle();
    expect(controller.latestQuery, 'mol');
    expect(controller.store, 'shashlik');
    expect(controller.options, (
      order: CatalogOrder.cheapest,
      discounted: true,
      inStock: true,
      minPrice: 50000,
      maxPrice: 100000,
    ));
  });

  testWidgets('an empty first page does not strand later matches', (
    tester,
  ) async {
    final controller = await pumpSearch(
      tester,
      const SearchState(searched: true, query: 'mol', nextUrl: '/second'),
    );
    expect(controller.loads, 1);
    expect(find.text(_product.name), findsOneWidget);
  });

  testWidgets(
    'natija compact qator, narx, store va miqdor tanlash tugmasi bilan chiqadi',
    (tester) async {
      await pumpSearch(
        tester,
        const SearchState(items: [_product], searched: true, query: 'mol'),
      );

      expect(find.text('Natijalar 1'), findsOneWidget);
      expect(find.text('Mol go‘shti marinovka, 1 kg'), findsOneWidget);
      expect(find.text('Shashlik'), findsWidgets);
      expect(find.text('89\u00a0000 so‘m / dona'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('search-configure-product-1')),
        findsOneWidget,
      );
      expect(find.byType(GridView), findsNothing);
      expect(
        find.byKey(const ValueKey('search-missing-product-cta')),
        findsOneWidget,
      );
    },
  );

  testWidgets('do‘kon nomi bosh sahifadagi kartochka nomi bilan chiqadi', (
    tester,
  ) async {
    await pumpSearch(
      tester,
      const SearchState(items: [_product], searched: true, query: 'mol'),
      homeLoaded: true,
    );

    expect(find.text('Shashlik marenovka'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(InkWell),
        matching: find.text('Shashlik marenovka'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('350 ms debounce va clear qidiruvni tozalaydi', (tester) async {
    final fake = await pumpSearch(tester, const SearchState());
    final field = find.byKey(const ValueKey('global-search-field'));

    await tester.enterText(field, 'marinovka');
    await tester.pump(const Duration(milliseconds: 349));
    expect(fake.latestQuery, isNull);
    await tester.pump(const Duration(milliseconds: 1));
    expect(fake.latestQuery, 'marinovka');

    await tester.tap(find.byKey(const ValueKey('global-search-clear')));
    await tester.pump();
    expect(fake.latestQuery, '');
    expect(find.byKey(const ValueKey('global-search-clear')), findsNothing);
  });
}
