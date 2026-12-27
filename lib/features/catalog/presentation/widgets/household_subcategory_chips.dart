import 'package:flutter/material.dart';

import '../../../../generated/l10n/app_localizations.dart';
import '../../data/product_models.dart';

/// Ochilgan kategoriya qaysi asosiy bo'limga tegishli: o'zi asosiy bo'lim
/// bo'lsa — o'zi, ichki kategoriya bo'lsa — otasi. Topilmasa `null`.
ProductCategory? householdCategoryRoot(
  List<ProductCategory> categories,
  String? categoryId,
) {
  if (categoryId == null || categoryId.isEmpty) return null;
  for (final root in categories) {
    if (root.id == categoryId) return root;
    for (final child in root.children) {
      if (child.id == categoryId) return root;
    }
  }
  return null;
}

/// Kategoriya nomi (asosiy bo'lim yoki ichki kategoriya).
String? householdCategoryName(
  List<ProductCategory> categories,
  String? categoryId,
) {
  final root = householdCategoryRoot(categories, categoryId);
  if (root == null) return null;
  if (root.id == categoryId) return root.name;
  return root.children.firstWhere((child) => child.id == categoryId).name;
}

/// Tovari bor ichki kategoriyalar, server tartibida.
List<ProductCategory> householdVisibleChildren(ProductCategory root) =>
    root.children.where((child) => child.productCount > 0).toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder : a.name.compareTo(b.name);
      });

/// Asosiy bo'lim ichidagi ichki kategoriyalar qatori: «Barchasi», «Otvyortkalar»,
/// «Sverlolar»… Mijoz minglab aralash tovar o'rniga kerakli turini tanlaydi.
class HouseholdSubcategoryChips extends StatelessWidget {
  const HouseholdSubcategoryChips({
    required this.root,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final ProductCategory root;
  final String selectedId;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final children = householdVisibleChildren(root);
    if (children.length < 2) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final items = [
      (id: root.id, label: l10n.commonAll),
      for (final child in children) (id: child.id, label: child.name),
    ];
    return SizedBox(
      key: const ValueKey('household-subcategories'),
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          final selected = item.id == selectedId;
          return ChoiceChip(
            key: ValueKey('household-subcategory-${item.id}'),
            label: Text(item.label),
            selected: selected,
            showCheckmark: false,
            onSelected: selected ? null : (_) => onSelect(item.id),
          );
        },
      ),
    );
  }
}
