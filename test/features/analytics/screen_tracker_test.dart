import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/features/analytics/domain/screen_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

/// Route manzili → ekran nomi va ekranlar bo'yicha yo'l.
void main() {
  ScreenInfo? at(String location) => screenForLocation(Uri.parse(location));

  test('asosiy ekranlar', () {
    expect(at(Routes.home)!.name, 'home');
    expect(at(Routes.videos)!.name, 'videos');
    expect(at(Routes.cart)!.name, 'cart');
    expect(at(Routes.allOrders)!.name, 'orders');
    expect(at(Routes.profile)!.name, 'profile');
    expect(at(Routes.allFavorites)!.name, 'favorites');
    expect(at(Routes.search)!.name, 'search');
    expect(at(Routes.notifications)!.name, 'notifications');
    expect(at(Routes.stores)!.name, 'stores');
    expect(at(Routes.addresses)!.name, 'addresses');
    expect(at(Routes.addressNew)!.name, 'address_form');
    expect(at(Routes.addressEdit('a1'))!.name, 'address_form');
    expect(at(Routes.missingProductRequest)!.name, 'missing_product');
    expect(
      at(Routes.authPhoneFor(returnTo: '/cart', modal: true))!.name,
      'auth_phone',
    );
    expect(at(Routes.authOtp)!.name, 'auth_otp');
    expect(at(Routes.splash), isNull);
    expect(at('/nomalum/yol'), isNull);
  });

  test('do‘kon ekranlari ID’lari bilan', () {
    final catalog = at(Routes.storeCatalog('household', categoryId: 'c1'))!;
    expect(catalog.name, 'catalog');
    expect(catalog.props, {'store_type': 'household', 'category_id': 'c1'});

    expect(at(Routes.storeCatalog('grocery'))!.props, {
      'store_type': 'grocery',
    });
    expect(at(Routes.householdCategories)!.name, 'categories');
    expect(at(Routes.storeCatalogSearch('household'))!.name, 'search');

    final product = at(Routes.productDetail('household', 'p1'))!;
    expect(product.name, 'product_detail');
    expect(product.props, {'store_type': 'household', 'product_id': 'p1'});

    final category = at(
      Routes.storeCategoryProducts('household', 'c2', query: 'choy'),
    )!;
    expect(category.name, 'category');
    expect(category.props['category_id'], 'c2');

    final collection = at(
      Routes.storeCollectionProducts('household', '14', title: 'Qish'),
    )!;
    expect(collection.props, {
      'store_type': 'household',
      'collection_id': '14',
    });

    final family = at(Routes.shashlikFamily('qoy', productId: 'p9'))!;
    expect(family.name, 'family');
    expect(family.props, {'store_type': 'shashlik', 'product_id': 'p9'});

    expect(at(Routes.storeFavorites('grocery'))!.name, 'favorites');
    expect(at(Routes.storeCartFor('grocery', focus: 'x'))!.name, 'cart');
    expect(at(Routes.checkout('grocery'))!.name, 'checkout');
    expect(at(Routes.deliveryAddressSelect('grocery'))!.name, 'address_select');
    expect(
      at(Routes.cartDeliveryAddressSelect('grocery'))!.name,
      'address_select',
    );
    expect(at(Routes.deliveryAddressNew('grocery'))!.name, 'address_form');
    expect(
      at(Routes.checkoutAddressEdit('grocery', 'a1'))!.name,
      'address_form',
    );
    expect(
      at(Routes.cartDeliveryAddressEdit('grocery', 'a1'))!.name,
      'address_form',
    );

    expect(at(Routes.storeOrders('restaurant'))!.name, 'orders');
    final order = at(Routes.orderDetail('restaurant', 'o1', autoPay: true))!;
    expect(order.name, 'order_detail');
    expect(order.props, {'store_type': 'restaurant', 'order_id': 'o1'});
    expect(at(Routes.orderMap('restaurant', 'o1'))!.name, 'order_map');
    expect(at(Routes.orderSummary('restaurant', 'o1'))!.name, 'order_details');
  });

  test('yo‘l: takror yozilmaydi, oldingi ekran `from`da', () {
    final seen = <(String, Map<String, Object?>)>[];
    final tracker = ScreenTracker((name, props) => seen.add((name, props)));

    tracker
      ..onLocation(Uri.parse(Routes.splash))
      ..onLocation(Uri.parse(Routes.home))
      ..onLocation(Uri.parse(Routes.home))
      ..onLocation(Uri.parse(Routes.productDetail('household', 'p1')))
      // Boshqa tovar — yangi ekran (nomi bir xil, ID boshqa).
      ..onLocation(Uri.parse(Routes.productDetail('household', 'p2')))
      ..onLocation(Uri.parse(Routes.home));

    expect(seen.map((e) => e.$1), [
      'home',
      'product_detail',
      'product_detail',
      'home',
    ]);
    expect(seen[0].$2, isEmpty);
    expect(seen[1].$2, {
      'store_type': 'household',
      'product_id': 'p1',
      'from': 'home',
    });
    expect(seen[2].$2['from'], 'product_detail');
    expect(seen[3].$2, {'from': 'product_detail'});
    expect(tracker.current, 'home');
  });

  test('marshrut bo‘lmagan oyna joriy ekranni almashtirmaydi', () {
    final seen = <(String, Map<String, Object?>)>[];
    final tracker = ScreenTracker((name, props) => seen.add((name, props)))
      ..onLocation(Uri.parse(Routes.storeCatalog('restaurant')))
      ..showOverlay('dish_detail', {'product_id': 'd1'});

    expect(seen.last.$1, 'dish_detail');
    expect(seen.last.$2, {
      'product_id': 'd1',
      'from': 'catalog',
      'overlay': true,
    });
    expect(tracker.current, 'catalog');
    // Oyna yopilgach o'sha ekran qayta yozilmaydi.
    tracker.onLocation(Uri.parse(Routes.storeCatalog('restaurant')));
    expect(seen, hasLength(2));
  });
}
