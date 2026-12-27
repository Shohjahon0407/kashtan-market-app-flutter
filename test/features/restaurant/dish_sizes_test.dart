import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/dish_sizes.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_browse.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_menu.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/restaurant_fixtures.dart';

void main() {
  final osh = restaurantCategory('osh', 'Oshlar');
  final oshKg = restaurantCategory('osh-kg', 'Osh kg');
  final halim = restaurantCategory('halim', 'Xalim');

  List<ProductSummary> achchiq({bool plainSoldOut = false}) =>
      sizeGroupDishes('g-achchiq', 'Achchiq osh', [
        sizeMember(
          restaurantDish(
            'small',
            'Achchiq osh 0.7',
            category: osh,
            price: '40000.00',
          ),
          '0.7 porsiya',
          grams: 300,
        ),
        sizeMember(
          restaurantDish(
            'plain',
            'Achchiq osh',
            category: osh,
            price: '50000.00',
            soldOut: plainSoldOut,
          ),
          '1 porsiya',
          grams: 450,
        ),
        sizeMember(
          restaurantDish(
            'kilo',
            'Achchiq osh 1kg',
            category: oshKg,
            price: '100000.00',
          ),
          '1 kg',
          grams: 1000,
        ),
      ], defaultId: 'plain');

  group('size_group JSON', () {
    test('to‘liq blok o‘qiladi, gramm 0 — null', () {
      final product = ProductSummary.fromJson({
        'id': 'small',
        'name': 'Achchiq osh 0.7',
        'price': '40000.00',
        'serving_grams': 300,
        'size_group': {
          'id': 'g1',
          'name': 'Achchiq osh',
          'label': '0.7 porsiya',
          'default_product_id': 'plain',
          'price_min': '40000.00',
          'price_max': '100000.00',
          'sizes': [
            {
              'product_id': 'small',
              'label': '0.7 porsiya',
              'price': '40000.00',
              'serving_grams': 300,
              'is_sold_out': false,
              'is_purchasable': true,
            },
            {
              'product_id': 'kilo',
              'label': '1 kg',
              'price': '100000.00',
              'serving_grams': 0,
              'is_sold_out': true,
              'is_purchasable': false,
            },
          ],
        },
      });
      final group = product.sizeGroup!;
      expect(product.hasSizes, isTrue);
      expect(product.servingGrams, 300);
      expect(group.name, 'Achchiq osh');
      expect(group.label, '0.7 porsiya');
      expect(group.defaultProductId, 'plain');
      expect(group.hasPriceRange, isTrue);
      expect(group.sizes.map((size) => size.productId), ['small', 'kilo']);
      expect(group.sizes.last.servingGrams, isNull);
      expect(group.sizes.last.isOrderable, isFalse);
    });

    test('yo‘q, buzilgan yoki 2 dan kam o‘lcham — null', () {
      expect(SizeGroup.tryParse(null), isNull);
      expect(SizeGroup.tryParse('x'), isNull);
      expect(
        SizeGroup.tryParse({
          'id': 'g1',
          'sizes': [
            {'product_id': 'a', 'label': '1', 'price': '1.00'},
          ],
        }),
        isNull,
      );
      expect(
        SizeGroup.tryParse({
          'sizes': [
            {'product_id': 'a', 'price': '1.00'},
            {'product_id': 'b', 'price': '2.00'},
          ],
        }),
        isNull,
      );
      final product = ProductSummary.fromJson({'id': 'a', 'size_group': null});
      expect(product.hasSizes, isFalse);
      expect(product.servingGrams, isNull);
    });
  });

  group('collapseSizes', () {
    test('guruh bitta, tartib saqlanadi, vakil — asosiy o‘lcham', () {
      final lone = restaurantDish('lagmon', 'Lagmon', category: osh);
      final dishes = [lone, ...achchiq()];
      final collapsed = collapseSizes(dishes);
      expect(collapsed.map((dish) => dish.id), ['lagmon', 'plain']);
      expect(dishTitle(collapsed.last), 'Achchiq osh');
      expect(dishTitle(lone), 'Lagmon');
    });

    test(
      'asosiy o‘lcham tugagan — keyingi sotuvdagisi, hammasi tugagan — asosiy',
      () {
        expect(collapseSizes(achchiq(plainSoldOut: true)).single.id, 'small');

        final allGone = sizeGroupDishes('g', 'Non', [
          sizeMember(
            restaurantDish('a', 'Non', category: osh, soldOut: true),
            '1 dona',
          ),
          sizeMember(
            restaurantDish('b', 'Non 3.5', category: osh, soldOut: true),
            '3.5',
          ),
        ], defaultId: 'b');
        expect(collapseSizes(allGone).single.id, 'b');
      },
    );

    test('ro‘yxatda guruhning faqat bir qismi bo‘lsa — o‘sha a‘zolardan', () {
      final kiloOnly = achchiq().where((dish) => dish.id == 'kilo').toList();
      expect(collapseSizes(kiloOnly).single.id, 'kilo');
    });

    test('savat va karta nomlari', () {
      final small = achchiq().first;
      expect(dishLineName(small), 'Achchiq osh · 0.7 porsiya');
      expect(dishGroupKey(small), 'g-achchiq');
      final lone = restaurantDish('lagmon', 'Lagmon', category: osh);
      expect(dishLineName(lone), 'Lagmon');
      expect(dishGroupKey(lone), 'lagmon');
    });

    test('forSize — menyuda yo‘q o‘lcham uchun vaqtinchalik mahsulot', () {
      final small = achchiq().first;
      final kilo = small.forSize(small.sizeGroup!.sizes.last);
      expect(kilo.id, 'kilo');
      expect(kilo.price, '100000.00');
      expect(kilo.servingGrams, 1000);
      expect(kilo.sizeGroup!.label, '1 kg');
      expect(dishLineName(kilo), 'Achchiq osh · 1 kg');
    });
  });

  group('menyu', () {
    RestaurantMenu menuOf(
      List<ProductSummary> dishes, {
      List<ProductSection> sections = const [],
    }) => buildRestaurantMenu(
      storeName: 'Ofiyat',
      categories: [osh, oshKg, halim],
      dishes: dishes,
      productSections: sections,
    );

    test('Oshlar + Osh kg bitta bo‘limda — bitta karta', () {
      final toy = restaurantDish('toy', "To'y oshi", category: osh);
      final browse = RestaurantBrowse.fromMenu(menuOf([toy, ...achchiq()]));
      final section = browse.resolve('oshlar')!;
      expect(
        section.dishes.map((dish) => dish.id),
        unorderedEquals(['toy', 'plain']),
      );
    });

    test('Xalim qo‘shimcha guruhi ham bitta karta', () {
      final xalim = sizeGroupDishes('g-xalim', 'Xalim', [
        sizeMember(
          restaurantDish('x35', 'Xalim 35', category: halim),
          "35 ming so'mlik",
        ),
        sizeMember(restaurantDish('x', 'Xalm', category: halim), '1 porsiya'),
        sizeMember(restaurantDish('x1', 'Xalm 1 kg', category: halim), '1 kg'),
      ], defaultId: 'x');
      final browse = RestaurantBrowse.fromMenu(menuOf(xalim));
      final mains = browse.sections.singleWhere(
        (section) => section.category == RestaurantCategory.mains,
      );
      expect(mains.extraGroups[RestaurantDishGroup.halim]!.map((d) => d.id), [
        'x',
      ]);
    });

    test('qidiruv: guruh nomi bo‘yicha, natijada bitta karta', () {
      final xalim = sizeGroupDishes('g-xalim', 'Xalim', [
        sizeMember(restaurantDish('x', 'Xalm', category: halim), '1 porsiya'),
        sizeMember(restaurantDish('x1', 'Xalm 1 kg', category: halim), '1 kg'),
      ]);
      final menu = menuOf([...achchiq(), ...xalim]);
      expect(menu.search('achchiq').map((dish) => dish.id), ['plain']);
      expect(menu.search('xalim').map((dish) => dish.id), ['x']);
      expect(menu.search('osh').map((dish) => dish.id), ['plain']);
    });

    test('tavsiya qatorida bir guruh bir marta', () {
      final dishes = achchiq();
      final menu = menuOf(
        dishes,
        sections: [ProductSection(id: 'popular', title: '', products: dishes)],
      );
      expect(menu.popular.map((dish) => dish.id), ['small']);
    });
  });
}
