import 'dart:async';
import 'dart:ui' show ImageByteFormat, SemanticsAction;

import 'package:beshkashtan_customer/core/localization/app_locale.dart';
import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/core/ui/widgets/badged_icon_button.dart';
import 'package:beshkashtan_customer/core/ui/widgets/ornament_loading.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_api.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_api.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_api.dart';
import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/domain/addresses_controller.dart';
import 'package:beshkashtan_customer/features/home/data/home_api.dart';
import 'package:beshkashtan_customer/features/home/data/home_models.dart';
import 'package:beshkashtan_customer/features/home/domain/home_controller.dart';
import 'package:beshkashtan_customer/features/home/presentation/home_screen.dart';
import 'package:beshkashtan_customer/features/home/presentation/widgets/stores_section.dart';
import 'package:beshkashtan_customer/features/notifications/domain/notifications_controller.dart';
import 'package:beshkashtan_customer/features/orders/domain/orders_controller.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show AssetBundle, ByteData, CachingAssetBundle, FontLoader, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';

class _MockHomeApi extends Mock implements HomeApi {}

class _MockAuthApi extends Mock implements AuthApi {}

class _MockCheckoutApi extends Mock implements CheckoutApi {}

class _MockCartApi extends Mock implements CartApi {}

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

class _NoUnread extends NotificationUnreadCountController {
  @override
  Future<int> build() async => 0;
}

class _MissingOfiyatArtBundle extends CachingAssetBundle {
  final missingAssets = <String>{};

  @override
  Future<ByteData> load(String key) async {
    if (key.startsWith('assets/stores/ofiyat-home-')) {
      missingAssets.add(key);
      throw FlutterError('Unavailable asset: $key');
    }
    return rootBundle.load(key);
  }
}

class _UnavailableShashlikArt extends CachingAssetBundle {
  _UnavailableShashlikArt(this.names);
  final Set<String> names;

  @override
  Future<ByteData> load(String key) async {
    if (names.any((name) => key == 'assets/stores/shashlik-home-$name.svg')) {
      throw FlutterError('Unavailable asset: $key');
    }
    return rootBundle.load(key);
  }
}

const _hub = [
  StoreHubItem(
    storeType: StoreType.shashlik,
    storeTypeWire: 'shashlik',
    label: 'Shashlik marenovka',
    subtitle: 'Marinovka sexi',
    imageUrl: null,
    accentColor: null,
    sortOrder: 0,
  ),
  StoreHubItem(
    storeType: StoreType.grocery,
    storeTypeWire: 'grocery',
    label: 'Misqol market',
    subtitle: 'Oziq-ovqat do\'koni',
    imageUrl: null,
    accentColor: null,
    sortOrder: 1,
  ),
  StoreHubItem(
    storeType: StoreType.household,
    storeTypeWire: 'household',
    label: 'Xozmak',
    subtitle: 'Uy uchun kerakli mahsulotlar',
    imageUrl: null,
    accentColor: null,
    sortOrder: 2,
  ),
  StoreHubItem(
    storeType: StoreType.restaurant,
    storeTypeWire: 'restaurant',
    label: 'Ofiyat milliy taomlari',
    subtitle: 'Restoran va issiq taomlar',
    imageUrl: null,
    accentColor: null,
    sortOrder: 3,
  ),
  StoreHubItem(
    storeType: StoreType.meat,
    storeTypeWire: 'meat',
    label: 'Go‘sht mahsulotlari',
    subtitle: "Mol, qo'y, tovuq go'shti",
    imageUrl: null,
    accentColor: null,
    sortOrder: 4,
  ),
];

List<StoreHubItem> get _hubWithHiddenGrocery => [
  // Legacy server payload with grocery still enabled.
  StoreHubItem.fromJson(const {
    'store_type': 'grocery',
    'label': 'Misqol market',
    'sort_order': 1,
    'is_enabled': true,
  }),
  ..._hub.where((item) => item.storeType != StoreType.grocery),
];

const _defaultAddress = UserAddress(
  id: 'address-1',
  title: 'Chilonzor 12-kvartal',
  isDefault: true,
  latitude: 41.28,
  longitude: 69.2,
);

void main() {
  Future<ProviderContainer> pumpHome(
    WidgetTester tester, {
    required Future<HomeData> Function() fetch,
    List<UserAddress> addresses = const [_defaultAddress],
    double textScale = 1,
    bool disableAnimations = false,
    Locale locale = const Locale('uz'),
    AssetBundle? bundle,
    bool authenticated = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    final homeApi = _MockHomeApi();
    when(() => homeApi.fetch()).thenAnswer((_) => fetch());
    final checkoutApi = _MockCheckoutApi();
    final cartApi = _MockCartApi();
    when(() => checkoutApi.fetchAddresses()).thenAnswer((_) async => addresses);
    for (final type in StoreType.values) {
      when(
        () => cartApi.fetch(type.wire),
      ).thenAnswer((_) async => CartData.empty(type.wire));
    }

    final container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
        authApiProvider.overrideWithValue(_MockAuthApi()),
        homeApiProvider.overrideWithValue(homeApi),
        activeHomeOrdersProvider.overrideWithValue(const []),
        recommendationsApiProvider.overrideWithValue(FakeRecommendationsApi()),
        checkoutApiProvider.overrideWithValue(checkoutApi),
        cartApiProvider.overrideWithValue(cartApi),
        if (authenticated) ...[
          authControllerProvider.overrideWith(_Auth.new),
          notificationUnreadCountProvider.overrideWith(_NoUnread.new),
        ],
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: bundle == null
                ? child!
                : DefaultAssetBundle(bundle: bundle, child: child!),
          ),
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: AppTheme.light(),
          home: const HomeScreen(),
        ),
      ),
    );
    return container;
  }

  for (final width in [320.0, 360.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('home toolbar and hero fit $width px at $scale scale', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(Size(width, 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await pumpHome(
          tester,
          fetch: () async => const HomeData(banners: [], storeHub: _hub),
          textScale: scale,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // Mehmon: qo'ng'iroq o'rnida til tugmasi turadi.
        final language = tester.getRect(
          find.byKey(const ValueKey('home-language-button')),
        );
        expect(language.size, const Size.square(48));
        expect(language.right, closeTo(width - 16, .01));
        expect(find.byKey(const ValueKey('home-profile-button')), findsNothing);
        expect(
          find.byKey(const ValueKey('home-main-cart-button')),
          findsNothing,
        );
        expect(find.text('Besh Kashtan'), findsNothing);

        final addressRect = tester.getRect(
          find.byKey(const ValueKey('home-address-button')),
        );
        expect(addressRect.height, greaterThanOrEqualTo(48));
        expect(addressRect.left, closeTo(16, 0.01));
        expect(addressRect.center.dy, closeTo(language.center.dy, 0.01));
        expect(addressRect.right, lessThanOrEqualTo(language.left));
        final search = tester.getRect(
          find.byKey(const ValueKey('home-search-field')),
        );
        expect(search.height, greaterThanOrEqualTo(48));
        expect(search.top, greaterThan(language.bottom));
        expect(search.width, closeTo(width - 32, 0.01));
        final hero = tester.getRect(
          find.byKey(const ValueKey('home-ofiyat-hero')),
        );
        final photo = tester.getRect(
          find.byKey(const ValueKey('home-ofiyat-photo')),
        );
        final subtitleRect = tester.getRect(find.text('Ofiyat restorani'));
        final titleRect = tester.getRect(find.text('Tayyor taomlar'));
        final wordmark = tester.getRect(
          find.byKey(const ValueKey('home-ofiyat-wordmark')),
        );
        final atlas = tester.getRect(
          find.byKey(const ValueKey('home-ofiyat-atlas')),
        );
        final action = find.byKey(const ValueKey('home-ofiyat-order'));
        final actionRect = tester.getRect(action);
        expect(actionRect.height, greaterThanOrEqualTo(48));
        expect(action.hitTestable(), findsOneWidget);
        expect(atlas, hero);
        expect(wordmark.right, lessThan(subtitleRect.left));
        expect(titleRect.top, greaterThanOrEqualTo(subtitleRect.bottom));
        expect(photo.overlaps(actionRect), isFalse);
        expect(actionRect.bottom, lessThan(hero.bottom));
        expect(actionRect.top, greaterThan(titleRect.bottom));
        if (scale == 1) {
          expect(photo.left, greaterThanOrEqualTo(titleRect.right));
          expect(photo.left, greaterThanOrEqualTo(actionRect.right));
          expect(photo.width, greaterThan(hero.width * .4));
        } else {
          expect(photo.top, greaterThan(titleRect.bottom));
          expect(actionRect.top, greaterThan(photo.bottom));
          expect(photo.width, lessThan(hero.width));
        }
      });
    }
  }

  const dishes = [
    'palov',
    'halim',
    'salad',
    'qaynatma-shorva',
    'qiyma-shashlik',
    'jiz',
    'choyxona-osh',
    'tushonka',
    'lavlagi-salat',
    'xasip',
    'qazi-shorva',
    'achchiq-gosht',
  ];
  Finder dish(String name) => find.byKey(ValueKey('home-ofiyat-dish-$name'));

  Future<void> decodeMountedPhoto(WidgetTester tester, Finder frame) async {
    await tester.pump();
    final source = find.descendant(
      of: frame,
      matching: find.byType(SvgPicture),
    );
    final svg = tester.widget<SvgPicture>(source);
    await tester.runAsync(() async {
      final picture = await vg.loadPicture(svg.bytesLoader, null);
      picture.picture.dispose();
    });
    await tester.pump();
  }

  Future<void> decodeMountedDish(WidgetTester tester, String name) =>
      decodeMountedPhoto(tester, dish(name));

  Future<void> verifyPhotoAssets(
    WidgetTester tester,
    String prefix,
    List<String> names,
  ) async {
    await tester.runAsync(() async {
      for (final name in names) {
        final picture = await vg.loadPicture(
          SvgAssetLoader('assets/stores/$prefix-$name.svg'),
          null,
        );
        try {
          final image = await picture.picture.toImage(
            picture.size.width.round(),
            picture.size.height.round(),
          );
          try {
            final rgba = (await image.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!;
            final center =
                (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
            expect(rgba.getUint8(center + 3), greaterThan(0), reason: name);
            if (prefix == 'shashlik-home' || prefix == 'xozmak-home') {
              int alphaAt(int x, int y) =>
                  rgba.getUint8((y * image.width + x) * 4 + 3);
              expect(
                [
                  alphaAt(0, 0),
                  alphaAt(image.width - 1, 0),
                  alphaAt(0, image.height - 1),
                  alphaAt(image.width - 1, image.height - 1),
                ],
                everyElement(0),
                reason: '$name must not paint a rectangular background',
              );
              var transparentSamples = 0;
              var foregroundSamples = 0;
              for (var y = 0; y < image.height; y += 16) {
                for (var x = 0; x < image.width; x += 16) {
                  final alpha = alphaAt(x, y);
                  if (alpha == 0) transparentSamples++;
                  if (alpha >= 230) foregroundSamples++;
                }
              }
              expect(transparentSamples, greaterThan(100), reason: name);
              final minimumForeground = prefix == 'xozmak-home' ? 40 : 100;
              expect(
                foregroundSamples,
                greaterThan(minimumForeground),
                reason: name,
              );
              final colors = {
                for (var y = 0; y < image.height; y += 16)
                  for (var x = 0; x < image.width; x += 16)
                    rgba.getUint32((y * image.width + x) * 4),
              };
              expect(colors.length, greaterThan(20), reason: name);
            }
          } finally {
            image.dispose();
          }
        } finally {
          picture.picture.dispose();
        }
      }
    });
    await tester.pump();
  }

  testWidgets('Ofiyat draws the atlas and all local SVG dish photos', (
    tester,
  ) async {
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    final atlas = find.byKey(const ValueKey('home-ofiyat-atlas'));
    final image = find.descendant(of: atlas, matching: find.byType(RawImage));
    final provider = tester.widget<Image>(atlas).image;
    await tester.runAsync(() async {
      await precacheImage(provider, tester.element(atlas));
    });
    await tester.pump();
    expect(tester.widget<RawImage>(image).image, isNotNull);
    await verifyPhotoAssets(tester, 'ofiyat-home', dishes);
  });

  testWidgets('Ofiyat stays on its first dish with reduced motion', (
    tester,
  ) async {
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
      disableAnimations: true,
    );
    await tester.pumpAndSettle();
    await decodeMountedDish(tester, 'palov');
    await tester.pump(const Duration(seconds: 10));
    expect(dish('palov'), findsOneWidget);
    expect(dish('halim'), findsNothing);
  });

  testWidgets('Ofiyat copy and tap target survive missing local art', (
    tester,
  ) async {
    final bundle = _MissingOfiyatArtBundle();
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
      bundle: bundle,
    );
    await tester.pumpAndSettle();

    expect(bundle.missingAssets, {
      'assets/stores/ofiyat-home-atlas-v2.webp',
      'assets/stores/ofiyat-home-palov.svg',
      'assets/stores/ofiyat-home-halim.svg',
      'assets/stores/ofiyat-home-choyxona-osh.svg',
      'assets/stores/ofiyat-home-qaynatma-shorva.svg',
      'assets/stores/ofiyat-home-qiyma-shashlik.svg',
    });
    expect(find.text('Ofiyat restorani').hitTestable(), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-ofiyat-order')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  const marinades = ['mol-jazz', 'qoy-jazz', 'qiyma', 'qanot', 'jigar'];
  Finder marinade(String name) =>
      find.byKey(ValueKey('home-shashlik-photo-$name'));
  double opacityOf(WidgetTester tester, String name) =>
      tester.widget<AnimatedOpacity>(marinade(name)).opacity;
  final shashlikCard = find.byKey(const ValueKey('home-store-shashlik'));
  final groceryCard = find.byKey(const ValueKey('home-store-grocery'));
  final householdCard = find.byKey(const ValueKey('home-store-household'));

  const householdProducts = [
    'kettle',
    'drill',
    'blender',
    'toolkit',
    'knife-set',
    'flashlight',
    'thermos',
    'spin-mop',
    'dish-set',
    'steamer',
  ];
  Finder householdPhoto(String name) =>
      find.byKey(ValueKey('home-xozmak-photo-$name'));
  const pause = Duration(milliseconds: 1500);
  // Flutter completes an implicit animation on the first frame after 220ms.
  const transition = Duration(milliseconds: 221);

  testWidgets('the visible home cards take turns after each full pause', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(banners: [], storeHub: _hubWithHiddenGrocery),
    );
    await tester.pumpAndSettle();
    for (final frame in [
      dish('halim'),
      householdPhoto('drill'),
      marinade('qoy-jazz'),
    ]) {
      await decodeMountedPhoto(tester, frame);
    }

    double opacity(Finder frame) =>
        tester.widget<AnimatedOpacity>(frame).opacity;
    void current(String meal, String product, String meat) {
      expect(opacity(dish(meal)), 1, reason: 'Ofiyat: $meal');
      expect(opacity(householdPhoto(product)), 1, reason: 'Xozmak: $product');
      expect(opacity(marinade(meat)), 1, reason: 'Shashlik: $meat');
    }

    current('palov', 'kettle', 'mol-jazz');
    await tester.pump(pause);
    current('halim', 'kettle', 'mol-jazz');
    await decodeMountedPhoto(tester, dish('salad'));
    await tester.pump(transition);
    await tester.pump(pause - const Duration(milliseconds: 1));
    current('halim', 'kettle', 'mol-jazz');
    await tester.pump(const Duration(milliseconds: 1));
    current('halim', 'drill', 'mol-jazz');
    await tester.pump(transition);

    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 10));
    current('halim', 'drill', 'mol-jazz');
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(pause);
    current('halim', 'drill', 'qoy-jazz');
    await tester.pump(transition);
    await tester.pump(pause);
    current('salad', 'drill', 'qoy-jazz');
  });

  testWidgets('Xozmak scrolls its ten transparent assets at 1.5s', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(
        banners: [],
        storeHub: _hub
            .where((item) => item.storeType == StoreType.household)
            .toList(),
      ),
    );
    await tester.pumpAndSettle();
    await verifyPhotoAssets(tester, 'xozmak-home', householdProducts);
    await decodeMountedPhoto(tester, householdPhoto('kettle'));
    await decodeMountedPhoto(tester, householdPhoto('drill'));
    final initialBounds = tester.getRect(householdCard);
    double opacity(String name) =>
        tester.widget<AnimatedOpacity>(householdPhoto(name)).opacity;
    final nextSlide = find.descendant(
      of: householdPhoto('drill'),
      matching: find.byType(AnimatedSlide),
    );
    expect(tester.widget<AnimatedSlide>(nextSlide).offset.dx, greaterThan(0));
    expect(opacity('kettle'), 1);
    await tester.pump(pause - const Duration(milliseconds: 200));
    expect(opacity('kettle'), 1);
    await tester.pump(const Duration(milliseconds: 200));
    expect(opacity('drill'), 1);
    expect(tester.widget<AnimatedSlide>(nextSlide).offset, Offset.zero);
    for (final name in [...householdProducts.skip(2), 'kettle']) {
      await decodeMountedPhoto(tester, householdPhoto(name));
      await tester.pump(transition);
      await tester.pump(pause);
      expect(opacity(name), 1);
      expect(tester.getRect(householdCard), initialBounds);
    }
  });

  testWidgets('Xozmak keeps one product when reduced motion is enabled', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(banners: [], storeHub: _hubWithHiddenGrocery),
      disableAnimations: true,
    );
    await tester.pumpAndSettle();
    await decodeMountedPhoto(tester, householdPhoto('kettle'));
    await tester.pump(const Duration(seconds: 8));
    expect(householdPhoto('kettle'), findsOneWidget);
    expect(householdPhoto('drill'), findsNothing);
  });

  testWidgets('Home pairs Xozmak with transparent shashlik photos above meat', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(banners: [], storeHub: _hubWithHiddenGrocery),
    );
    await tester.pumpAndSettle();
    await verifyPhotoAssets(tester, 'shashlik-home', marinades);
    expect(groceryCard, findsNothing);
    expect(shashlikCard, findsOneWidget);
    final bounds = tester.getRect(shashlikCard);
    final xozmak = tester.getRect(householdCard);
    expect(bounds.top, xozmak.top);
    expect(bounds.bottom, xozmak.bottom);
    expect(bounds.left - xozmak.right, 10);
    expect(bounds.width, xozmak.width);
    final meat = tester.getRect(find.byKey(const ValueKey('home-store-meat')));
    expect(meat.top, greaterThan(bounds.bottom));
    expect(meat.left, xozmak.left);
    expect(meat.right, bounds.right);
  });

  testWidgets('Shashlik keeps the current image and skips unavailable SVG', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(
        banners: [],
        storeHub: _hub
            .where((item) => item.storeType == StoreType.shashlik)
            .toList(),
      ),
      bundle: _UnavailableShashlikArt({'qoy-jazz'}),
    );
    await tester.pumpAndSettle();
    await decodeMountedPhoto(tester, marinade('mol-jazz'));
    await tester.pump(pause);
    expect(opacityOf(tester, 'mol-jazz'), 1);
    await decodeMountedPhoto(tester, marinade('qiyma'));
    await tester.pump(pause);
    expect(opacityOf(tester, 'qiyma'), 1);
  });

  testWidgets('320dp reduced motion keeps one photo and its copy readable', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => HomeData(banners: [], storeHub: _hubWithHiddenGrocery),
      textScale: 2,
      disableAnimations: true,
      bundle: _UnavailableShashlikArt({'mol-jazz'}),
    );
    await tester.pumpAndSettle();
    expect(groceryCard, findsNothing);
    expect(
      tester.getRect(shashlikCard).top,
      greaterThan(tester.getRect(householdCard).bottom),
    );
    final image = tester.widget<Image>(
      find.descendant(of: shashlikCard, matching: find.byType(Image)),
    );
    expect(
      ((image.image as ResizeImage).imageProvider as AssetImage).assetName,
      'assets/stores/shashlik.webp',
    );
    await tester.pump(const Duration(seconds: 5));
    expect(marinade('qoy-jazz'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stores hides grocery and opens the actual shashlik catalog', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: Routes.stores,
      routes: [
        GoRoute(
          path: Routes.stores,
          builder: (_, _) => Scaffold(
            body: SingleChildScrollView(
              child: StoresSection(items: _hubWithHiddenGrocery),
            ),
          ),
        ),
        GoRoute(
          path: Routes.storeCatalog('shashlik'),
          builder: (_, _) => const Scaffold(body: Text('Shashlik katalogi')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('uz'),
      ),
    );
    await tester.pumpAndSettle();
    expect(groceryCard, findsNothing);
    expect(shashlikCard, findsOneWidget);
    expect(marinade('mol-jazz'), findsNothing);
    await tester.tap(shashlikCard);
    await tester.pumpAndSettle();
    expect(find.text('Shashlik katalogi'), findsOneWidget);
  });

  testWidgets('reference tartibi va backend do‘kon matnlari chiziladi', (
    tester,
  ) async {
    await pumpHome(
      tester,
      fetch: () async =>
          HomeData(banners: const [], storeHub: [..._hub, _hub[3]]),
    );
    await tester.pumpAndSettle();

    // Sarlavha o'rnida manzil; mehmonda qo'ng'iroq o'rnida til.
    expect(find.text('Besh Kashtan'), findsNothing);
    // Guest Home authenticated manzil endpointini yuklamaydi.
    expect(find.text('Manzilni tanlang'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-main-cart-button')), findsNothing);
    expect(find.byKey(const ValueKey('home-language-button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-notifications-button')),
      findsNothing,
    );
    expect(find.text('Mahsulot yoki taom qidiring'), findsOneWidget);
    expect(find.text('Sizga nima kerak?'), findsNothing);
    expect(find.byKey(const ValueKey('home-brand')), findsOneWidget);
    expect(find.text('06 / 06'), findsNothing);

    final hero = find.byKey(const ValueKey('home-ofiyat-hero'));
    expect(hero, findsOneWidget);
    expect(find.text('Tayyor taomlar'), findsOneWidget);
    expect(find.text('Menyuni ochish'), findsOneWidget);
    expect(find.text('Stol band qilish'), findsNothing);
    expect(find.byKey(const ValueKey('home-store-restaurant')), findsNothing);
    expect(
      tester.getBottomLeft(hero).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('home-meal-shortcuts'))).dy,
      ),
    );

    Rect store(String wire) =>
        tester.getRect(find.byKey(ValueKey('home-store-$wire')));
    final grocery = store('grocery');
    final household = store('household');
    final meat = store('meat');
    final shashlik = store('shashlik');
    expect(household.bottom, lessThan(grocery.top));
    expect(shashlik.top, household.top);
    expect(shashlik.left, greaterThan(household.right));
    expect(grocery.bottom, lessThan(meat.top));
    expect(meat.width, tester.getSize(hero).width);
    expect(shashlik.width, household.width);

    final xozmakTitle = tester.widget<Text>(find.text('Uy-ro‘zg‘or mollari'));
    expect(xozmakTitle.style?.fontSize, 17);
    expect(xozmakTitle.maxLines, isNull);

    for (final label in [
      'Xozmak',
      'Ofiyat restorani',
      'Misqol market',
      'Shashlik marinovka',
      'Go‘sht mahsulotlari',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('Mahsulot topilmadimi?'), findsNothing);
    expect(find.text('Mol, qo‘y va ot go‘shti, qazi'), findsOneWidget);
    expect(find.textContaining('tovuq'), findsNothing);
    for (final number in ['01', '02', '03', '04', '05', '06']) {
      expect(find.text(number), findsNothing);
    }

    expect(find.text('Uyingizga yetkazib beramiz'), findsNothing);
    expect(find.text("Xo'jalik mollari"), findsNothing);
    expect(find.text('Uy-ro‘zg‘or mollari'), findsOneWidget);
    expect(find.text('Kundalik mahsulotlar'), findsOneWidget);
    expect(find.text('Mangal uchun'), findsOneWidget);

    expect(householdPhoto('kettle'), findsOneWidget);
    final meatPhoto = tester.widget<Image>(
      find.descendant(
        of: find.byKey(const ValueKey('home-store-photo-meat')),
        matching: find.byType(Image),
      ),
    );
    expect(
      ((meatPhoto.image as ResizeImage).imageProvider as AssetImage).assetName,
      'assets/products/meat/beef-meat.webp',
    );
  });

  for (final includeDisabledOfiyat in [true, false]) {
    testWidgets(
      'no hero for missing/disabled Ofiyat ($includeDisabledOfiyat)',
      (tester) async {
        const disabledRestaurant = StoreHubItem(
          storeType: StoreType.restaurant,
          storeTypeWire: 'restaurant',
          label: 'Ofiyat',
          subtitle: '',
          imageUrl: null,
          accentColor: null,
          sortOrder: 0,
          isEnabled: false,
        );
        StoreHubItem extra(String wire, int order, {bool enabled = true}) =>
            StoreHubItem(
              storeType: null,
              storeTypeWire: wire,
              label: wire,
              subtitle: '',
              imageUrl: null,
              accentColor: null,
              sortOrder: order,
              isEnabled: enabled,
            );
        await pumpHome(
          tester,
          fetch: () async => HomeData(
            banners: const [],
            storeHub: [
              if (includeDisabledOfiyat) disabledRestaurant,
              extra('later', 8),
              _hub[2],
              extra('disabled', 0, enabled: false),
              extra('earlier', 0),
              _hub[4],
            ],
          ),
        );
        await tester.pumpAndSettle();

        Finder store(String wire) => find.byKey(ValueKey('home-store-$wire'));
        expect(find.byKey(const ValueKey('home-ofiyat-hero')), findsNothing);
        expect(
          find.byKey(const ValueKey('home-ofiyat-placeholder')),
          findsNothing,
        );
        expect(store('restaurant'), findsNothing);
        expect(find.byKey(const ValueKey('home-meal-shortcuts')), findsNothing);
        expect(store('disabled'), findsNothing);
        expect(
          tester.getSize(store('household')).width,
          tester.getSize(store('meat')).width,
        );
        expect(
          tester.getBottomLeft(store('meat')).dy,
          lessThan(tester.getTopLeft(store('earlier')).dy),
        );
        expect(
          tester.getBottomLeft(store('earlier')).dy,
          lessThan(tester.getTopLeft(store('later')).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('mehmon headerdagi til tugmasi locale tanlashni ochadi', (
    tester,
  ) async {
    final container = await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-language-button')));
    await tester.pumpAndSettle();
    expect(find.text('O‘zbekcha'), findsOneWidget);
    expect(find.text('Ўзбекча'), findsOneWidget);
    expect(find.text('Русский'), findsOneWidget);

    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(container.read(localeControllerProvider), AppLocale.ru);
  });

  testWidgets('manzil bo‘lmasa lokalizatsiyalangan fallback chiqadi', (
    tester,
  ) async {
    await pumpHome(
      tester,
      addresses: const [],
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();
    expect(find.text('Manzilni tanlang'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-address-button')), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 430.0]) {
    testWidgets(
      'Home has a wide meat row and two illustrated tiles at $width dp',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await pumpHome(
          tester,
          fetch: () async => const HomeData(banners: [], storeHub: _hub),
        );
        await tester.pumpAndSettle();

        final expectedWidth = ((width - 32) * .285).clamp(80.0, 110.0);
        for (final (wire, title) in [
          ('meat', 'Go‘sht mahsulotlari'),
          ('shashlik', 'Shashlik marinovka'),
          ('household', 'Uy-ro‘zg‘or mollari'),
        ]) {
          final photo = tester.getRect(
            find.byKey(ValueKey('home-store-photo-$wire')),
          );
          final label = tester.getRect(find.text(title));
          if (wire == 'meat') {
            expect(photo.width, closeTo(expectedWidth, 0.01));
            expect(photo.height, closeTo(expectedWidth * 0.82, 0.01));
            expect(label.left, greaterThan(photo.right));
          } else {
            expect(photo.width, greaterThan(expectedWidth));
            expect(label.top, greaterThanOrEqualTo(photo.bottom));
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'home controls expose one accessible tap and store text contrast',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpHome(
        tester,
        fetch: () async => const HomeData(banners: [], storeHub: _hub),
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(tester.element(find.byType(HomeScreen)));
      final actions = tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.getSemanticsData())
          .where((data) => data.hasAction(SemanticsAction.tap))
          .map((data) => '${data.label} ${data.tooltip}'.trim())
          .toList();
      for (final name in [
        l10n.homeSearchHint,
        l10n.profileLanguage,
        l10n.profileAddresses,
        l10n.homeOfiyatTitle,
        l10n.homeOfiyatOrderAction,
        'Xozmak',
        l10n.storeMeatAssortment,
      ]) {
        expect(
          actions.where((action) => action.contains(name)),
          hasLength(1),
          reason: 'Expected one "$name" action in $actions',
        );
      }
      final name = find.text(l10n.homeHouseholdBrand);
      final storeLabel = tester
          .getSemantics(find.byKey(const ValueKey('home-store-household')))
          .getSemanticsData()
          .label;
      expect(RegExp('Xozmak').allMatches(storeLabel).length, 1);
      final onWhite = AppTheme.light().colorScheme.surface.computeLuminance();
      for (final label in [name, find.text(l10n.homeHouseholdSubtitle)]) {
        final color = tester.widget<Text>(label).style!.color!;
        expect(
          (onWhite + .05) / (color.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
    },
  );

  testWidgets('light theme va home xatosi mustaqil chiziladi', (tester) async {
    var calls = 0;
    await pumpHome(
      tester,
      fetch: () async {
        if (++calls == 1) throw Exception('down');
        return const HomeData(banners: [], storeHub: []);
      },
    );
    await tester.pumpAndSettle();
    final retry = find.text('Qayta urinish');
    expect(retry, findsOneWidget);
    // Qidiruv bosh sahifa ma'lumotiga bog'liq emas — xatoda ham turadi.
    expect(find.text('Mahsulot yoki taom qidiring'), findsOneWidget);
    expect(find.text('Manzilni tanlang'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 1);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(retry, findsNothing);
  });

  testWidgets('count badge keeps the whole button accessible', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: BadgedIconButton(
              label: 'Savat',
              icon: Icons.shopping_bag_outlined,
              count: 123,
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.byTooltip('Savat, 123'), findsOneWidget);
    final badge = find.text('99+');
    expect(badge, findsOneWidget);
    await tester.tapAt(tester.getCenter(badge));
    expect(taps, 1);
  });

  testWidgets('home uses one ornament while stores load', (tester) async {
    final pending = Completer<HomeData>();
    await pumpHome(tester, fetch: () => pending.future);
    await tester.pump();

    expect(find.byType(OrnamentLoading), findsOneWidget);
    expect(find.byKey(const ValueKey('home-ofiyat-hero')), findsNothing);
    expect(
      find.byKey(const ValueKey('home-missing-product-card')),
      findsNothing,
    );
    pending.complete(const HomeData(banners: [], storeHub: _hub));
    await tester.pumpAndSettle();
    expect(find.byType(OrnamentLoading), findsNothing);
    expect(find.byKey(const ValueKey('home-ofiyat-hero')), findsOneWidget);
  });

  testWidgets('360dp directory shows enabled grocery in a separate row', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    final xozmak = tester.getRect(
      find.byKey(const ValueKey('home-store-household')),
    );
    final grocery = tester.getRect(
      find.byKey(const ValueKey('home-store-grocery')),
    );
    expect(xozmak.bottom, lessThan(grocery.top));
    expect(xozmak.width * 2 + 10, grocery.width);
    expect(xozmak.left, grocery.left);
    expect(
      tester.widget<Text>(find.text('Uy-ro‘zg‘or mollari')).style?.fontSize,
      17,
    );
    expect(tester.takeException(), isNull);
  });

  for (final (locale, assortment, size) in [
    (const Locale('uz'), 'Mol, qo‘y va ot go‘shti, qazi', const Size(430, 800)),
    (
      const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
      'Мол, қўй ва от гўшти, қази',
      const Size(320, 720),
    ),
    (
      const Locale('ru'),
      'Говядина, баранина, конина, казы',
      const Size(640, 360),
    ),
  ]) {
    testWidgets('full-size copy with $locale at 200% on $size', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await pumpHome(
        tester,
        fetch: () async => const HomeData(banners: [], storeHub: _hub),
        locale: locale,
        textScale: 2,
      );
      await tester.pumpAndSettle();
      final xozmak = tester.getRect(
        find.byKey(const ValueKey('home-store-household')),
      );
      final grocery = tester.getRect(
        find.byKey(const ValueKey('home-store-grocery')),
      );
      expect(xozmak.left, grocery.left);
      expect(xozmak.bottom, lessThan(grocery.top));
      final l10n = AppLocalizations.of(tester.element(find.byType(HomeScreen)));
      expect(find.text(l10n.homeOfiyatTitle), findsOneWidget);
      expect(find.text(l10n.homePreparedMeals), findsOneWidget);
      expect(find.text(l10n.homeOfiyatOrderAction), findsOneWidget);
      final ofiyatAction = find.byKey(const ValueKey('home-ofiyat-order'));
      await tester.ensureVisible(ofiyatAction);
      await tester.pumpAndSettle();
      expect(ofiyatAction.hitTestable(), findsOneWidget);
      final subtitle = find.text(assortment);
      final meatPhoto = find.byKey(const ValueKey('home-store-photo-meat'));
      final shashlikPhoto = find.byKey(
        const ValueKey('home-store-photo-shashlik'),
      );
      expect(
        tester.getTopLeft(subtitle).dy,
        greaterThan(tester.getBottomLeft(meatPhoto).dy),
      );
      expect(
        tester.getTopLeft(find.text(l10n.homeShashlikTitle)).dy,
        greaterThan(tester.getBottomLeft(shashlikPhoto).dy),
      );
      expect(tester.widget<Text>(subtitle).maxLines, isNull);
      await tester.ensureVisible(subtitle);
      await tester.pumpAndSettle();
      expect(subtitle.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('home header remains tappable while the stores scroll beneath', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    final header = find.byKey(const ValueKey('home-fixed-header'));
    final scroll = find.byKey(const PageStorageKey('home-scroll'));
    final headerBounds = tester.getRect(header);
    expect(tester.getTopLeft(scroll).dy, headerBounds.bottom);
    await tester.drag(scroll, const Offset(0, -340));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('home-ofiyat-wordmark')).hitTestable(),
      findsNothing,
    );
    expect(tester.getRect(header), headerBounds);
    for (final id in ['address', 'language']) {
      expect(
        find.byKey(ValueKey('home-$id-button')).hitTestable(),
        findsOneWidget,
      );
    }
    expect(
      find.byKey(const ValueKey('home-search-field')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone header: manzil va belgilar bir qatorda, ostida qidiruv', (
    tester,
  ) async {
    await tester.runAsync(() {
      final font = FontLoader(AppTheme.fontFamily)
        ..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'));
      return font.load();
    });
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pumpHome(
      tester,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    final language = tester.getRect(
      find.byKey(const ValueKey('home-language-button')),
    );
    final address = tester.getRect(
      find.byKey(const ValueKey('home-address-button')),
    );
    final search = tester.getRect(
      find.byKey(const ValueKey('home-search-field')),
    );
    expect(address.center.dy, closeTo(language.center.dy, 0.01));
    expect(search.top - language.bottom, 8);
    expect(search.bottom - language.top, 104);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kirgan mijoz: qo‘ng‘iroq bor, til tugmasi profilda', (
    tester,
  ) async {
    await pumpHome(
      tester,
      authenticated: true,
      fetch: () async => const HomeData(banners: [], storeHub: _hub),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('home-notifications-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('home-language-button')), findsNothing);
    expect(find.text('Chilonzor 12-kvartal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
