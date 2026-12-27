import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/data/product_models.dart';
import '../../domain/dish_selection.dart';

/// Bitta qo'shimchalar guruhi: `single` — radio, `multiple` — checkbox.
/// Faqat mavjud optsiyalar chiziladi.
class AddonGroupPicker extends StatelessWidget {
  const AddonGroupPicker({
    required this.group,
    required this.selection,
    required this.showValidation,
    required this.onToggle,
    super.key,
  });

  final AddonGroup group;
  final DishSelection selection;

  /// "Savatga qo'shish" bosilgan-u, guruh to'ldirilmagan — qizil izoh.
  final bool showValidation;
  final ValueChanged<AddonOption> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final single = group.selectionType == 'single';
    final minimum = DishSelection.minimumFor(group);
    final missing = showValidation && selection.isMissing(group);
    final options = [
      for (final option in group.options)
        if (option.isAvailable) option,
    ];
    final hint = single
        ? l10n.restaurantChooseOne
        : group.maxSelect > 0
        ? l10n.restaurantChooseUpTo(group.maxSelect)
        : null;

    return Column(
      key: ValueKey('restaurant-addon-group-${group.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                group.name,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (minimum > 0)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: missing
                      ? colors.errorContainer
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: Text(
                    l10n.productRequired,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: missing
                          ? colors.onErrorContainer
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        if (missing)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              l10n.productChooseMin,
              key: ValueKey('restaurant-addon-missing-${group.id}'),
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ),
        const SizedBox(height: AppSpacing.xs),
        for (final option in options)
          _OptionRow(
            key: ValueKey('restaurant-addon-${option.id}'),
            option: option,
            single: single,
            selected: selection.isSelected(group, option),
            onTap: () => onToggle(option),
          ),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.option,
    required this.single,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final AddonOption option;
  final bool single;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = Uzs.format(option.price);
    final free = price.isEmpty || RegExp(r'^0+(\.0+)?$').hasMatch(option.price);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(
              single
                  ? (selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked)
                  : (selected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank),
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(option.name, style: theme.textTheme.bodyLarge),
            ),
            if (!free)
              Text(
                '+$price',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
