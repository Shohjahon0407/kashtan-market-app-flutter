import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/weight.dart';
import '../../../../core/ui/theme/meat_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/data/product_models.dart';
import '../../data/cart_models.dart';

enum MeatUnit {
  kg,
  gram,
  piece,
  other;

  static MeatUnit of(ProductSummary product, [ProductVariant? variant]) {
    final code = cartLineUnitCode(product, variant).trim();
    final unit = (code.isEmpty ? display(product, variant) : code)
        .toLowerCase();
    if (cartLineWeightGrams(unit, 1) == 1) return gram;
    return switch (unit) {
      'kg' || 'кг' || 'kilogram' || 'kilogramm' || 'килограмм' => kg,
      'dona' || 'дона' || 'piece' || 'pc' || 'pcs' || 'шт' || 'шт.' => piece,
      _ => other,
    };
  }

  static String display(ProductSummary p, [ProductVariant? v]) {
    final variantLabel = v?.unit.trim() ?? '';
    if (variantLabel.isNotEmpty) return variantLabel;
    if (v != null && v.unitCode.trim().isNotEmpty) return v.unitCode;
    return p.unit.trim().isEmpty ? p.unitCode : p.unit.trim();
  }

  bool get weight => this == kg || this == gram;
  String label(AppLocalizations l, ProductSummary p, [ProductVariant? v]) =>
      switch (this) {
        kg => l.meatKg,
        gram => l.meatGram,
        piece => l.shashlikPieceUnit,
        other => display(p, v),
      };
}

String meatCartSummary(AppLocalizations l, CartData? cart) {
  final amounts = <String, int>{};
  for (final i in cart?.items ?? const <CartItem>[]) {
    final unit = MeatUnit.of(
      i.product,
      i.variant,
    ).label(l, i.product, i.variant);
    amounts.update(unit, (n) => n + i.quantity, ifAbsent: () => i.quantity);
  }
  return amounts.entries.map((e) => '${e.value} ${e.key}'.trim()).join(' · ');
}

/// Use the same integer gram arithmetic as checkout. For pieces, show the
/// server allowance, not an invented weight for an individual piece.
class MeatWeightMeter extends StatelessWidget {
  const MeatWeightMeter({
    required this.cart,
    this.editing,
    this.product,
    this.draft,
    super.key,
  });
  final CartData cart;
  final CartItem? editing;
  final ProductSummary? product;
  final int? draft;
  @override
  Widget build(BuildContext context) {
    final limit = cart.maxWeightKg;
    if (limit == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final grams = (limit * 1000).round();
    final added = product == null
        ? 0
        : cartLineWeightGrams(
            cartLineUnitCode(product!, editing?.variant),
            draft ?? 0,
          );
    final used = (cart.weightKgExcluding(editing) * 1000).round() + added;
    final remaining = grams - used;
    final onlyWeight =
        cart.items.every((i) => MeatUnit.of(i.product, i.variant).weight) &&
        (product == null || MeatUnit.of(product!, editing?.variant).weight);
    return Container(
      key: const ValueKey('meat-weight-meter'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MeatTheme.sand,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            onlyWeight
                ? '${l.meatOrderWeight}: ${formatWeightKg(used / 1000)} / ${formatWeightKg(limit)} ${l.meatKg}'
                : l.meatWeightLimitHint(formatWeightKg(limit)),
            style: const TextStyle(
              color: MeatTheme.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: grams == 0 ? 1 : (used / grams).clamp(0.0, 1.0),
            color: MeatTheme.primary,
            backgroundColor: Colors.white,
            minHeight: 6,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 6),
          Text(
            remaining < 0
                ? l.meatOverLimit(formatWeightKg(-remaining / 1000))
                : remaining == 0
                ? l.meatLimitReached
                : l.meatRemaining(formatWeightKg(remaining / 1000)),
            style: const TextStyle(
              color: MeatTheme.pressed,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
