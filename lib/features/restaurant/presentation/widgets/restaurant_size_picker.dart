import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/data/product_models.dart';

/// Taom oynasidagi o'lcham tanlovi — ustma-ust qatorlar, narxlarni solishtirish
/// oson bo'lsin: o'lcham nomi, gramm (kiritilgan bo'lsa) va narx.
class RestaurantSizePicker extends StatelessWidget {
  const RestaurantSizePicker({
    required this.group,
    required this.selectedId,
    required this.onSelect,
    super.key,
  });

  final SizeGroup group;
  final String selectedId;
  final ValueChanged<SizeOption> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      key: ValueKey('restaurant-sizes-${group.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.dishSizeTitle,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final size in group.sizes)
          _SizeRow(
            key: ValueKey('restaurant-size-${size.productId}'),
            size: size,
            selected: size.productId == selectedId,
            onTap: () => onSelect(size),
          ),
      ],
    );
  }
}

class _SizeRow extends StatelessWidget {
  const _SizeRow({
    required this.size,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final SizeOption size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final enabled = size.isOrderable;
    final muted = colors.onSurfaceVariant;
    final grams = size.servingGrams;
    final oldPrice = size.oldPrice == null ? '' : Uzs.format(size.oldPrice);

    return Semantics(
      selected: selected,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: InkWell(
        onTap: enabled && !selected ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: !enabled
                      ? colors.outlineVariant
                      : selected
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            size.label,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: enabled ? null : muted,
                            ),
                          ),
                          if (!enabled)
                            _Pill(
                              text: l10n.productSoldOut,
                              background: colors.surfaceContainerHighest,
                              foreground: muted,
                            ),
                        ],
                      ),
                      if (grams != null)
                        Text(
                          l10n.dishServingGrams(grams),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Uzs.format(size.price),
                      key: ValueKey('restaurant-size-price-${size.productId}'),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: enabled ? colors.primary : muted,
                      ),
                    ),
                    if (oldPrice.isNotEmpty)
                      Text(
                        oldPrice,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
