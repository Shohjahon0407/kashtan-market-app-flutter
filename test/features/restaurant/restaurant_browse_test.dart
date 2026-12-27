import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_browse.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_menu.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/restaurant_fixtures.dart';

void main() {
  test(
    'Pairings depend on main, skip occupied sizes and unavailable sides',
    () {
      final soup = restaurantDish(
        'soup',
        'Lagmon',
        category: restaurantCategory('soups', 'Shorva'),
      );
      final rice = restaurantDish(
        'rice',
        'Palov',
        category: restaurantCategory('rice', 'Oshlar'),
      );
      final bread = restaurantDish(
        'bread',
        'Non',
        category: restaurantCategory('non', 'Non'),
      );
      final salads = restaurantCategory('salads', 'Salatlar');
      final sides = sizeGroupDishes('salad', 'Achchiq-chuchuk', [
        sizeMember(restaurantDish('small', 'Achchiq', category: salads), '0.5'),
        sizeMember(restaurantDish('large', 'Achchiq', category: salads), '1'),
      ]);
      final sold = restaurantDish(
        'drink',
        'Choy',
        category: restaurantCategory('drinks', 'Choy'),
        soldOut: true,
      );
      final menu = RestaurantBrowse.fromMenu(
        buildRestaurantMenu(
          storeName: 'Ofiyat',
          categories: const [],
          dishes: [rice, soup, bread, sold, ...sides],
        ),
      );
      expect(menu.pairings([rice]).map((dish) => dish.id), ['small', 'bread']);
      expect(menu.pairings([soup]), [bread]);
      expect(menu.pairings([rice, sides.last, bread]), isEmpty);
      expect(menu.pairings([bread]), isEmpty);
    },
  );
  test(
    'Ofiyat groups each product once and keeps CRM links including children',
    () {
      final soup = restaurantCategory('first', '1-TAOMLAR');
      final mains = restaurantCategory('second', '2-TAOMLAR');
      final fish = restaurantCategory('fish', 'Baliq');
      final halim = restaurantCategory('halim', 'Xalim');
      final beshbarmoq = restaurantCategory('besh', 'Beshbarmoq');
      final osh = restaurantCategory('osh', 'Oshlar');
      final set = restaurantCategory('set', 'Komplekt osh', parent: 'osh');
      final grill = restaurantCategory('grill', 'Shashlik');
      final bread = restaurantCategory('bread', 'Non');
      final somsa = restaurantCategory('somsa', 'Somsa');
      final unknown = restaurantCategory('new', 'CRM category');
      final empty = restaurantCategory('empty', 'Muzqaymoq');
      final lagmon = restaurantDish('lagmon', 'Lagmon', category: soup);
      final dishes = [
        lagmon,
        lagmon,
        restaurantDish('d1', 'Manti', category: mains),
        restaurantDish('d2', 'Baliq', category: fish),
        restaurantDish('d3', 'Halim', category: halim),
        restaurantDish('d4', 'Beshbarmoq', category: beshbarmoq),
        restaurantDish('d5', 'Osh komplekt', category: set),
        restaurantDish('d6', 'Shashlik', category: grill),
        restaurantDish('d7', 'Non', category: bread),
        restaurantDish('d8', 'Somsa', category: somsa),
        restaurantDish('d9', 'Yangi', category: unknown),
        restaurantDish('d10', 'Kategoriyasiz', category: null),
      ];
      final menu = buildRestaurantMenu(
        storeName: 'Ofiyat',
        categories: [
          soup,
          mains,
          fish,
          halim,
          beshbarmoq,
          osh,
          grill,
          bread,
          somsa,
          empty,
        ],
        dishes: dishes,
      );

      final browse = RestaurantBrowse.fromMenu(menu);
      expect(browse.sections.map((section) => section.category), [
        RestaurantCategory.osh,
        RestaurantCategory.soup,
        RestaurantCategory.mains,
        RestaurantCategory.grill,
        RestaurantCategory.bread,
        RestaurantCategory.other,
      ]);
      expect(browse.resolve('osh'), same(browse.resolve('set')));
      expect(browse.resolve('oshlar')!.dishes.single.id, 'd5');
      expect(browse.resolve('empty'), isNull);
      final mainMenu = browse.resolve('halim')!;
      expect(mainMenu, same(browse.resolve('fish')));
      expect(mainMenu.dishes.map((dish) => dish.id), ['d1', 'd2']);
      expect(mainMenu.extraGroups[RestaurantDishGroup.halim]!.single.id, 'd3');
      expect(
        mainMenu.extraGroups[RestaurantDishGroup.beshbarmoq]!.single.id,
        'd4',
      );
      expect(browse.resolve('new')!.category, RestaurantCategory.other);
      final all = [
        for (final section in browse.sections) ...[
          ...section.dishes,
          for (final group in section.extraGroups.values) ...group,
        ],
      ].map((dish) => dish.id);
      expect(all, unorderedEquals(dishes.map((dish) => dish.id).toSet()));
    },
  );

  test(
    'known CRM UUIDs work without a landing response or predictable translations',
    () {
      const oshId = '78b3e1c7-45b7-4710-bdb4-028e2f72cd48';
      final child = restaurantCategory(
        'kg-id',
        'Любое название',
        parent: oshId,
      );
      final drink = restaurantCategory(
        'e7a9e854-157f-4a39-843a-c0fd2762a47e',
        'Компот',
      );
      final browse = RestaurantBrowse.fromMenu(
        buildRestaurantMenu(
          storeName: null,
          categories: const [],
          dishes: [
            restaurantDish('d1', 'Плов', category: child),
            restaurantDish('d2', 'Компот', category: drink),
          ],
        ),
      );
      expect(browse.resolve(oshId)!.category, RestaurantCategory.osh);
      expect(browse.resolve('kg-id'), same(browse.resolve(oshId)));
      expect(browse.resolve(drink.id)!.category, RestaurantCategory.drinks);
    },
  );
}
