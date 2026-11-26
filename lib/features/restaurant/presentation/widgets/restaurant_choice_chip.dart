import 'package:flutter/material.dart';

/// Restoran tanlov chipi: tanlangani TO'Q yashil fonda oq yozuv, qolgani oq
/// fonda chegara bilan. Och (pastel) tanlov rangi ishlatilmaydi — asosiy
/// tanlovlar aniq ko'rinsin.
ChoiceChip restaurantChoiceChip(
  BuildContext context, {
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
  Key? key,
}) {
  final colors = Theme.of(context).colorScheme;
  return ChoiceChip(
    key: key,
    label: Text(label),
    labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
      color: selected ? colors.onPrimary : colors.onSurface,
      fontWeight: FontWeight.w700,
    ),
    selected: selected,
    showCheckmark: false,
    selectedColor: colors.primary,
    backgroundColor: colors.surface,
    side: BorderSide(color: selected ? colors.primary : colors.outlineVariant),
    onSelected: onSelected,
  );
}
