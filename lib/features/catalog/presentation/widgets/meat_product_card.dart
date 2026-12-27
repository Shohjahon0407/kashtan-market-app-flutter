import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/routing/store_navigation.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/meat_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../cart/presentation/widgets/meat_weight.dart';
import '../../data/catalog_product_images.dart';
import '../../data/product_models.dart';
import 'meat_product_image.dart';
import 'shashlik_catalog.dart';
import 'shashlik_feedback.dart';

export '../../data/catalog_product_images.dart'
    show MeatProductKind, meatProductKind;

enum _Filter {
  all,
  beef,
  lamb,
  horse,
  qazi,
  liver,
  other;

  static _Filter of(ProductSummary item) => switch (meatProductKind(item)) {
    MeatProductKind.beef => beef,
    MeatProductKind.lamb => lamb,
    MeatProductKind.horse => horse,
    MeatProductKind.qazi => qazi,
    MeatProductKind.beefLiver || MeatProductKind.lambLiver => liver,
    MeatProductKind.other => other,
  };
  String label(AppLocalizations l) => switch (this) {
    all => l.commonAll,
    beef => l.meatBeef,
    lamb => l.meatLamb,
    horse => l.meatHorse,
    qazi => l.meatProductQazi,
    liver => l.meatLiver,
    other => l.meatOther,
  };
}

List<ProductSummary> sortMeatProducts(Iterable<ProductSummary> products) {
  final buckets = <MeatProductKind, List<ProductSummary>>{};
  final seen = <String>{};
  for (final p in products) {
    if (seen.add(p.id)) (buckets[meatProductKind(p)] ??= []).add(p);
  }
  return [for (final k in MeatProductKind.values) ...?buckets[k]];
}

bool _matches(ProductSummary p, String query) {
  if (query.isEmpty) return true;
  final aliases = switch (meatProductKind(p)) {
    MeatProductKind.beef => 'mol goshti говядина',
    MeatProductKind.lamb => 'qoy goshti баранина',
    MeatProductKind.horse => 'ot goshti конина',
    MeatProductKind.qazi => 'qazi казы кази',
    MeatProductKind.beefLiver => 'mol jigar говяжья говядина печень',
    MeatProductKind.lambLiver => 'qoy jigar баранья баранина печень',
    MeatProductKind.other => '',
  };
  final words = normalizeMeatText(
    [p.name, aliases, ...p.variants.map((v) => v.name)].join(' '),
  ).split(' ');
  return query.split(' ').every((q) => words.any((word) => word.startsWith(q)));
}

class MeatCatalogList extends StatefulWidget {
  const MeatCatalogList({
    required this.products,
    required this.controller,
    required this.search,
    required this.autoFocus,
    super.key,
  });
  final List<ProductSummary> products;
  final ScrollController controller;
  final TextEditingController search;
  final bool autoFocus;
  @override
  State<MeatCatalogList> createState() => _MeatCatalogListState();
}

class _MeatCatalogListState extends State<MeatCatalogList> {
  _Filter _active = _Filter.all;
  late List<ProductSummary> _items;
  @override
  void initState() {
    super.initState();
    _items = sortMeatProducts(widget.products);
  }

  @override
  void didUpdateWidget(MeatCatalogList old) {
    super.didUpdateWidget(old);
    if (widget.products != old.products) {
      _items = sortMeatProducts(widget.products);
      if (!_items.any((p) => _Filter.of(p) == _active)) _active = _Filter.all;
    }
  }

  void _change(_Filter filter) {
    if (widget.controller.hasClients) widget.controller.jumpTo(0);
    setState(() => _active = filter);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final query = normalizeMeatText(widget.search.text);
    final filters = {_Filter.all, ..._items.map(_Filter.of)};
    final matches = _items
        .where(
          (p) =>
              (_active == _Filter.all || _active == _Filter.of(p)) &&
              _matches(p, query),
        )
        .toList();
    final rows = [
      ...matches.where((p) => p.isAvailableForBrowsing),
      ...matches.where((p) => !p.isAvailableForBrowsing),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxHeight < 260;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
              child: TextField(
                key: const ValueKey('meat-search'),
                controller: widget.search,
                autofocus: widget.autoFocus,
                onChanged: (_) => _change(_Filter.all),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l.meatSearch,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: MeatTheme.muted,
                  ),
                  filled: true,
                  fillColor: MeatTheme.sand,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 13,
                  ),
                  hintStyle: const TextStyle(
                    color: MeatTheme.muted,
                    fontSize: 15,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  suffixIcon: widget.search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: l.commonClose,
                          onPressed: () {
                            widget.search.clear();
                            _change(_Filter.all);
                            FocusScope.of(context).unfocus();
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            if (!compact)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    for (final f in filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          key: ValueKey('meat-filter-${f.name}'),
                          selected: _active == f,
                          showCheckmark: false,
                          selectedColor: MeatTheme.primary,
                          backgroundColor: MeatTheme.sand,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          label: Text(
                            f.label(l),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _active == f
                                  ? Colors.white
                                  : MeatTheme.ink,
                            ),
                          ),
                          onSelected: (_) {
                            FocusScope.of(context).unfocus();
                            _change(f);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.separated(
                key: const PageStorageKey('meat-product-list'),
                controller: widget.controller,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 22),
                itemCount: rows.isEmpty ? 1 : rows.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => rows.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l.searchEmpty, textAlign: TextAlign.center),
                      )
                    : MeatProductCard(
                        key: ValueKey(rows[i].id),
                        product: rows[i],
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class MeatProductCard extends ConsumerWidget {
  const MeatProductCard({required this.product, super.key});
  final ProductSummary product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = product;
    final l = AppLocalizations.of(context);
    final unit = MeatUnit.of(p);
    final unitText = unit.label(l, p);
    final sold = p.isSoldOut || p.stockLeft == 0;
    final enabled = p.isPurchasable && !p.inReview && !sold;
    final count = ref.watch(
      cartControllerProvider(StoreType.meat).select(
        (state) =>
            state.value?.cart.items
                .where(
                  (i) =>
                      i.product.id == p.id &&
                      i.variant == null &&
                      i.note.isEmpty &&
                      i.selectedAddons.isEmpty,
                )
                .firstOrNull
                ?.quantity ??
            0,
      ),
    );
    void open() => openStoreProduct(context, StoreType.meat, p.id);
    Future<void> choose() async {
      if (p.requiresConfiguration) {
        open();
        return;
      }
      final changed = await showMeatQuantityEditor(context, p);
      if (changed == true && context.mounted) showShashlikSaved(context);
    }

    final photo = Semantics(
      button: true,
      label: '${l.categoryAdDetails}: ${p.name}',
      child: InkWell(
        key: ValueKey('meat-preview-${p.id}'),
        onTap: open,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                MeatProductImage(product: p),
                const Positioned(
                  left: 7,
                  bottom: 7,
                  child: CircleAvatar(
                    radius: 13,
                    backgroundColor: Colors.white,
                    child: Icon(
                      Icons.zoom_in_rounded,
                      color: MeatTheme.ink,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final action = p.requiresConfiguration
        ? l.productChooseOptions
        : count > 0
        ? '$count $unitText'
        : unit.weight
        ? l.meatChooseWeight
        : l.meatChooseCount;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          p.name,
          style: const TextStyle(
            color: MeatTheme.ink,
            fontSize: 17,
            height: 1.23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: Uzs.formatWithFraction(p.price)),
              if (unitText.isNotEmpty)
                TextSpan(
                  text: ' / $unitText',
                  style: const TextStyle(
                    color: MeatTheme.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            height: 1.3,
            color: MeatTheme.pressed,
          ),
        ),
        const SizedBox(height: 12),
        if (enabled)
          FilledButton(
            key: ValueKey('meat-add-${p.id}'),
            onPressed: choose,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              minimumSize: const Size(0, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  count > 0 ? Icons.edit_outlined : Icons.add_rounded,
                  size: 18,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    action,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Text(
            sold ? l.productSoldOut : l.productUnavailable,
            style: const TextStyle(
              color: MeatTheme.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
    return Material(
      key: ValueKey('meat-product-card-${p.id}'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xffEEE4E2)),
      ),
      child: InkWell(
        onTap: enabled ? choose : open,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: LayoutBuilder(
            builder: (context, c) {
              if (MediaQuery.textScalerOf(context).scale(16) > 22 ||
                  c.maxWidth < 250) {
                return Column(
                  children: [
                    SizedBox(width: 160, child: photo),
                    const SizedBox(height: 12),
                    content,
                  ],
                );
              }
              return Row(
                children: [
                  SizedBox(
                    width: (c.maxWidth * .39).clamp(98.0, 156.0),
                    child: photo,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: content),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
