import 'dart:ui' show SemanticsAction;

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/ui/formatters/uzs.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ofiyat_background.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/restaurant_dish_sheet.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/restaurant_menu_screen.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:beshkashtan_customer/features/store/domain/store_landing_controller.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

final _first = restaurantCategory('first', '1-TAOMLAR');
final _osh = restaurantCategory('osh', 'Oshlar');
final _oshKg = restaurantCategory('osh-kg', 'Osh kg', parent: 'osh');
final _salad = restaurantCategory('salad', 'Salatlar');
final _empty = restaurantCategory('empty', 'Muzqaymoq');

List<ProductSummary> _menu() => [
  for (var i = 0; i < 6; i++)
    restaurantDish('first-$i', 'Shurva $i', category: _first),
  restaurantDish('lagmon', 'Lagmon', category: _first),
  for (var i = 0; i < 5; i++)
    restaurantDish('osh-$i', 'Palov $i', category: _oshKg),
  restaurantDish('sold', 'Chuchvara', category: _osh, soldOut: true),
  for (var i = 0; i < 6; i++)
    restaurantDish('salad-$i', 'Salat $i', category: _salad),
  restaurantDish('configured', 'Manti', category: _salad, configurable: true),
];

class _Harness {
  _Harness(this.catalog, this.cart);
  final FakeRestaurantCatalogApi catalog;
  final FakeRestaurantCartApi cart;
}

Future<_Harness> _mount(
  WidgetTester tester, {
  List<ProductSummary>? dishes,
  String? category,
  bool search = false,
  Size size = const Size(400, 800),
  double scale = 1,
  Locale locale = const Locale('uz'),
  List<StoreBanner> topBanners = const [],
  List<ProductSection> sections = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final menu = dishes ?? _menu();
  final catalog = FakeRestaurantCatalogApi(
    menu,
    addonGroups: {
      'configured': const [
        AddonGroup(
          id: 'sauce',
          name: 'Sous',
          selectionType: 'single',
          isRequired: true,
          minSelect: 1,
          maxSelect: 1,
          options: [
            AddonOption(
              id: 'ketchup',
              name: 'Ketchup',
              price: '0',
              isAvailable: true,
            ),
          ],
        ),
      ],
    },
  );
  final cart = FakeRestaurantCartApi(menu);
  // Use the actual deployed paths, including the restaurant catalog branch.
  final appRouter = GoRouter(
    initialLocation: category == null
        ? '/store/restaurant/catalog'
        : '/store/restaurant/catalog/category/$category',
    routes: [
      GoRoute(
        path: '/store/restaurant/catalog',
        builder: (_, _) => RestaurantMenuScreen(openSearch: search),
        routes: [
          GoRoute(
            path: 'category/:id',
            builder: (_, state) => RestaurantMenuScreen(
              initialCategoryId: state.pathParameters['id'],
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(appRouter.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        apiLangProvider.overrideWithValue('uz'),
        authControllerProvider.overrideWith(_Auth.new),
        catalogApiProvider.overrideWithValue(catalog),
        storeApiProvider.overrideWithValue(
          FakeRestaurantStoreApi(
            restaurantLanding(
              [_first, _osh, _empty, _salad],
              topBanners: topBanners,
              sections: sections,
            ),
          ),
        ),
        cartApiProvider.overrideWithValue(cart),
      ],
      child: MaterialApp.router(
        routerConfig: appRouter,
        theme: AppTheme.light(),
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(catalog, cart);
}

Finder _key(String key) => find.byKey(ValueKey(key));
Finder _category(String key) => _key('restaurant-category-$key');
Finder _dish(String id) => _key('restaurant-dish-$id');
Finder get _search => _key('restaurant-search-field');
Finder get _landingScrollable => find.descendant(
  of: find.byKey(const PageStorageKey('restaurant-menu')),
  matching: find.byType(Scrollable),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('landing has category tiles, not the full dish feed', (
    tester,
  ) async {
    final harness = await _mount(tester);

    expect(find.byType(OfiyatBackground), findsOneWidget);
    expect(find.text('Ofiyat'), findsOneWidget);
    expect(find.text('milliy taomlari'), findsOneWidget);
    expect(_search, findsOneWidget);
    expect(_category('oshlar'), findsOneWidget);
    expect(_category('shorvalar'), findsOneWidget);
    expect(_category('salatlar'), findsOneWidget);
    expect(_category('shirinliklar'), findsNothing);
    expect(find.text('Ommabop'), findsNothing);
    expect(find.text('Tavsiya etamiz'), findsNothing);
    expect(_dish('lagmon'), findsNothing);
    expect(_dish('osh-0'), findsNothing);
    final osh = tester.getRect(_category('oshlar'));
    final categoryMaterial = tester.widget<Material>(
      find.descendant(of: _category('oshlar'), matching: find.byType(Material)),
    );
    expect(categoryMaterial.color, const Color(0x66FFFFFF));
    expect(categoryMaterial.elevation, OfiyatBackground.cardElevation);
    expect(categoryMaterial.shadowColor, OfiyatBackground.cardShadow);
    final soup = tester.getRect(_category('shorvalar'));
    expect(osh.top, soup.top);
    expect(osh.right, lessThan(soup.left));
    final image = find.descendant(
      of: _category('oshlar'),
      matching: find.byType(AspectRatio),
    );
    final imageSize = tester.getSize(image);
    expect(imageSize.height, closeTo(imageSize.width, 0.01));
    expect(osh.height, greaterThanOrEqualTo(48));
    final oshActions = tester.semantics
        .simulatedAccessibilityTraversal()
        .map((node) => node.getSemanticsData())
        .where(
          (data) =>
              data.label == 'Oshlar' && data.hasAction(SemanticsAction.tap),
        );
    expect(oshActions, hasLength(1));

    await _tap(tester, _category('oshlar'));
    expect(find.byType(OfiyatBackground), findsOneWidget);
    expect(find.text('Oshlar'), findsOneWidget);
    expect(_dish('osh-0'), findsOneWidget);
    final dishMaterial = tester.widget<Material>(_dish('osh-0'));
    expect(dishMaterial.color, const Color(0x66FFFFFF));
    expect(dishMaterial.elevation, OfiyatBackground.cardElevation);
    expect(dishMaterial.shadowColor, OfiyatBackground.cardShadow);
    expect(_dish('lagmon'), findsNothing);
    expect(_search, findsNothing);
    expect(harness.catalog.menuCalls, 1);

    final backToCategories = _key('restaurant-back-to-categories');
    expect(
      find.descendant(
        of: backToCategories,
        matching: find.text('Boshqa ovqatlar'),
      ),
      findsOneWidget,
    );
    await _tap(tester, backToCategories);
    expect(_category('oshlar'), findsOneWidget);
    expect(_dish('osh-0'), findsNothing);
    expect(harness.catalog.menuCalls, 1);
  });

  testWidgets(
    'only a deliberate pull and release at the end opens categories',
    (tester) async {
      await _mount(tester, category: 'oshlar', size: const Size(360, 700));
      final list = find.byKey(const PageStorageKey('restaurant-list-oshlar'));
      final scroll = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      final footer = _key('restaurant-pull-to-categories');
      final ring = _key('restaurant-pull-progress');
      double progress() =>
          tester.widget<CircularProgressIndicator>(ring).value!;
      expect(footer, findsNothing);

      // Flinging down through the whole list must not open another screen.
      await tester.fling(list, const Offset(0, -900), 2400);
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      final position = tester.state<ScrollableState>(scroll).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(footer, findsNothing);

      final short = await tester.startGesture(tester.getCenter(list));
      await short.moveBy(const Offset(0, -24));
      await short.moveBy(const Offset(0, -35));
      await tester.pump(const Duration(milliseconds: 180));
      expect(footer.hitTestable(), findsOneWidget);
      expect(progress(), inExclusiveRange(0, 1));
      await short.up();
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      expect(progress(), 0);

      await tester.drag(list, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(footer, findsNothing);
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();

      final cancelled = await tester.startGesture(tester.getCenter(list));
      await cancelled.moveBy(const Offset(0, -24));
      await cancelled.moveBy(const Offset(0, -110));
      await tester.pump();
      expect(progress(), 1);
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(list, findsOneWidget);
      expect(footer, findsNothing);

      final pull = await tester.startGesture(tester.getCenter(list));
      await pull.moveBy(const Offset(0, -24));
      await pull.moveBy(const Offset(0, -42));
      await tester.pump();
      expect(progress(), inExclusiveRange(0, 1));
      await pull.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(progress(), 1);
      expect(list, findsOneWidget);
      await pull.up();
      await tester.pumpAndSettle();
      expect(_category('oshlar'), findsOneWidget);
      expect(list, findsNothing);
    },
  );

  testWidgets('end card has a tappable alternative at 200% text size', (
    tester,
  ) async {
    await _mount(
      tester,
      category: 'oshlar',
      size: const Size(320, 640),
      scale: 2,
    );
    final list = find.byKey(const PageStorageKey('restaurant-list-oshlar'));
    final footer = _key('restaurant-pull-to-categories');
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scroll).position;
    // The lazy SliverList may refine its estimate when its last rows build.
    for (var attempt = 0; position.extentAfter > 1 && attempt < 5; attempt++) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
    }
    expect(position.extentAfter, lessThanOrEqualTo(1));
    expect(footer, findsNothing);
    final short = await tester.startGesture(tester.getCenter(list));
    await short.moveBy(const Offset(0, -24));
    await short.moveBy(const Offset(0, -35));
    await short.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _tap(tester, footer);
    expect(_category('oshlar'), findsOneWidget);
    expect(list, findsNothing);
  });

  testWidgets('legacy child link opens the matching public category', (
    tester,
  ) async {
    await _mount(tester, category: 'osh-kg');
    expect(find.text('Oshlar'), findsOneWidget);
    expect(_dish('osh-0'), findsOneWidget);
    expect(_dish('first-0'), findsNothing);
    await _tap(tester, find.byIcon(Icons.arrow_back));
    expect(_category('oshlar'), findsOneWidget);
  });

  testWidgets('unknown category link returns to the category landing', (
    tester,
  ) async {
    await _mount(tester, category: 'missing');
    expect(_category('oshlar'), findsOneWidget);
    expect(_key('restaurant-back-to-categories'), findsNothing);
  });

  testWidgets(
    'landing shows at most three usable recommendations below tiles',
    (tester) async {
      await _mount(
        tester,
        topBanners: [
          restaurantBanner('salad-2'),
          restaurantBanner('sold'),
          restaurantBanner('lagmon'),
          restaurantBanner('missing'),
          restaurantBanner('osh-1'),
          restaurantBanner('osh-2'),
        ],
      );
      expect(find.text('Tavsiya etamiz'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Tavsiya etamiz')).dy,
        greaterThan(tester.getBottomLeft(_category('salatlar')).dy),
      );
      final featured = _key('restaurant-featured-open-salad-2');
      expect(featured, findsOneWidget);
      await tester.scrollUntilVisible(
        _key('restaurant-featured-osh-1'),
        150,
        scrollable: _landingScrollable,
      );
      expect(_key('restaurant-featured-osh-1'), findsOneWidget);
      expect(_key('restaurant-featured-osh-2'), findsNothing);
      expect(_key('restaurant-featured-sold'), findsNothing);
      await _tap(tester, featured);
      expect(find.byType(RestaurantDishBody), findsOneWidget);
    },
  );

  testWidgets('backend popular and featured appear below categories', (
    tester,
  ) async {
    final menu = _menu();
    ProductSummary dish(String id) => menu.firstWhere((item) => item.id == id);
    final harness = await _mount(
      tester,
      dishes: menu,
      topBanners: [restaurantBanner('lagmon')],
      sections: [
        ProductSection(
          id: 'popular',
          title: '',
          products: [for (var i = 0; i < 4; i++) dish('osh-$i')],
        ),
        ProductSection(
          id: 'featured',
          title: '',
          products: [dish('salad-2'), dish('sold')],
        ),
      ],
    );
    expect(
      tester.getTopLeft(find.text('Ommabop')).dy,
      greaterThan(tester.getBottomLeft(_category('salatlar')).dy),
    );
    expect(
      tester.getSize(_key('restaurant-popular-image-osh-0')),
      const Size.square(108),
    );
    final highlightMaterial = tester.widget<Material>(
      find.descendant(
        of: _key('restaurant-popular-osh-0'),
        matching: find.byType(Material),
      ),
    );
    expect(highlightMaterial.color, const Color(0x66FFFFFF));
    expect(highlightMaterial.elevation, OfiyatBackground.cardElevation);
    expect(_key('restaurant-popular-osh-3'), findsNothing);
    final more = _key('restaurant-popular-see-all');
    await tester.scrollUntilVisible(more, 150, scrollable: _landingScrollable);
    await _tap(tester, more);
    expect(_key('restaurant-popular-osh-3'), findsOneWidget);
    expect(more, findsNothing);

    final featured = _key('restaurant-featured-open-salad-2');
    await tester.scrollUntilVisible(
      featured,
      150,
      scrollable: _landingScrollable,
    );
    expect(find.text('Tavsiya etamiz'), findsOneWidget);
    expect(
      tester.getSize(_key('restaurant-featured-image-salad-2')),
      const Size.square(108),
    );
    expect(_key('restaurant-featured-sold'), findsNothing);
    expect(_key('restaurant-featured-lagmon'), findsNothing);
    await _tap(tester, featured);
    expect(find.byType(RestaurantDishBody), findsOneWidget);
    expect(harness.catalog.menuCalls, 1);
  });

  testWidgets('highlight square leaves room for large name and price', (
    tester,
  ) async {
    const name = 'Qo‘y go‘shtidan tayyorlangan beshbarmoq';
    final dish = restaurantDish('large', name, category: _first);
    await _mount(
      tester,
      dishes: [dish],
      size: const Size(320, 640),
      scale: 2,
      sections: [
        ProductSection(id: 'popular', title: '', products: [dish]),
      ],
    );

    final card = _key('restaurant-popular-open-large');
    await tester.scrollUntilVisible(card, 150, scrollable: _landingScrollable);
    final image = tester.getRect(_key('restaurant-popular-image-large'));
    final title = tester.getRect(find.text(name));
    final price = tester.getRect(find.text(Uzs.format(dish.price)));
    expect(image.size, const Size.square(108));
    expect(title.left, greaterThan(image.right));
    expect(price.top, greaterThan(title.bottom));
    expect(tester.getRect(card).contains(price.bottomRight), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'search finds dishes across categories and keeps query after closing dish',
    (tester) async {
      final harness = await _mount(
        tester,
        topBanners: [restaurantBanner('lagmon')],
      );
      await tester.enterText(_search, 'lag');
      await tester.pumpAndSettle();
      expect(find.byType(OfiyatBackground), findsOneWidget);
      expect(_dish('lagmon'), findsOneWidget);
      expect(_dish('osh-0'), findsNothing);
      expect(_category('oshlar'), findsNothing);
      expect(find.text('Tavsiya etamiz'), findsNothing);
      await _tap(tester, _key('restaurant-dish-open-lagmon'));
      expect(find.byType(RestaurantDishBody), findsOneWidget);
      Navigator.of(tester.element(find.byType(RestaurantDishBody))).pop();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_search).controller!.text, 'lag');

      await tester.enterText(_search, 'palov');
      await tester.pumpAndSettle();
      expect(_dish('osh-0'), findsOneWidget);
      expect(_dish('lagmon'), findsNothing);
      await tester.enterText(_search, 'yoq narsa');
      await tester.pumpAndSettle();
      expect(_key('restaurant-search-empty'), findsOneWidget);
      await _tap(tester, _key('restaurant-search-button'));
      expect(_category('oshlar'), findsOneWidget);
      expect(harness.catalog.menuCalls, 1);
    },
  );

  testWidgets('sold out dish keeps status and never shows an add action', (
    tester,
  ) async {
    await _mount(tester, category: 'oshlar');
    await tester.scrollUntilVisible(_dish('sold'), 210);
    expect(
      find.descendant(of: _dish('sold'), matching: find.text('Tugadi')),
      findsWidgets,
    );
    expect(_key('restaurant-add-sold'), findsNothing);
  });

  testWidgets(
    'plus below the price becomes a compact stepper without resizing the card',
    (tester) async {
      final harness = await _mount(tester, category: 'shorvalar');
      expect(_key('restaurant-cart-bar'), findsNothing);
      final add = _key('restaurant-add-lagmon');
      await tester.scrollUntilVisible(add, 150);
      final card = _dish('lagmon');
      final cardSize = tester.getSize(card);
      final addCenterY = tester.getCenter(add).dy - tester.getTopLeft(card).dy;
      final addRight = tester.getTopRight(add).dx;
      expect(tester.getSize(add), const Size.square(48));
      final price = _key('restaurant-dish-price-lagmon');
      expect(
        tester.getTopLeft(add).dy - tester.getBottomLeft(price).dy,
        inInclusiveRange(4, 8),
      );
      expect(
        tester.getBottomLeft(card).dy - tester.getBottomLeft(add).dy,
        closeTo(4, 0.01),
      );

      final image = _key('restaurant-dish-image-lagmon');
      final caption = _key('restaurant-dish-caption-lagmon');
      expect(tester.getTopLeft(caption).dy, tester.getBottomLeft(image).dy);
      final tint = tester.widget<Ink>(caption).decoration! as BoxDecoration;
      expect(tint.color, const Color(0x55FFFFFF));
      await _tap(tester, add);
      expect(harness.cart.adds.single.quantity, 1);
      expect(harness.cart.adds.single.configuration.productId, 'lagmon');
      expect(_key('restaurant-cart-bar'), findsOneWidget);
      expect(
        find.ancestor(
          of: _key('restaurant-cart-bar'),
          matching: find.byType(OfiyatBackground),
        ),
        findsNothing,
      );
      final stepper = _key('restaurant-stepper-lagmon');
      final pill = find.descendant(
        of: stepper,
        matching: _key('restaurant-stepper-surface'),
      );
      final decrease = _key('restaurant-stepper-decrease');
      final increase = _key('restaurant-stepper-increase');
      expect(tester.getSize(card), cardSize);
      expect(tester.getTopRight(pill).dx, addRight);
      expect(
        tester.getCenter(pill).dy - tester.getTopLeft(card).dy,
        closeTo(addCenterY, 0.01),
      );
      expect(tester.getSize(pill), const Size(120, 34));
      expect(tester.getSize(decrease), const Size.square(48));
      expect(tester.getSize(increase), const Size.square(48));
      expect(
        tester.getTopLeft(pill).dy,
        greaterThan(tester.getBottomLeft(price).dy),
      );

      // The touch target extends above the visible pill.
      await tester.tapAt(
        tester.getRect(increase).topCenter + const Offset(0, 2),
      );
      await tester.pump();
      expect(
        find.descendant(of: stepper, matching: find.text('2')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(harness.cart.lines.single.quantity, 2);

      await _tap(tester, decrease);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(harness.cart.lines.single.quantity, 1);
    },
  );

  testWidgets('plus for a configurable dish opens its options first', (
    tester,
  ) async {
    final harness = await _mount(tester, category: 'salatlar');
    await _tap(tester, _key('restaurant-add-configured'));
    expect(find.byType(RestaurantDishBody), findsOneWidget);
    expect(find.text('Sous'), findsOneWidget);
    expect(harness.cart.adds, isEmpty);
  });

  for (final locale in [
    const Locale('uz'),
    const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
    const Locale('ru'),
  ]) {
    testWidgets('categories and dish cards fit 320dp / 200% in $locale', (
      tester,
    ) async {
      await _mount(
        tester,
        locale: locale,
        size: const Size(320, 640),
        scale: 2,
      );
      final first = tester.getRect(_category('oshlar'));
      final second = tester.getRect(_category('shorvalar'));
      expect(second.top, greaterThan(first.bottom));
      await _tap(tester, _category('oshlar'));
      expect(tester.takeException(), isNull);
      final firstDish = tester.getRect(_dish('osh-0'));
      expect(firstDish.width, greaterThan(250));
    });
  }

  testWidgets('Ofiyat fits the full dish name and keeps a 48dp cart action', (
    tester,
  ) async {
    // The real font is narrower than the widget-test fallback (Ahem).
    await tester.runAsync(() {
      final loader = FontLoader(AppTheme.fontFamily)
        ..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'));
      return loader.load();
    });
    const name = 'Achchiq osh komplekt';
    await _mount(
      tester,
      category: 'oshlar',
      dishes: [restaurantDish('komplekt', name, category: _osh)],
      size: const Size(360, 800),
    );
    final title = find.text(name);
    expect(tester.widget<Text>(title).maxLines, 2);
    expect(
      tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
      isFalse,
    );
    final add = _key('restaurant-add-komplekt');
    await tester.scrollUntilVisible(add, 150);
    await _tap(tester, add);
    expect(tester.getSize(_key('shashlik-go-to-cart')).height, 48);
  });
}
