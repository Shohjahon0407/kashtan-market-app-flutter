import 'dart:math' as math;

import '../../cart/data/cart_models.dart';
import '../../catalog/data/product_models.dart';

/// Taom oynasidagi tanlov: variant, qo'shimchalar va soni.
///
/// O'zgarmas (immutable) — har amal yangi nusxa qaytaradi. Qoidalar avvalgi
/// restoran sahifasidagi bilan bir xil:
/// - standart variant: faol va `is_default`, bo'lmasa birinchi faoli;
/// - guruhdagi minimal tanlov `max(min_select, is_required ? 1 : 0)`;
/// - `single` guruhda yangi tanlov eskisini almashtiradi, `multiple` da
///   `max_select` dan oshirib bo'lmaydi;
/// - faqat mavjud (`is_available`) qo'shimchalar tanlanadi va hisoblanadi.
class DishSelection {
  const DishSelection._({
    required this.product,
    required this.addonGroups,
    required this.variantId,
    required this.addons,
    required this.quantity,
  });

  factory DishSelection.initial(
    ProductSummary product, {
    List<AddonGroup> addonGroups = const [],
  }) => DishSelection._(
    product: product,
    addonGroups: addonGroups,
    variantId: _defaultVariant(product)?.id,
    addons: const {},
    quantity: 1,
  );

  static const maxQuantity = 99;

  final ProductSummary product;
  final List<AddonGroup> addonGroups;
  final String? variantId;

  /// guruh id → tanlangan optsiya id'lari.
  final Map<String, Set<String>> addons;
  final int quantity;

  static ProductVariant? _defaultVariant(ProductSummary product) {
    final active = product.variants.where((variant) => variant.isActive);
    return active.where((variant) => variant.isDefault).firstOrNull ??
        active.firstOrNull;
  }

  static int minimumFor(AddonGroup group) =>
      math.max(group.minSelect, group.isRequired ? 1 : 0);

  List<ProductVariant> get activeVariants => [
    for (final variant in product.variants)
      if (variant.isActive) variant,
  ];

  ProductVariant? get variant {
    for (final variant in product.variants) {
      if (variant.id == variantId && variant.isActive) return variant;
    }
    return null;
  }

  /// Detail yuklangach (yangi mahsulot ma'lumoti va qo'shimcha guruhlari):
  /// mos kelgan tanlovlar saqlanadi, yo'qolganlari tashlanadi.
  DishSelection withDetail(ProductSummary product, List<AddonGroup> groups) {
    final keepVariant = product.variants.any(
      (variant) => variant.id == variantId && variant.isActive,
    );
    final kept = <String, Set<String>>{};
    for (final group in groups) {
      final chosen = addons[group.id];
      if (chosen == null) continue;
      final ids = {
        for (final option in group.options)
          if (option.isAvailable && chosen.contains(option.id)) option.id,
      };
      if (ids.isNotEmpty) kept[group.id] = ids;
    }
    return DishSelection._(
      product: product,
      addonGroups: groups,
      variantId: keepVariant ? variantId : _defaultVariant(product)?.id,
      addons: kept,
      quantity: quantity,
    );
  }

  DishSelection selectVariant(String id) => DishSelection._(
    product: product,
    addonGroups: addonGroups,
    variantId: id,
    addons: addons,
    quantity: quantity,
  );

  DishSelection withQuantity(int value) => DishSelection._(
    product: product,
    addonGroups: addonGroups,
    variantId: variantId,
    addons: addons,
    quantity: value.clamp(1, maxQuantity),
  );

  bool isSelected(AddonGroup group, AddonOption option) =>
      addons[group.id]?.contains(option.id) ?? false;

  /// Optsiyani yoqadi/o'chiradi. `multiple` guruhda `max_select` to'lgan
  /// bo'lsa tanlov o'zgarmaydi va `maxReached` true qaytadi.
  ({DishSelection selection, bool maxReached}) toggle(
    AddonGroup group,
    AddonOption option,
  ) {
    if (!option.isAvailable) return (selection: this, maxReached: false);
    final selected = {...?addons[group.id]};
    if (selected.contains(option.id)) {
      selected.remove(option.id);
    } else if (group.selectionType == 'single') {
      selected
        ..clear()
        ..add(option.id);
    } else {
      if (group.maxSelect > 0 && selected.length >= group.maxSelect) {
        return (selection: this, maxReached: true);
      }
      selected.add(option.id);
    }
    final next = {...addons};
    if (selected.isEmpty) {
      next.remove(group.id);
    } else {
      next[group.id] = selected;
    }
    return (
      selection: DishSelection._(
        product: product,
        addonGroups: addonGroups,
        variantId: variantId,
        addons: next,
        quantity: quantity,
      ),
      maxReached: false,
    );
  }

  /// Taomni umuman to'plab bo'lmaydi: variantlar bor-u faoli yo'q, yoki
  /// majburiy guruhda yetarli mavjud optsiya yo'q.
  bool get isUnsatisfiable {
    if (product.variants.isNotEmpty && activeVariants.isEmpty) return true;
    for (final group in addonGroups) {
      final minimum = minimumFor(group);
      if (minimum == 0) continue;
      final available = group.options.where((option) => option.isAvailable);
      if (available.length < minimum) return true;
    }
    return false;
  }

  /// Guruh hali to'ldirilmagan (minimaldan kam tanlangan).
  bool isMissing(AddonGroup group) =>
      (addons[group.id]?.length ?? 0) < minimumFor(group);

  bool get isValid {
    if (product.variants.isNotEmpty && variant == null) return false;
    for (final group in addonGroups) {
      final count = addons[group.id]?.length ?? 0;
      if (count < minimumFor(group)) return false;
      if (group.maxSelect > 0 && count > group.maxSelect) return false;
    }
    return true;
  }

  /// Tanlangan qo'shimchalar guruh va optsiya tartibida.
  List<SelectedAddon> get selectedAddons => [
    for (final group in addonGroups)
      for (final option in group.options)
        if (isSelected(group, option))
          SelectedAddon(id: option.id, name: option.name, price: option.price),
  ];

  /// Bitta porsiya narxi (variant yoki taom narxi + qo'shimchalar),
  /// `"40000.00"` ko'rinishida. Narx buzuq bo'lsa `null`.
  String? get unitPrice {
    final base = variant?.price ?? product.price;
    final basePrice = _minor(base);
    if (basePrice == null) return null;
    var total = basePrice;
    for (final addon in selectedAddons) {
      final price = _minor(addon.price);
      if (price == null) return null;
      total += price;
    }
    return _format(total);
  }

  /// `unitPrice × quantity`; narx buzuq bo'lsa `null`.
  String? get totalPrice {
    final unit = _minor(unitPrice);
    return unit == null ? null : _format(unit * quantity);
  }
}

final _money = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');

/// Pul — butun tiyinlarda (double'siz, savatdagi siyosat bilan bir xil).
int? _minor(String? value) {
  final match = _money.firstMatch(value?.trim() ?? '');
  if (match == null) return null;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}

String _format(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';
