import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/household_category_landing.dart';
import 'package:beshkashtan_customer/features/catalog/presentation/widgets/household_subcategory_chips.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

ProductCategory category(
  String id,
  String name, {
  int count = 5,
  int sort = 0,
  List<ProductCategory> children = const [],
}) => ProductCategory(
  id: id,
  name: name,
  canonicalName: name,
  storeTypeWire: 'household',
  productCount: count,
  sortOrder: sort,
  children: children,
);

void main() {
  final tools = category(
    'tools',
    'Asboblar',
    count: 30,
    sort: 130,
    children: [
      category('drills', 'Sverlo, bur va koronkalar', sort: 2),
      category('screwdrivers', 'Otvyortkalar', sort: 1),
      category('empty', 'Bo‘sh kategoriya', count: 0),
    ],
  );
  final kitchen = category('kitchen', 'Oshxona', sort: 20);
  final roots = [tools, kitchen];

  test('landing kategoriyasi ichki kategoriyalarni o‘qiydi', () {
    final parsed = ProductCategory.fromJson({
      'id': 'tools',
      'name': 'Asboblar',
      'store_type': 'household',
      'product_count': 30,
      'children': [
        {
          'id': 'drills',
          'name': 'Sverlolar',
          'store_type': 'household',
          'parent': 'tools',
          'product_count': 12,
          'sort_order': 2,
        },
      ],
    });

    expect(parsed.children.single.id, 'drills');
    expect(parsed.children.single.parentId, 'tools');
    expect(
      ProductCategory.fromJson({'id': 'x', 'name': 'X'}).children,
      isEmpty,
    );
  });

  test('asosiy bo‘lim va nom ichki kategoriya uchun ham topiladi', () {
    expect(householdCategoryRoot(roots, 'tools'), same(tools));
    expect(householdCategoryRoot(roots, 'drills'), same(tools));
    expect(householdCategoryRoot(roots, 'unknown'), isNull);
    expect(householdCategoryRoot(roots, null), isNull);
    expect(householdCategoryName(roots, 'drills'), 'Sverlo, bur va koronkalar');
    expect(householdCategoryName(roots, 'kitchen'), 'Oshxona');
    expect(householdCategoryName(roots, 'unknown'), isNull);
    // Bo'sh kategoriya ko'rsatilmaydi; tartib — server `sort_order`.
    expect(householdVisibleChildren(tools).map((c) => c.id), [
      'screwdrivers',
      'drills',
    ]);
  });

  test('yangi bo‘lim nomlari o‘z guruhi va server tartibida chiqadi', () {
    final sections = buildHouseholdCategorySections([
      category('a', 'Asboblar', sort: 130),
      category('q', 'Qurilish va ta’mir', sort: 100),
      category('s', 'Santexnika va gaz', sort: 110),
      category('k', 'Oshxona', sort: 20),
    ]);

    final homeTools = sections.firstWhere(
      (section) => section.group == HouseholdCategoryGroup.homeTools,
    );
    expect(homeTools.items.map((item) => item.category.id), ['q', 's', 'a']);
    // Lokal rasmi bor bo'lim — asset; yo'g'i — admin yuklagan rasmga qoladi.
    expect(homeTools.items.first.assetPath, endsWith('construction.webp'));
    expect(homeTools.items[1].assetPath, isNull);
    expect(
      sections
          .firstWhere(
            (section) => section.group == HouseholdCategoryGroup.kitchenLiving,
          )
          .items
          .single
          .category
          .id,
      'k',
    );
  });

  testWidgets('ichki kategoriya chiplari: «Barchasi» va tanlash', (
    tester,
  ) async {
    final picked = <String>[];
    Future<void> pump(ProductCategory root, String selected) =>
        tester.pumpWidget(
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
              body: HouseholdSubcategoryChips(
                root: root,
                selectedId: selected,
                onSelect: picked.add,
              ),
            ),
          ),
        );

    await pump(tools, 'tools');
    expect(find.text('Barchasi'), findsOneWidget);
    expect(find.text('Otvyortkalar'), findsOneWidget);
    expect(find.text('Bo‘sh kategoriya'), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('household-subcategory-drills')),
    );
    // Tanlangan chip qayta bosilmaydi.
    await tester.tap(find.byKey(const ValueKey('household-subcategory-tools')));
    expect(picked, ['drills']);

    // Ichki kategoriyasi bittadan kam bo'lim — qator ko'rsatilmaydi.
    await pump(kitchen, 'kitchen');
    expect(find.byKey(const ValueKey('household-subcategories')), findsNothing);
  });
}
