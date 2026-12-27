import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../data/product_models.dart';
import 'household_category_landing.dart';

/// The search stays pinned; the visual category strip scrolls with the feed.
class HouseholdCatalogNavigation extends StatelessWidget {
  const HouseholdCatalogNavigation({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    required this.onSearch,
    required this.onCategories,
    this.searchOnly = false,
    super.key,
  });

  final List<ProductCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;
  final VoidCallback onSearch;
  final VoidCallback onCategories;
  final bool searchOnly;

  static double searchHeight(BuildContext context) =>
      math.max(56, MediaQuery.textScalerOf(context).scale(15) * 1.3 + 16);
  static double height(BuildContext context) =>
      searchHeight(context) + HouseholdCategoryShortcuts.height(context);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: searchHeight(context),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: XozmakTheme.canvas,
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('household-search-entry'),
                        onTap: onSearch,
                        child: Container(
                          height: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                size: 22,
                                color: AppColors.lightTextSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  l10n.householdSearchHint,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: AppColors.lightTextSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    key: const ValueKey('household-categories-button'),
                    tooltip: l10n.catalogCategoryFilter,
                    onPressed: onCategories,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(48),
                      backgroundColor: XozmakTheme.primary,
                    ),
                    icon: const Icon(
                      Icons.grid_view_rounded,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!searchOnly)
            HouseholdCategoryShortcuts(
              categories: categories,
              selectedId: selectedId,
              onSelected: onSelected,
            ),
        ],
      ),
    );
  }
}

class HouseholdCategoryShortcuts extends StatelessWidget {
  const HouseholdCategoryShortcuts({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    super.key,
  });

  final List<ProductCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  static double height(BuildContext context) =>
      78 + MediaQuery.textScalerOf(context).scale(12) * 2.6;

  @override
  Widget build(BuildContext context) {
    final ordered = [
      for (final section in buildHouseholdCategorySections(categories))
        ...section.items,
    ];
    final width = math.max(
      82.0,
      MediaQuery.textScalerOf(context).scale(12) * 6.8,
    );
    return SizedBox(
      height: height(context),
      child: ListView.builder(
        key: const PageStorageKey('household-category-shortcuts'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: ordered.length + 1,
        itemExtent: width,
        itemBuilder: (context, index) {
          final item = index == 0 ? null : ordered[index - 1];
          final selected = selectedId == item?.category.id;
          return Semantics(
            selected: selected,
            child: InkWell(
              key: ValueKey('household-shortcut-${item?.category.id ?? "all"}'),
              onTap: () => onSelected(item?.category.id),
              borderRadius: BorderRadius.circular(16),
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  Container(
                    width: 70,
                    height: 60,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: item?.panelColor ?? XozmakTheme.soft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: item == null
                        ? const Icon(
                            Icons.widgets_rounded,
                            size: 30,
                            color: XozmakTheme.primary,
                          )
                        : HouseholdCategoryImage(item: item, cacheWidth: 200),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item?.category.name ??
                        AppLocalizations.of(context).commonAll,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? XozmakTheme.ink
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
