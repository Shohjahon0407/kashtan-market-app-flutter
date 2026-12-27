import 'package:flutter/material.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../recommendations/domain/interaction_tracker.dart';
import '../../../store/data/store_models.dart';
import '../../data/catalog_product_images.dart';
import '../../data/product_models.dart';
import 'product_card.dart';

/// Use the same product and cart controls as the regular grid. No preview
/// requests: all collections come from the landing and current catalog page.
class HouseholdShelf extends StatelessWidget {
  const HouseholdShelf({
    required this.section,
    required this.index,
    this.onSeeAll,
    super.key,
  });

  final ProductSection section;
  final int index;

  /// Vitrina bo'limining to'liq ro'yxati («Barchasi»).
  final VoidCallback? onSeeAll;

  /// Eski qat'iy bo'limlar uchun 3 ta; server vitrina bo'limlari uchun ko'proq
  /// (tartib va sonini admin boshqaradi).
  static const legacyLimit = 3;
  static const merchLimit = 8;

  static List<ProductSection> collections(
    AppLocalizations l10n,
    List<ProductSection> sections,
    List<ProductSummary> items,
  ) {
    final seen = <String>{};
    final result = <ProductSection>[];
    final catalog = {for (final item in items) item.id: item};
    final limit = sections.any((s) => s.isServerDriven)
        ? merchLimit
        : legacyLimit;
    for (final section in sections) {
      final title = switch (section.id) {
        'featured' => l10n.catalogFeatured,
        'discounted' => l10n.catalogDiscounted,
        'popular' => l10n.catalogPopular,
        'new' => l10n.catalogNew,
        _ => section.title.trim(),
      };
      if (title.isEmpty) continue;
      final products = <String, ProductSummary>{};
      for (final entry in section.products) {
        final p = catalog[entry.id] ?? entry;
        if (seen.contains(p.id) || !_eligible(p)) continue;
        if (section.id == 'discounted' &&
            !((num.tryParse(p.oldPrice ?? '') ?? 0) >
                (num.tryParse(p.price) ?? double.infinity))) {
          continue;
        }
        products[p.id] = p;
        if (products.length == 10) break;
      }
      if (products.length < 2) continue;
      seen.addAll(products.keys);
      result.add(
        ProductSection(
          id: section.id,
          title: title,
          subtitle: section.isServerDriven ? section.subtitle.trim() : '',
          collectionId: section.collectionId,
          products: products.values.toList(),
        ),
      );
      if (result.length == limit) break;
    }
    if (result.isEmpty && items.length >= 12) {
      final picks = items.skip(4).take(6).where(_eligible).toList();
      if (picks.length >= 3) {
        result.add(
          ProductSection(
            id: 'featured',
            title: l10n.catalogFeatured,
            products: picks,
          ),
        );
      }
    }
    return result;
  }

  static bool _eligible(ProductSummary p) =>
      p.storeType == StoreType.household &&
      p.id.isNotEmpty &&
      p.isPurchasable &&
      !p.inReview &&
      !p.isSoldOut &&
      p.stockLeft != 0 &&
      catalogProductHasImage(p);

  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width * .41).clamp(142.0, 188.0);
    final height = ProductCard.marketplaceHeight(
      width - 12,
      MediaQuery.textScalerOf(context),
    );
    const colors = XozmakTheme.shelfColors;
    final gradient = colors[index % colors.length];
    return Container(
      margin: const EdgeInsets.only(top: 16, bottom: 8),
      padding: const EdgeInsets.only(top: 16, bottom: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: gradient, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, onSeeAll == null ? 16 : 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 5,
                  height: 24,
                  margin: const EdgeInsets.only(right: 9),
                  decoration: BoxDecoration(
                    color: XozmakTheme.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: XozmakTheme.text,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.45,
                        ),
                      ),
                      if (section.subtitle.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            section.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: XozmakTheme.secondaryText),
                          ),
                        ),
                    ],
                  ),
                ),
                if (onSeeAll != null)
                  TextButton(
                    key: ValueKey('xozmak-shelf-all-${section.id}'),
                    onPressed: onSeeAll,
                    style: TextButton.styleFrom(
                      foregroundColor: XozmakTheme.ink,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(AppLocalizations.of(context).commonAll),
                        const Icon(Icons.chevron_right, size: 18),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: height.ceilToDouble() + 12,
            child: ListView.separated(
              key: PageStorageKey('xozmak-shelf-${section.id}'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: section.products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) => Container(
                width: width,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ProductCard(
                  product: section.products[i],
                  storeType: StoreType.household,
                  marketplace: true,
                  browsingLayout: true,
                  track: ProductTrack(
                    source: section.isPersonal ? 'for_you' : 'shelf',
                    position: i,
                    collectionId: section.collectionId,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
