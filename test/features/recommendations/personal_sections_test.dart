import 'package:beshkashtan_customer/features/catalog/domain/search_suggestions_provider.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/personal_sections_provider.dart';
import 'package:beshkashtan_customer/features/store/data/store_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> productJson(String id) => {
  'id': id,
  'name': 'Mahsulot $id',
  'price': '35000.00',
  'main_image': '/media/$id.jpg',
  'is_purchasable': true,
  'store_type': 'household',
};

ProductSection section(String id) =>
    ProductSection(id: id, title: id, products: const []);

void main() {
  test('shaxsiy bo‘limlar: reco- prefiksi, kam tovarli bo‘lim tashlanadi', () {
    final sections = parsePersonalSections({
      'sections': [
        {
          'id': 'for_you',
          'kind': 'for_you',
          'title': 'Siz uchun',
          'subtitle': 'Qiziqishlaringiz asosida',
          'products': [productJson('a'), productJson('b')],
        },
        {
          'kind': 'recently_viewed',
          'title': 'Yaqinda ko‘rganlaringiz',
          'products': [productJson('c')],
        },
        {
          'kind': 'similar_to',
          'title': '',
          'products': [productJson('d'), productJson('e')],
        },
        'buzuq',
      ],
    });

    expect(sections, hasLength(1));
    final forYou = sections.single;
    expect(forYou.id, 'reco-for_you');
    expect(forYou.isPersonal, isTrue);
    expect(forYou.isMerch, isFalse);
    expect(forYou.isServerDriven, isTrue);
    expect(forYou.subtitle, 'Qiziqishlaringiz asosida');
    expect(forYou.products.map((p) => p.id), ['a', 'b']);
    expect(parsePersonalSections(null), isEmpty);
    expect(parsePersonalSections({'sections': 'x'}), isEmpty);
  });

  test(
    'tartib: «Siz uchun», ikki vitrina bo‘limi, qolgan shaxsiy, qolganlar',
    () {
      final personal = [
        section('reco-for_you'),
        section('reco-recently_viewed'),
      ];
      final landing = [for (var i = 1; i <= 4; i++) section('merch-$i')];

      expect(mergeStoreSections(personal, landing).map((s) => s.id), [
        'reco-for_you',
        'merch-1',
        'merch-2',
        'reco-recently_viewed',
        'merch-3',
        'merch-4',
      ]);
      // Shaxsiy bo'lim yo'q (eski backend, xato) — vitrina o'zgarishsiz.
      expect(mergeStoreSections(const [], landing), same(landing));
    },
  );

  test('qidiruv tavsiyalari tolerant o‘qiladi', () {
    final suggestions = SearchSuggestions.fromJson({
      'popular': ['termos', ' fonar ', '', 7],
      'collections': [
        {'id': '12', 'title': 'Uyni isitamiz'},
        {'id': '', 'title': 'Bo‘sh'},
        'buzuq',
      ],
    });

    expect(suggestions.popular, ['termos', 'fonar']);
    expect(suggestions.collections, [(id: '12', title: 'Uyni isitamiz')]);
    expect(suggestions.isEmpty, isFalse);
    expect(SearchSuggestions.fromJson(null).isEmpty, isTrue);
  });
}
