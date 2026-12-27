import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../recommendations/domain/interaction_tracker.dart';

/// Ekran nomi va unga tegishli ID'lar (do'kon turi, tovar, kategoriya…).
class ScreenInfo {
  const ScreenInfo(this.name, [this.props = const {}]);

  final String name;
  final Map<String, Object?> props;

  String get key => '$name|$props';
}

/// Route manzilidan ekran nomi. Noma'lum yo'l — `null` (yozilmaydi).
///
/// Nomlar barqaror bo'lishi kerak: admin paneldagi hisobotlar shu nomlar
/// bo'yicha yig'iladi. Yangi route qo'shilsa — shu yerga ham qo'shiladi.
ScreenInfo? screenForLocation(Uri uri) {
  final path = uri.path;
  final segments = uri.pathSegments;
  switch (path) {
    case Routes.splash:
      return null; // yuklanish — ekran emas
    case Routes.home:
      return const ScreenInfo('home');
    case Routes.authPhone:
      return const ScreenInfo('auth_phone');
    case Routes.authOtp:
      return const ScreenInfo('auth_otp');
    case Routes.videos:
      return const ScreenInfo('videos');
    case Routes.cart:
      return const ScreenInfo('cart');
    case Routes.allOrders:
      return const ScreenInfo('orders');
    case Routes.profile:
      return const ScreenInfo('profile');
    case Routes.allFavorites:
      return const ScreenInfo('favorites');
    case Routes.blockedUsers:
      return const ScreenInfo('blocked_users');
    case Routes.stores:
      return const ScreenInfo('stores');
    case Routes.search:
      return const ScreenInfo('search');
    case Routes.notifications:
      return const ScreenInfo('notifications');
    case Routes.addresses:
      return const ScreenInfo('addresses');
    case Routes.requests:
      return const ScreenInfo('requests');
    case Routes.missingProductRequest:
      return const ScreenInfo('missing_product');
    case Routes.unsupportedStore:
      return const ScreenInfo('store_unsupported');
  }
  if (segments.isEmpty) return null;
  if (segments.first == 'addresses') return const ScreenInfo('address_form');
  if (segments.first != 'store' || segments.length < 3) return null;

  final store = <String, Object?>{'store_type': segments[1]};
  final rest = segments.sublist(3);
  ScreenInfo screen(String name, [Map<String, Object?> extra = const {}]) =>
      ScreenInfo(name, {...store, ...extra});

  switch (segments[2]) {
    case 'favorites':
      return screen('favorites');
    case 'catalog':
      if (rest.isEmpty) {
        final category = uri.queryParameters['category'];
        return screen('catalog', {
          if (category != null && category.isNotEmpty) 'category_id': category,
        });
      }
      return switch (rest.first) {
        'categories' => screen('categories'),
        'search' => screen('search'),
        'collection' when rest.length > 1 => screen('collection', {
          'collection_id': rest[1],
        }),
        'category' when rest.length > 1 => screen('category', {
          'category_id': rest[1],
        }),
        'family' when rest.length > 1 => screen('family', {
          'product_id': ?uri.queryParameters['product'],
        }),
        'product' when rest.length > 1 => screen('product_detail', {
          'product_id': rest[1],
        }),
        _ => null,
      };
    case 'cart':
      if (rest.isEmpty) return screen('cart');
      if (rest.contains('address')) {
        return screen(
          rest.last == 'select' ? 'address_select' : 'address_form',
        );
      }
      return rest.first == 'checkout' ? screen('checkout') : null;
    case 'orders':
      if (rest.isEmpty) return screen('orders');
      final order = {'order_id': rest.first};
      if (rest.length == 1) return screen('order_detail', order);
      return switch (rest[1]) {
        'map' => screen('order_map', order),
        'details' => screen('order_details', order),
        _ => null,
      };
  }
  return null;
}

/// Ekranlar bo'yicha yo'l: manzil o'zgarganda `screen_view` yozadi.
///
/// `NavigatorObserver` emas: pastki navbar tabi almashganda observer'ga
/// hodisa kelmaydi, router delegati esa har o'zgarishda xabar beradi.
class ScreenTracker {
  ScreenTracker(this._record);

  final void Function(String name, Map<String, Object?> props) _record;
  ScreenInfo? _last;

  /// Joriy ekran (marshrut bo'lmagan oynalar uchun `from` sifatida).
  String? get current => _last?.name;

  void onLocation(Uri uri) {
    final info = screenForLocation(uri);
    if (info == null || info.key == _last?.key) return;
    _show(info);
  }

  /// Marshrut bo'lmagan oyna (bottom sheet): taom oynasi, do'kon tanlash.
  /// Yopilganda ostidagi ekran qayta yozilmaydi — u ochiq turgan edi.
  void showOverlay(String name, [Map<String, Object?> props = const {}]) {
    final from = _last?.name;
    _record(name, {...props, 'from': ?from, 'overlay': true});
  }

  void _show(ScreenInfo info) {
    final from = _last?.name;
    _last = info;
    _record(info.name, {...info.props, 'from': ?from});
  }
}

final screenTrackerProvider = Provider<ScreenTracker>((ref) {
  return ScreenTracker((name, props) {
    if (!ref.mounted) return;
    ref.read(interactionTrackerProvider).recordScreen(name, props: props);
  });
});

/// Router yaratilganda bir marta ulanadi (`appRouterProvider`).
void attachScreenTracker(Ref ref, GoRouter router) {
  void onChange() {
    if (!ref.mounted) return;
    final configuration = router.routerDelegate.currentConfiguration;
    if (configuration.isEmpty || configuration.isError) return;
    try {
      final location = AppBackCoordinator.of(router).location;
      ref.read(screenTrackerProvider).onLocation(Uri.parse(location));
    } on Object {
      // Analitika navigatsiyani hech qachon buzmasin.
    }
  }

  router.routerDelegate.addListener(onChange);
  ref.onDispose(() => router.routerDelegate.removeListener(onChange));
}
