import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/localization/uzbek_transliterator.dart';
import '../../../../core/routing/routes.dart';
import '../../../../core/routing/store_navigation.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/formatters/weight.dart';
import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/meat_theme.dart';
import '../../../../core/ui/theme/shashlik_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../cart/presentation/widgets/meat_weight.dart';
import '../../data/catalog_product_images.dart';
import '../../data/product_models.dart';
import 'meat_product_image.dart';
import 'product_card.dart';
import 'product_image.dart';
import 'shashlik_feedback.dart';
import 'shashlik_quantity_picker.dart';

enum ShashlikSection { kebabs, charcoal, other }

enum ShashlikMeasure { piece, kilogram }

enum ShashlikFamilyKey {
  beefJazz('beef-jazz'),
  lambJazz('lamb-jazz'),
  chicken('chicken'),
  liver('liver'),
  mince('mince');

  const ShashlikFamilyKey(this.wire);

  final String wire;

  static ShashlikFamilyKey? fromWire(String value) {
    for (final key in values) {
      if (key.wire == value) return key;
    }
    return null;
  }
}

class ShashlikFamily {
  const ShashlikFamily({required this.key, required this.products});

  final ShashlikFamilyKey key;
  final List<ProductSummary> products;

  ShashlikMeasure measureOf(ProductSummary product) {
    return shashlikUnit(product) == 'kg'
        ? ShashlikMeasure.kilogram
        : ShashlikMeasure.piece;
  }

  ProductSummary? productForMeasure(ShashlikMeasure measure) {
    for (final product in products) {
      if (measureOf(product) == measure) return product;
    }
    return null;
  }

  String? get imageUrl {
    for (final product in products) {
      final image = product.imageUrl;
      if (image != null && image.trim().isNotEmpty) return image;
    }
    return null;
  }
}

class ShashlikCatalogGroups {
  const ShashlikCatalogGroups({
    required this.families,
    required this.charcoal,
    required this.other,
  });

  factory ShashlikCatalogGroups.fromProducts(Iterable<ProductSummary> source) {
    final unique = <String, ProductSummary>{};
    for (final product in source) {
      unique.putIfAbsent(product.id, () => product);
    }

    final familyBuckets = <ShashlikFamilyKey, List<ProductSummary>>{
      for (final key in ShashlikFamilyKey.values) key: [],
    };
    final charcoal = <ProductSummary>[];
    final other = <ProductSummary>[];

    for (final product in unique.values) {
      final normalized = normalizeShashlikProductName(product.name);
      final family = _familyForName(normalized);
      if (family != null) {
        familyBuckets[family]!.add(product);
      } else if (normalized.contains('komir')) {
        charcoal.add(product);
      } else {
        other.add(product);
      }
    }

    final families = <ShashlikFamily>[
      for (final key in ShashlikFamilyKey.values)
        if (familyBuckets[key]!.isNotEmpty)
          ShashlikFamily(
            key: key,
            products: _sortFamilyProducts(key, familyBuckets[key]!),
          ),
    ];
    charcoal.sort(
      (a, b) =>
          _priority(normalizeShashlikProductName(a.name), const [
            'tez yonar',
            'tosh',
          ]).compareTo(
            _priority(normalizeShashlikProductName(b.name), const [
              'tez yonar',
              'tosh',
            ]),
          ),
    );
    other.sort(
      (a, b) =>
          _priority(normalizeShashlikProductName(a.name), const [
            'mol ragu',
            'bez',
            'mol ilik',
            'dumba',
            'qoy suyak',
            'zix',
            'mol charvi',
            'qoy charvi',
          ]).compareTo(
            _priority(normalizeShashlikProductName(b.name), const [
              'mol ragu',
              'bez',
              'mol ilik',
              'dumba',
              'qoy suyak',
              'zix',
              'mol charvi',
              'qoy charvi',
            ]),
          ),
    );
    return ShashlikCatalogGroups(
      families: families,
      charcoal: charcoal,
      other: other,
    );
  }

  final List<ShashlikFamily> families;
  final List<ProductSummary> charcoal;
  final List<ProductSummary> other;

  bool hasImageless(ShashlikSection section) => switch (section) {
    ShashlikSection.kebabs => families.any((family) => family.imageUrl == null),
    ShashlikSection.charcoal => charcoal.any((p) => !catalogProductHasImage(p)),
    ShashlikSection.other => other.any((p) => !catalogProductHasImage(p)),
  };
}

String normalizeShashlikProductName(String value) =>
    UzbekTransliterator.toLatin(value)
        .toLowerCase()
        .replaceAll('ö', 'o')
        .replaceAll('ó', 'o')
        .replaceAll('ı', 'i')
        .replaceAll(RegExp("['‘’`ʻʼ´]"), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();

ShashlikFamilyKey? _familyForName(String name) {
  if (name.contains('mol jaz')) return ShashlikFamilyKey.beefJazz;
  if (name.contains('qoy jaz')) return ShashlikFamilyKey.lambJazz;
  if (name.contains('qanot') || name.startsWith('tovuq')) {
    return ShashlikFamilyKey.chicken;
  }
  if (name.contains('jigar')) return ShashlikFamilyKey.liver;
  if (name.contains('qiyma')) return ShashlikFamilyKey.mince;
  return null;
}

List<ProductSummary> _sortFamilyProducts(
  ShashlikFamilyKey key,
  List<ProductSummary> products,
) {
  final sorted = [...products];
  sorted.sort((a, b) {
    if (a.isAvailableForBrowsing != b.isAvailableForBrowsing) {
      return a.isAvailableForBrowsing ? -1 : 1;
    }
    final unitOrder = (shashlikUnit(a) == 'kg' ? 1 : 0).compareTo(
      shashlikUnit(b) == 'kg' ? 1 : 0,
    );
    if (unitOrder != 0) return unitOrder;
    final aName = normalizeShashlikProductName(a.name);
    final bName = normalizeShashlikProductName(b.name);
    final order = key == ShashlikFamilyKey.mince
        ? const ['qiyma', 'non qiyma', 'kilolik qiyma']
        : const ['base', 'kilolik'];
    int rank(String name) {
      if (key != ShashlikFamilyKey.mince) {
        return name.contains('kilo') ? 1 : 0;
      }
      return _priority(name, order);
    }

    final byRank = rank(aName).compareTo(rank(bName));
    return byRank != 0 ? byRank : aName.compareTo(bName);
  });
  return sorted;
}

int _priority(String name, List<String> orderedPatterns) {
  for (var index = 0; index < orderedPatterns.length; index++) {
    if (name == orderedPatterns[index]) return index;
  }
  for (var index = 0; index < orderedPatterns.length; index++) {
    if (name.contains(orderedPatterns[index])) return index;
  }
  return orderedPatterns.length + name.hashCode.abs() % 1000;
}

String shashlikFamilyTitle(AppLocalizations l10n, ShashlikFamilyKey key) =>
    switch (key) {
      ShashlikFamilyKey.beefJazz => l10n.shashlikFamilyBeefJazz,
      ShashlikFamilyKey.lambJazz => l10n.shashlikFamilyLambJazz,
      ShashlikFamilyKey.chicken => l10n.shashlikFamilyChicken,
      ShashlikFamilyKey.liver => l10n.shashlikFamilyLiver,
      ShashlikFamilyKey.mince => l10n.shashlikFamilyMince,
    };

String shashlikOptionTitle(
  AppLocalizations l10n,
  ShashlikFamily family,
  ProductSummary product,
) {
  final byKilo = shashlikUnit(product) == 'kg';
  if (family.key == ShashlikFamilyKey.mince) {
    final name = normalizeShashlikProductName(product.name);
    if (byKilo) return l10n.shashlikOptionKiloMince;
    if (name.contains('non qiyma')) return l10n.shashlikOptionBreadMince;
    return l10n.shashlikOptionMince;
  }
  return !byKilo ? l10n.shashlikOptionSkewered : l10n.shashlikOptionByKilo;
}

String shashlikQuantityLabel(
  AppLocalizations l10n,
  ShashlikMeasure measure,
  int quantity,
) => switch (measure) {
  ShashlikMeasure.piece => l10n.shashlikPieceQuantity(quantity),
  ShashlikMeasure.kilogram => l10n.shashlikKilogramQuantity(quantity),
};

/// Savatdagi shashlik (oila) qatori — ko'mir tavsiyasi shunga qaraydi.
bool isShashlikKebab(ProductSummary product) =>
    _familyForName(normalizeShashlikProductName(product.name)) != null;

bool isShashlikCharcoal(ProductSummary product) =>
    normalizeShashlikProductName(product.name).contains('komir');

// Never deduce a unit from a price, position, or another SKU in the family.
String shashlikUnit(ProductSummary product, [ProductVariant? variant]) {
  final code = cartLineUnitCode(product, variant).trim().toLowerCase();
  if (code.isEmpty &&
      normalizeShashlikProductName(product.name).contains('kilo')) {
    return 'kg';
  }
  final unit = code.isEmpty ? product.unit.trim().toLowerCase() : code;
  return switch (unit) {
    'kg' || 'kg.' || 'kilo' || 'kilogram' || 'кг' || 'килограмм' => 'kg',
    '' ||
    'piece' ||
    'pieces' ||
    'pcs' ||
    'pc' ||
    'dona' ||
    'шт' ||
    'шт.' ||
    'дона' => 'dona',
    _ => unit,
  };
}

String shashlikUnitLabel(AppLocalizations l, String unit) => switch (unit) {
  'kg' => l.shashlikKg,
  'dona' => l.shashlikPieceUnit,
  _ => unit,
};

String shashlikCartSummary(AppLocalizations l, CartData? cart) {
  final counts = <String, int>{};
  for (final item in cart?.items ?? const <CartItem>[]) {
    counts.update(
      shashlikUnit(item.product, item.variant),
      (q) => q + item.quantity,
      ifAbsent: () => item.quantity,
    );
  }
  return (counts.keys.toList()..sort())
      .map((u) => '${counts[u]} ${shashlikUnitLabel(l, u)}')
      .join(' · ');
}

bool canOrderShashlik(ProductSummary p) =>
    p.isPurchasable &&
    !p.inReview &&
    !p.isSoldOut &&
    (p.stockLeft == null || p.stockLeft! > 0);

Future<void> chooseShashlik(
  BuildContext context,
  ProductSummary p, {
  ShashlikFamily? family,
}) async {
  if (!canOrderShashlik(p)) return;
  if (p.requiresConfiguration) {
    openStoreProduct(context, StoreType.shashlik, p.id);
    return;
  }
  final saved = await showShashlikFamilySelector(
    context,
    family ?? ShashlikFamily(key: ShashlikFamilyKey.beefJazz, products: [p]),
    initialProductId: p.id,
    title: family == null ? p.name : null,
  );
  if (saved == true && context.mounted) showShashlikSaved(context);
}

const shashlikCharcoalAccent = ShashlikTheme.primary;

class ShashlikSectionSelector extends StatelessWidget {
  const ShashlikSectionSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });
  final ShashlikSection selected;
  final ValueChanged<ShashlikSection> onSelected;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final section in ShashlikSection.values)
            ChoiceChip(
              key: ValueKey('shashlik-section-${section.name}'),
              selected: section == selected,
              showCheckmark: false,
              onSelected: (_) => onSelected(section),
              selectedColor: ShashlikTheme.primary,
              backgroundColor: ShashlikTheme.canvas,
              side: BorderSide.none,
              shape: const StadiumBorder(),
              labelPadding: const EdgeInsets.symmetric(horizontal: 5),
              label: Text(
                switch (section) {
                  ShashlikSection.kebabs => l.shashlikSectionKebabs,
                  ShashlikSection.charcoal => l.shashlikSectionCharcoal,
                  ShashlikSection.other => l.shashlikSectionOther,
                },
                style: TextStyle(
                  color: section == selected ? Colors.white : ShashlikTheme.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ShashlikCatalogList extends StatelessWidget {
  const ShashlikCatalogList({
    super.key,
    required this.groups,
    required this.section,
    required this.controller,
    this.query = '',
  });
  final ShashlikCatalogGroups groups;
  final ShashlikSection section;
  final ScrollController controller;
  final String query;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final search = normalizeShashlikProductName(query);
    bool matches(ProductSummary p, [ShashlikFamily? family]) {
      if (search.isEmpty) return true;
      final unit = shashlikUnit(p);
      final words = normalizeShashlikProductName(
        [
          p.name,
          unit,
          shashlikUnitLabel(l, unit),
          if (unit == 'kg') 'kilogram kilolik',
          if (family != null) ...[
            shashlikFamilyTitle(l, family.key),
            shashlikOptionTitle(l, family, p),
            'shashlik',
            switch (family.key) {
              ShashlikFamilyKey.beefJazz => 'mol jazz',
              ShashlikFamilyKey.lambJazz => 'qoy jazz',
              ShashlikFamilyKey.chicken => 'tovuq qanot',
              ShashlikFamilyKey.liver => 'jigar',
              ShashlikFamilyKey.mince => 'qiyma',
            },
          ],
          if (isShashlikCharcoal(p)) 'komir',
        ].join(' '),
      ).split(' ');
      return search
          .split(' ')
          .every((token) => words.any((w) => w.startsWith(token)));
    }

    final rows = <Widget>[];
    if (search.isNotEmpty || section == ShashlikSection.kebabs) {
      for (final f in groups.families) {
        final hits = f.products.where((p) => matches(p, f)).toList();
        if (hits.isNotEmpty) {
          rows.add(ShashlikFamilyCard(family: f, visible: hits));
        }
      }
    }
    for (final product in [
      if (search.isNotEmpty || section == ShashlikSection.charcoal)
        ...groups.charcoal,
      if (search.isNotEmpty || section == ShashlikSection.other)
        ...groups.other,
    ]) {
      if (matches(product)) rows.add(ShashlikProductRow(product: product));
    }
    return ListView.separated(
      controller: controller,
      key: ValueKey('shashlik-list-${section.name}'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      itemCount: math.max(1, rows.length),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(36),
              child: Text(
                search.isEmpty ? l.catalogEmpty : l.searchEmpty,
                textAlign: TextAlign.center,
              ),
            )
          : rows[i],
    );
  }
}

class ShashlikFamilyCard extends StatelessWidget {
  const ShashlikFamilyCard({
    super.key,
    required this.family,
    required this.visible,
  });
  final ShashlikFamily family;
  final List<ProductSummary> visible;
  @override
  Widget build(BuildContext context) =>
      _MangalCard(family: family, products: visible);
}

class ShashlikProductRow extends StatelessWidget {
  const ShashlikProductRow({super.key, required this.product});
  final ProductSummary product;
  @override
  Widget build(BuildContext context) => _MangalCard(products: [product]);
}

class _MangalCard extends StatelessWidget {
  const _MangalCard({this.family, required this.products});
  final ShashlikFamily? family;
  final List<ProductSummary> products;
  @override
  Widget build(BuildContext context) {
    final f = family;
    final l = AppLocalizations.of(context);
    final available = products.where(canOrderShashlik).firstOrNull;
    final first = available ?? products.first;
    final url = first.imageUrl ?? f?.imageUrl;
    final title = f == null ? first.name : shashlikFamilyTitle(l, f.key);
    void details() {
      if (f != null) {
        context.push(Routes.shashlikFamily(f.key.wire, productId: first.id));
      } else {
        openStoreProduct(context, StoreType.shashlik, first.id);
      }
    }

    final image = Semantics(
      button: true,
      label: '${l.categoryAdDetails}: $title',
      child: InkWell(
        onTap: details,
        key: ValueKey('shashlik-photo-${first.id}'),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (url == null || url.trim().isEmpty)
                  const ColoredBox(
                    color: ShashlikTheme.soft,
                    child: Icon(
                      Icons.outdoor_grill_rounded,
                      size: 42,
                      color: ShashlikTheme.pressed,
                    ),
                  )
                else
                  ProductImageView(imageUrl: url, memCacheWidth: 400),
                const Positioned(
                  left: 6,
                  bottom: 6,
                  child: CircleAvatar(
                    backgroundColor: Colors.white,
                    radius: 13,
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: ShashlikTheme.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: ShashlikTheme.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        for (final p in products) _PriceOption(product: p, family: f),
        if (available != null) ...[
          const SizedBox(height: 6),
          FilledButton(
            key: ValueKey(
              f == null
                  ? 'shashlik-product-add-${first.id}'
                  : 'shashlik-family-add-${f.key.wire}',
            ),
            onPressed: () => chooseShashlik(context, first, family: f),
            style: FilledButton.styleFrom(
              backgroundColor: ShashlikTheme.primary,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                const Icon(Icons.add_rounded, size: 20),
                Text(
                  l.productChooseOptions,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ],
    );
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xffEFE8E4)),
      ),
      child: InkWell(
        key: ValueKey(
          f == null
              ? 'shashlik-product-${first.id}'
              : 'shashlik-family-${f.key.wire}',
        ),
        borderRadius: BorderRadius.circular(22),
        onTap: available == null
            ? details
            : () => chooseShashlik(context, first, family: f),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: LayoutBuilder(
            builder: (context, c) {
              if (MediaQuery.textScalerOf(context).scale(16) > 22 ||
                  c.maxWidth < 260) {
                return Column(
                  children: [
                    SizedBox(width: 150, child: image),
                    const SizedBox(height: 10),
                    info,
                  ],
                );
              }
              return Row(
                children: [
                  SizedBox(
                    width: math.min(164, c.maxWidth * .39),
                    child: image,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: info),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PriceOption extends ConsumerWidget {
  const _PriceOption({required this.product, required this.family});
  final ProductSummary product;
  final ShashlikFamily? family;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = product;
    final f = family;
    final l = AppLocalizations.of(context);
    final count = ref.watch(
      cartControllerProvider(StoreType.shashlik).select(
        (state) =>
            state.value?.cart.items
                .where(
                  (i) =>
                      i.product.id == p.id &&
                      i.variant == null &&
                      i.note.isEmpty &&
                      i.selectedAddons.isEmpty,
                )
                .fold<int>(0, (n, item) => n + item.quantity) ??
            0,
      ),
    );
    final unit = shashlikUnitLabel(l, shashlikUnit(p));
    final enabled = canOrderShashlik(p);
    final duplicate =
        f != null &&
        f.products.where((o) => shashlikUnit(o) == shashlikUnit(p)).length > 1;
    final label = f?.key == ShashlikFamilyKey.mince
        ? shashlikOptionTitle(l, f!, p)
        : duplicate
        ? p.name
        : null;
    return InkWell(
      key: ValueKey('shashlik-price-${p.id}'),
      borderRadius: BorderRadius.circular(10),
      // Consume unavailable rows so a tap cannot add a different SKU via the parent.
      onTap: enabled ? () => chooseShashlik(context, p, family: f) : () {},
      excludeFromSemantics: !enabled,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label != null)
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: ShashlikTheme.muted,
                  ),
                ),
              Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    Uzs.formatWithFraction(p.price),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: enabled ? ShashlikTheme.ink : ShashlikTheme.muted,
                    ),
                  ),
                  Text(
                    '/ $unit',
                    style: const TextStyle(
                      fontSize: 13,
                      color: ShashlikTheme.muted,
                    ),
                  ),
                  if (count > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ShashlikTheme.soft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '✓ $count $unit',
                        style: const TextStyle(
                          color: ShashlikTheme.pressed,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              if (!enabled)
                Text(
                  p.isSoldOut ? l.productSoldOut : l.productUnavailable,
                  style: const TextStyle(
                    fontSize: 13,
                    color: ShashlikTheme.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool?> showShashlikFamilySelector(
  BuildContext context,
  ShashlikFamily family, {
  String? initialProductId,
  CartItem? exactItem,
  String? title,
  StoreType storeType = StoreType.shashlik,
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  backgroundColor: Colors.white,
  clipBehavior: Clip.antiAlias,
  constraints: const BoxConstraints(maxWidth: 560),
  barrierColor: Colors.black.withValues(alpha: .4),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _FamilySelectorDialog(
    family: family,
    initialProductId: initialProductId,
    exactItem: exactItem,
    title: title,
    storeType: storeType,
  ),
);

/// The same absolute-quantity editor, scoped to the meat cart. No shashlik
/// variant labels or piece presets are inferred for meat products.
Future<bool?> showMeatQuantityEditor(
  BuildContext context,
  ProductSummary product, {
  CartItem? exactItem,
}) => showShashlikFamilySelector(
  context,
  ShashlikFamily(key: ShashlikFamilyKey.beefJazz, products: [product]),
  initialProductId: product.id,
  exactItem: exactItem,
  title: product.name,
  storeType: StoreType.meat,
);

Future<bool?> showShashlikCartQuantityEditor(
  BuildContext context,
  CartItem item,
) {
  final groups = ShashlikCatalogGroups.fromProducts([item.product]);
  return showShashlikFamilySelector(
    context,
    groups.families.firstOrNull ??
        ShashlikFamily(
          key: ShashlikFamilyKey.beefJazz,
          products: [item.product],
        ),
    initialProductId: item.product.id,
    exactItem: item,
    title: item.product.name,
  );
}

class _FamilySelectorDialog extends ConsumerStatefulWidget {
  const _FamilySelectorDialog({
    required this.family,
    this.initialProductId,
    this.exactItem,
    this.title,
    this.storeType = StoreType.shashlik,
  });
  final ShashlikFamily family;
  final String? initialProductId;
  final CartItem? exactItem;
  final String? title;
  final StoreType storeType;
  @override
  ConsumerState<_FamilySelectorDialog> createState() =>
      _FamilySelectorDialogState();
}

class _FamilySelectorDialogState extends ConsumerState<_FamilySelectorDialog> {
  late String _selectedId;
  final _quantities = <String, int>{};
  int get _quantity => _quantities[_selectedId] ?? 1;
  bool _busy = false;
  bool _quantityValid = true;
  int _editEpoch = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedId =
        widget.family.products.any((p) => p.id == widget.initialProductId)
        ? widget.initialProductId!
        : widget.family.products.first.id;
  }

  ProductSummary get _selected =>
      widget.family.products.firstWhere((p) => p.id == _selectedId);

  void _select(String id) {
    if (_busy || id == _selectedId) return;
    setState(() {
      _selectedId = id;
      _quantityValid = true;
      _error = null;
    });
  }

  void _quantityChanged(int value) {
    if (_busy) return;
    setState(() {
      _quantities[_selectedId] = value;
      _quantityValid = true;
      _error = null;
    });
  }

  CartItem? _lineFor(ProductSummary product, List<CartItem> items) {
    final exact = widget.exactItem;
    if (exact != null) {
      return items
          .where((i) => i.configurationIdentity == exact.configurationIdentity)
          .firstOrNull;
    }
    return items
        .where(
          (i) =>
              i.product.id == product.id &&
              i.variant == null &&
              i.selectedAddons.isEmpty &&
              i.note.isEmpty,
        )
        .firstOrNull;
  }

  /// Qatorga ruxsat etilgan eng katta miqdor (999, go'sht og'irligi).
  /// Shashlik uchun qoldiqni, go‘sht uchun mavjud qatorni ham hisobga olamiz.
  int _maxQuantity(ProductSummary product, CartData? cart) {
    if (cart == null) return maxShashlikQuantity;
    final line = _lineFor(product, cart.items);
    final allowed = cart.maxQuantityFor(product, line: line);
    if (widget.storeType == StoreType.shashlik) {
      return math.min(maxShashlikQuantity, allowed);
    }
    return math.min(
      maxShashlikQuantity,
      math.max(allowed, line?.quantity ?? 0),
    );
  }

  Future<void> _add() async {
    final current = ref.read(cartControllerProvider(widget.storeType)).value;
    if (_busy ||
        !_quantityValid ||
        !_selected.isPurchasable ||
        _selected.inReview ||
        _selected.isSoldOut ||
        (widget.exactItem == null && _selected.requiresConfiguration) ||
        current == null ||
        current.hasPendingMutation ||
        current.unconfirmedKeys.isNotEmpty ||
        _quantity > _maxQuantity(_selected, current.cart)) {
      return;
    }
    final line = _lineFor(_selected, current.cart.items);
    if (line?.quantity == _quantity) {
      Navigator.of(context).pop(false);
      return;
    }
    if (widget.exactItem != null && line == null) {
      setState(() => _error = AppLocalizations.of(context).cartOrderChanged);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(
      cartControllerProvider(widget.storeType).notifier,
    );
    final success = line == null
        ? await controller.addProduct(_selected, quantity: _quantity)
        : await controller.setQuantity(line, _quantity);
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
      return;
    }
    final failure = ref
        .read(cartControllerProvider(widget.storeType))
        .value
        ?.mutationFailure;
    setState(() {
      _busy = false;
      _error =
          failure?.localize(AppLocalizations.of(context)) ??
          AppLocalizations.of(context).errorUnknown;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cartAsync = ref.watch(cartControllerProvider(widget.storeType));
    final current = cartAsync.value;
    final cartFailed = current == null && cartAsync.hasError;
    if (current != null) {
      for (final product in widget.family.products) {
        _quantities.putIfAbsent(product.id, () {
          final initial = _lineFor(product, current.cart.items)?.quantity ?? 1;
          return math.max(
            1,
            math.min(initial, _maxQuantity(product, current.cart)),
          );
        });
      }
    }
    final line = _lineFor(_selected, current?.cart.items ?? []);
    final total = _quantityValid
        ? Uzs.multiply(line?.unitPrice ?? _selected.price, _quantity)
        : null;
    final meat = widget.storeType == StoreType.meat;
    final accent = meat ? MeatTheme.primary : ShashlikTheme.primary;
    final unit = shashlikUnit(_selected, widget.exactItem?.variant);
    final meatUnit = MeatUnit.of(_selected, line?.variant);
    final unitLabel = meat
        ? meatUnit.label(l10n, _selected, line?.variant)
        : shashlikUnitLabel(l10n, unit);
    final maxQuantity = _maxQuantity(_selected, current?.cart);
    // Go'sht: bir buyurtmada ko'pi bilan N kg (server `max_weight_kg`).
    final weightMax = meat
        ? current?.cart.maxQuantityByWeight(_selected, line: line)
        : null;
    final weightLimitKg = weightMax == null ? null : current?.cart.maxWeightKg;
    final weightMessage = weightLimitKg == null
        ? null
        : l10n.cartWeightLimit(formatWeightKg(weightLimitKg));
    // Yangi qatorga joy qolmagan yoki savat orqada o'zgarib, tanlangan
    // miqdor chegaradan oshib qolgan — saqlash o'chadi, sababi ko'rinadi.
    final limitReached = maxQuantity < 1;
    final overLimit = _quantity > maxQuantity;

    final presets = [
      for (final value
          in meat && meatUnit == MeatUnit.gram
              ? const [100, 250, 500, 750]
              : !meat && unit == 'dona'
              ? const [5, 10, 20, 50]
              : const [1, 2, 3, 5])
        if (value <= maxQuantity) value,
    ];
    final label = '$_quantity $unitLabel'.trim();
    return PopScope(
      canPop: !_busy,
      child: Material(
        key: const ValueKey('shashlik-selector-dialog'),
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: MediaQuery.sizeOf(context).height * .9,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: _ShashlikSheetLayout(
                children: [
                  Center(
                    child: Container(
                      width: 32,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: AppColors.lightBorderStrong,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.title ??
                                shashlikFamilyTitle(l10n, widget.family.key),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.commonClose,
                          onPressed: _busy
                              ? null
                              : () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox.square(
                                  dimension: meat ? 68 : 88,
                                  child: meat
                                      ? MeatProductImage(product: _selected)
                                      : ProductImageView(
                                          imageUrl:
                                              _selected.imageUrl ??
                                              widget.family.imageUrl,
                                          memCacheWidth: 400,
                                          keepPreviousImage: true,
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      meat
                                          ? (line?.variant?.name ??
                                                (meatUnit.weight
                                                    ? l10n.meatWeight
                                                    : l10n.shashlikQuantity))
                                          : widget.title != null
                                          ? (widget.exactItem?.variant?.name ??
                                                l10n.shashlikChooseQuantity)
                                          : shashlikOptionTitle(
                                              l10n,
                                              widget.family,
                                              _selected,
                                            ),
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.lightTextPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '${Uzs.formatWithFraction(line?.unitPrice ?? _selected.price)}${unitLabel.isEmpty ? '' : ' / $unitLabel'}',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: accent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (widget.title == null &&
                              widget.exactItem == null &&
                              !meat)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final product in widget.family.products)
                                  ChoiceChip(
                                    key: ValueKey(
                                      'shashlik-selector-product-${product.id}',
                                    ),
                                    selected: product.id == _selectedId,
                                    onSelected:
                                        _busy ||
                                            !canOrderShashlik(product) ||
                                            product.requiresConfiguration
                                        ? null
                                        : (_) => _select(product.id),
                                    showCheckmark: true,
                                    checkmarkColor: Colors.white,
                                    selectedColor: accent,
                                    backgroundColor: Colors.white,
                                    surfaceTintColor: Colors.transparent,
                                    side: BorderSide(
                                      color: product.id == _selectedId
                                          ? accent
                                          : AppColors.lightBorderStrong,
                                    ),
                                    labelStyle: TextStyle(
                                      color: product.id == _selectedId
                                          ? Colors.white
                                          : AppColors.lightTextPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                    label: Text(
                                      shashlikOptionTitle(
                                        l10n,
                                        widget.family,
                                        product,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          if (!meat) ...[
                            const SizedBox(height: 20),
                            Text(
                              l10n.shashlikQuantity,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.lightTextPrimary,
                              ),
                            ),
                          ],
                          if (weightLimitKg != null &&
                              current != null &&
                              _quantityValid &&
                              !limitReached) ...[
                            const SizedBox(height: 8),
                            MeatWeightMeter(
                              cart: current.cart,
                              editing: line,
                              product: _selected,
                              draft: _quantity,
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final value in presets)
                                ChoiceChip(
                                  key: ValueKey('shashlik-preset-$value'),
                                  label: Text(
                                    meat ? '$value $unitLabel' : '$value',
                                  ),
                                  selected: _quantity == value,
                                  onSelected: _busy
                                      ? null
                                      : (_) {
                                          setState(() => _editEpoch++);
                                          _quantityChanged(value);
                                        },
                                  showCheckmark: false,
                                  selectedColor: accent,
                                  backgroundColor: Colors.white,
                                  surfaceTintColor: Colors.transparent,
                                  side: BorderSide(
                                    color: _quantity == value
                                        ? accent
                                        : AppColors.lightBorderStrong,
                                  ),
                                  labelStyle: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _quantity == value
                                        ? Colors.white
                                        : AppColors.lightTextPrimary,
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal: meat ? 3 : 12,
                                    vertical: 8,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ShashlikQuantityPicker(
                            key: ValueKey(
                              'shashlik-quantity-$_selectedId-$_editEpoch',
                            ),
                            quantity: _quantity,
                            quantityLabel: label,
                            enabled: !_busy && !limitReached,
                            horizontal: true,
                            maxQuantity: maxQuantity,
                            maxQuantityMessage:
                                weightMax != null &&
                                    weightMax < maxShashlikQuantity
                                ? weightMessage
                                : null,
                            unitLabel: unitLabel,
                            onValidityChanged: (valid) =>
                                setState(() => _quantityValid = valid),
                            onChanged: _quantityChanged,
                            onScrollingChanged: (_) {},
                          ),
                          if (weightMessage != null &&
                              (limitReached || overLimit)) ...[
                            const SizedBox(height: 12),
                            Text(
                              weightMessage,
                              key: const ValueKey('meat-weight-limit'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              key: const ValueKey('shashlik-selector-error'),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppColors.lightBorder),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_quantityValid ? label : l10n.shashlikQuantity} · ${total == null ? '—' : Uzs.formatWithFraction(total)}',
                          key: const ValueKey('shashlik-selector-total'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.lightTextPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const ValueKey('shashlik-selector-submit'),
                          onPressed: cartFailed && !_busy
                              ? () => retryCartLoad(
                                  context,
                                  ref,
                                  widget.storeType,
                                )
                              : _busy ||
                                    !_quantityValid ||
                                    limitReached ||
                                    overLimit ||
                                    !_selected.isPurchasable ||
                                    _selected.inReview ||
                                    _selected.isSoldOut ||
                                    (widget.exactItem == null &&
                                        _selected.requiresConfiguration) ||
                                    current == null ||
                                    current.hasPendingMutation ||
                                    current.unconfirmedKeys.isNotEmpty
                              ? null
                              : _add,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(52),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          icon: _busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.add_shopping_cart_outlined),
                          label: Text(
                            line == null
                                ? l10n.shashlikAddToCart
                                : l10n.shashlikSaveQuantity,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keep the action pinned on phones; on short/landscape screens allow the
/// complete sheet to scroll instead of squeezing content or clipping actions.
class _ShashlikSheetLayout extends StatelessWidget {
  const _ShashlikSheetLayout({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final short =
          constraints.maxHeight < 480 ||
          MediaQuery.textScalerOf(context).scale(16) > 22;
      final column = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children)
            if (short && child is Flexible) child.child else child,
        ],
      );
      return short ? SingleChildScrollView(child: column) : column;
    },
  );
}
