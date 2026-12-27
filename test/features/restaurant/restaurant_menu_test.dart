import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/dish_search.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_menu.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:flutter_test/flutter_test.dart';

ProductCategory _category(String id, String name, {String? parent}) =>
    ProductCategory(
      id: id,
      name: name,
      storeTypeWire: 'restaurant',
      parentId: parent,
    );

ProductSummary _dish(
  String id,
  String name, {
  ProductCategory? category,
  bool purchasable = true,
  bool soldOut = false,
  int sortOrder = 0,
  String? image,
}) => ProductSummary(
  id: id,
  name: name,
  description: '',
  price: '10000.00',
  imageUrl: image,
  unit: 'dona',
  isPurchasable: purchasable,
  isSoldOut: soldOut,
  sortOrder: sortOrder,
  storeTypeWire: 'restaurant',
  variants: const [],
  category: category,
);

void main() {
  test('Queries rank the name before aliases and match localized sizes', () {
    final menu = buildRestaurantMenu(
      storeName: 'Ofiyat',
      categories: const [],
      dishes: [
        _dish('p', 'Palov'),
        _dish('o', 'Osh 1 kg'),
        _dish('s', 'Sho‘rva'),
        _dish('h', 'Halim 0.7'),
        _dish('g', 'Go‘sht'),
      ],
    );
    expect(menu.search('osh').map((d) => d.id), ['o', 'p']);
    expect(menu.search('плов 1kg').single.id, 'o');
    expect(menu.search('shurpa').single.id, 's');
    expect(menu.search('xalim 0,7').single.id, 'h');
  });
  final first = _category('c1', '1-TAOMLAR');
  final osh = _category('c2', 'Oshlar');
  final empty = _category('c3', 'Muzqaymoq');
  final oshKg = _category('c2-kg', 'Osh kg', parent: 'c2');

  group('buildRestaurantMenu', () {
    test('landing flags use current menu items, order and availability', () {
      Map<String, String> preview(String id) => {
        'id': id,
        'name': 'Old name',
        'price': '99',
        'store_type': 'restaurant',
      };
      final landing = StoreLandingData.fromJson({
        'featured_products': [preview('a'), preview('missing')],
        'popular_products': [
          preview('b'),
          preview('sold'),
          preview('a'),
          preview('b'),
        ],
      });
      final fresh = _dish('a', 'Hozirgi taom', category: first);
      final menu = buildRestaurantMenu(
        storeName: 'Ofiyat',
        categories: [first],
        dishes: [
          fresh,
          _dish('b', 'Osh', category: first),
          _dish('sold', 'Tugagan taom', category: first, soldOut: true),
        ],
        productSections: landing.sections,
      );
      expect(menu.recommended.single, same(fresh));
      expect(menu.recommended.single.price, '10000.00');
      expect(menu.popular.map((dish) => dish.id), ['b', 'a']);
    });

    test('bola kategoriyadagi taom ota bo\'limiga tushadi', () {
      final menu = buildRestaurantMenu(
        storeName: 'Ofiyat',
        categories: [first, osh, empty],
        dishes: [
          _dish('a', "To'y oshi", category: osh),
          _dish('b', 'Osh 1 kg', category: oshKg),
          _dish('c', 'Qaynatma', category: first),
        ],
      );

      expect(menu.storeName, 'Ofiyat');
      expect(menu.sections.map((s) => s.id), ['c1', 'c2']);
      expect(menu.sections[1].dishes.map((d) => d.id), ['b', 'a']);
    });

    test('landing tartibi saqlanadi, bo\'sh bo\'limlar yashiriladi', () {
      final menu = buildRestaurantMenu(
        storeName: null,
        categories: [osh, empty, first],
        dishes: [
          _dish('a', 'Lagmon', category: first),
          _dish('b', 'Palov', category: osh),
        ],
      );

      expect(menu.sections.map((s) => s.title), ['Oshlar', '1-TAOMLAR']);
      expect(menu.storeName, isNull);
    });

    test('noma\'lum va kategoriyasiz taomlar oxiriga tushadi', () {
      final menu = buildRestaurantMenu(
        storeName: '  ',
        categories: [first],
        dishes: [
          _dish('x', 'Sirli taom'),
          _dish('y', 'Kompot', category: _category('z', 'Ichimliklar')),
          _dish('a', 'Lagmon', category: first),
        ],
      );

      expect(menu.storeName, isNull);
      expect(menu.sections.map((s) => s.id), ['c1', 'z', '']);
      expect(menu.sections[1].title, 'Ichimliklar');
      expect(menu.dishes.map((d) => d.id), ['a', 'y', 'x']);
    });

    test('bo\'lim ichida A→Z, tugaganlar oxirida', () {
      final menu = buildRestaurantMenu(
        storeName: null,
        categories: [first],
        dishes: [
          _dish('1', 'Shurva', category: first),
          _dish('2', 'Chuchvara', category: first, soldOut: true),
          _dish('3', 'Lagmon', category: first),
          _dish('4', 'Manti', category: first, purchasable: false),
        ],
      );

      expect(menu.dishes.map((d) => d.name), [
        'Lagmon',
        'Shurva',
        'Chuchvara',
        'Manti',
      ]);
    });

    test('admin tartibi: >0 o\'sish bo\'yicha, 0 lar keyin A→Z', () {
      final menu = buildRestaurantMenu(
        storeName: null,
        categories: [first],
        dishes: [
          _dish('1', 'Achchiq', category: first),
          _dish('2', 'Somsa', category: first, sortOrder: 2),
          _dish('3', 'Baliq', category: first, sortOrder: 1),
          _dish('4', 'Beshbarmoq', category: first),
          // Tugagan taom admin tartibida 1-bo'lsa ham oxirida.
          _dish('5', 'Xalim', category: first, sortOrder: 1, soldOut: true),
        ],
      );

      expect(menu.dishes.map((d) => d.name), [
        'Baliq',
        'Somsa',
        'Achchiq',
        'Beshbarmoq',
        'Xalim',
      ]);
    });

    test('banner taomlari: admin tartibi, yo\'q/tugagan tashlanadi', () {
      StoreBanner banner(String product, {String? image, String badge = ''}) =>
          StoreBanner(
            id: 'b-$product',
            title: '',
            subtitle: '',
            actionType: 'product',
            targetProductId: product,
            imageUrl: image,
            badge: badge,
          );
      final menu = buildRestaurantMenu(
        storeName: null,
        categories: [first],
        dishes: [
          _dish('fish', 'Baliq', category: first, image: 'fish.jpg'),
          _dish('halim', 'Xalim', category: first),
          _dish('somsa', 'Somsa', category: first, soldOut: true),
          _dish('osh', 'Osh', category: first, purchasable: false),
        ],
        topBanners: [
          banner('halim', image: 'halim-banner.jpg', badge: ' Xit '),
          banner('missing'),
          banner('fish'),
          banner('somsa'),
          banner('osh'),
          // Takror va boshqa turdagi banner chiqmaydi.
          banner('fish'),
          const StoreBanner(
            id: 'cat',
            title: 'Bo\'lim',
            subtitle: '',
            actionType: 'category',
            targetCategoryId: 'first',
          ),
        ],
      );

      expect(menu.featured.map((f) => f.dish.id), ['halim', 'fish']);
      expect(menu.featured.first.imageUrl, 'halim-banner.jpg');
      expect(menu.featured.first.badge, 'Xit');
      // Maxsus rasm bo'lmasa — taomning o'z rasmi.
      expect(menu.featured.last.imageUrl, 'fish.jpg');
    });

    test('sectionIndexOf ota va bola kategoriya id bilan ishlaydi', () {
      final menu = buildRestaurantMenu(
        storeName: null,
        categories: [first, osh],
        dishes: [
          _dish('a', 'Lagmon', category: first),
          _dish('b', 'Osh 1 kg', category: oshKg),
        ],
      );

      expect(menu.sectionIndexOf('c2'), 1);
      expect(menu.sectionIndexOf('c2-kg'), 1);
      expect(menu.sectionIndexOf('nope'), -1);
      expect(menu.sectionIndexOf(null), -1);
    });
  });

  group('qidiruv', () {
    final menu = buildRestaurantMenu(
      storeName: null,
      categories: [first],
      dishes: [
        _dish('a', 'Go‘shtli osh', category: first),
        _dish('b', 'Qo‘y go‘shti kabob', category: first),
        _dish('c', 'Lagmon', category: first),
      ],
    );

    test('bo\'sh so\'rov hammasini qaytaradi', () {
      expect(menu.search('  '), hasLength(3));
    });

    test('har bir so\'z bo\'lishi kerak', () {
      expect(menu.search('gosht osh').map((d) => d.id), ['a']);
      expect(menu.search('kabob').map((d) => d.id), ['b']);
    });

    test('apostrof turlari va kirill yozuvi', () {
      expect(menu.search("go'sht").map((d) => d.id), ['a', 'b']);
      expect(menu.search('goʻsht').map((d) => d.id), ['a', 'b']);
      expect(menu.search('ЛАГМОН').map((d) => d.id), ['c']);
    });

    test('dishMatches katta-kichik harfga sezgir emas', () {
      expect(dishMatches('Lagmon', 'LAG'), isTrue);
      expect(dishMatches('Lagmon', 'osh'), isFalse);
    });
  });

  test('JSON: sort_order va top_banners (yorliq bilan) o\'qiladi', () {
    final landing = StoreLandingData.fromJson({
      'top_banners': [
        {
          'id': 't1',
          'action_type': 'product',
          'target_product_id': 'p1',
          'badge': 'Xit',
          'image': null,
        },
      ],
      'banners': [
        {'id': 'b1', 'title': 'Aksiya'},
      ],
    });
    expect(landing.topBanners.single.targetProductId, 'p1');
    expect(landing.topBanners.single.badge, 'Xit');
    // Eski birlashtirilgan ro'yxat o'zgarmagan.
    expect(landing.banners.map((b) => b.id), ['t1', 'b1']);

    expect(ProductSummary.fromJson({'id': 'p1', 'sort_order': 3}).sortOrder, 3);
    // Eski backend maydonni yubormasa — 0 (tartiblanmagan).
    expect(ProductSummary.fromJson({'id': 'p1'}).sortOrder, 0);
  });
}
