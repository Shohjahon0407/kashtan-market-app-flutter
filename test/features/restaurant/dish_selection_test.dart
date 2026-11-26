import 'package:beshkashtan_customer/features/catalog/data/product_models.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/dish_selection.dart';
import 'package:flutter_test/flutter_test.dart';

ProductSummary _dish({
  String price = '40000.00',
  List<ProductVariant> variants = const [],
}) => ProductSummary(
  id: 'dish',
  name: 'Qaynatma',
  description: '',
  price: price,
  imageUrl: null,
  unit: 'dona',
  isPurchasable: true,
  storeTypeWire: 'restaurant',
  variants: variants,
);

ProductVariant _variant(
  String id, {
  String price = '30000.00',
  bool isDefault = false,
  bool active = true,
}) => ProductVariant(
  id: id,
  name: id,
  price: price,
  unit: 'Porsiya',
  isDefault: isDefault,
  isActive: active,
  stockQuantity: 0,
);

AddonOption _option(
  String id, {
  String price = '3000',
  bool available = true,
}) => AddonOption(id: id, name: id, price: price, isAvailable: available);

AddonGroup _group(
  String id, {
  String type = 'multiple',
  bool required = false,
  int min = 0,
  int max = 0,
  required List<AddonOption> options,
}) => AddonGroup(
  id: id,
  name: id,
  selectionType: type,
  isRequired: required,
  minSelect: min,
  maxSelect: max,
  options: options,
);

void main() {
  group('variant', () {
    test('standart variant — faol is_default, bo\'lmasa birinchi faoli', () {
      final withDefault = DishSelection.initial(
        _dish(variants: [_variant('a'), _variant('b', isDefault: true)]),
      );
      expect(withDefault.variantId, 'b');

      final inactiveDefault = DishSelection.initial(
        _dish(
          variants: [
            _variant('a', isDefault: true, active: false),
            _variant('b'),
          ],
        ),
      );
      expect(inactiveDefault.variantId, 'b');
    });

    test('variant narxi taom narxi o\'rniga olinadi', () {
      final selection = DishSelection.initial(
        _dish(variants: [_variant('half', price: '25000.00')]),
      );
      expect(selection.unitPrice, '25000.00');
    });

    test('faol varianti yo\'q taomni to\'plab bo\'lmaydi', () {
      final selection = DishSelection.initial(
        _dish(variants: [_variant('a', active: false)]),
      );
      expect(selection.isUnsatisfiable, isTrue);
      expect(selection.isValid, isFalse);
    });
  });

  group('qo\'shimchalar', () {
    test('single guruhda yangi tanlov eskisini almashtiradi', () {
      final sauce = _group(
        'sauce',
        type: 'single',
        required: true,
        options: [_option('ketchup'), _option('mayo')],
      );
      var selection = DishSelection.initial(_dish(), addonGroups: [sauce]);
      expect(selection.isValid, isFalse);
      expect(selection.isMissing(sauce), isTrue);

      selection = selection.toggle(sauce, sauce.options[0]).selection;
      selection = selection.toggle(sauce, sauce.options[1]).selection;
      expect(selection.selectedAddons.map((a) => a.id), ['mayo']);
      expect(selection.isValid, isTrue);
    });

    test('multiple guruhda max to\'lsa tanlov o\'zgarmaydi', () {
      final extras = _group(
        'extras',
        max: 2,
        options: [_option('a'), _option('b'), _option('c')],
      );
      var selection = DishSelection.initial(_dish(), addonGroups: [extras]);
      selection = selection.toggle(extras, extras.options[0]).selection;
      selection = selection.toggle(extras, extras.options[1]).selection;
      final result = selection.toggle(extras, extras.options[2]);

      expect(result.maxReached, isTrue);
      expect(result.selection.selectedAddons.map((a) => a.id), ['a', 'b']);
    });

    test('qayta bosilsa tanlov olib tashlanadi', () {
      final extras = _group('extras', options: [_option('a')]);
      var selection = DishSelection.initial(_dish(), addonGroups: [extras]);
      selection = selection.toggle(extras, extras.options[0]).selection;
      selection = selection.toggle(extras, extras.options[0]).selection;
      expect(selection.selectedAddons, isEmpty);
    });

    test('min_select minimal tanlovni belgilaydi', () {
      final extras = _group(
        'extras',
        min: 2,
        options: [_option('a'), _option('b')],
      );
      var selection = DishSelection.initial(_dish(), addonGroups: [extras]);
      selection = selection.toggle(extras, extras.options[0]).selection;
      expect(selection.isValid, isFalse);
      selection = selection.toggle(extras, extras.options[1]).selection;
      expect(selection.isValid, isTrue);
    });

    test('majburiy guruhda mavjud optsiya yetmasa — to\'plab bo\'lmaydi', () {
      final sauce = _group(
        'sauce',
        required: true,
        options: [_option('a', available: false)],
      );
      final selection = DishSelection.initial(_dish(), addonGroups: [sauce]);
      expect(selection.isUnsatisfiable, isTrue);
      expect(
        selection.toggle(sauce, sauce.options.single).selection.selectedAddons,
        isEmpty,
      );
    });

    test('ixtiyoriy guruh mavjud bo\'lmasa ham to\'plash mumkin', () {
      final extras = _group(
        'extras',
        options: [_option('a', available: false)],
      );
      final selection = DishSelection.initial(_dish(), addonGroups: [extras]);
      expect(selection.isUnsatisfiable, isFalse);
      expect(selection.isValid, isTrue);
    });
  });

  group('narx', () {
    test('qo\'shimchalar va soni aniq hisoblanadi', () {
      final extras = _group(
        'extras',
        options: [
          _option('a', price: '3000.50'),
          _option('b', price: '1500'),
        ],
      );
      var selection = DishSelection.initial(_dish(), addonGroups: [extras]);
      selection = selection.toggle(extras, extras.options[0]).selection;
      selection = selection.toggle(extras, extras.options[1]).selection;
      selection = selection.withQuantity(3);

      expect(selection.unitPrice, '44500.50');
      expect(selection.totalPrice, '133501.50');
    });

    test('soni 1..99 oralig\'ida', () {
      final selection = DishSelection.initial(_dish());
      expect(selection.withQuantity(0).quantity, 1);
      expect(selection.withQuantity(500).quantity, DishSelection.maxQuantity);
    });

    test('buzuq narx — null', () {
      final selection = DishSelection.initial(_dish(price: 'abc'));
      expect(selection.unitPrice, isNull);
      expect(selection.totalPrice, isNull);
    });
  });

  test('withDetail mos tanlovlarni saqlaydi', () {
    final extras = _group('extras', options: [_option('a'), _option('b')]);
    var selection = DishSelection.initial(_dish(), addonGroups: [extras]);
    selection = selection.toggle(extras, extras.options[0]).selection;
    selection = selection.toggle(extras, extras.options[1]).selection;

    final updated = _group(
      'extras',
      options: [_option('a'), _option('b', available: false)],
    );
    final next = selection.withDetail(_dish(), [updated]);
    expect(next.selectedAddons.map((a) => a.id), ['a']);
    expect(next.quantity, 1);
  });
}
