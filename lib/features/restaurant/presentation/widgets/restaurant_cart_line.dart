import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../catalog/data/product_models.dart';
import '../../../catalog/domain/catalog_controller.dart';
import '../../../catalog/presentation/widgets/product_image.dart';
import '../../domain/dish_sizes.dart';

/// Savatdagi bitta taom: rasm, nom, tanlovlar (variant · qo'shimcha · izoh),
/// narx va soni.
class RestaurantCartLine extends ConsumerWidget {
  const RestaurantCartLine({
    required this.item,
    this.enabled = true,
    super.key,
  });

  final CartItem item;

  /// Buyurtma yuborilayotganda o'zgartirib bo'lmaydi.
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final controller = ref.read(
      cartControllerProvider(StoreType.restaurant).notifier,
    );
    // Eski savat qatorida qo'shimcha nomi bo'lmasligi mumkin — detaildan.
    final needsAddonNames = item.selectedAddons.any(
      (addon) => addon.name.isEmpty,
    );
    final detail = needsAddonNames
        ? ref.watch(productDetailProvider(item.product.id)).value
        : null;
    final configuration = [
      if (item.variant != null) item.variant!.name,
      for (final selected in item.selectedAddons)
        if (selected.name.isNotEmpty)
          selected.name
        else
          for (final group in detail?.addonGroups ?? const <AddonGroup>[])
            for (final option in group.options)
              if (option.id == selected.id) option.name,
      if (item.note.trim().isNotEmpty) item.note.trim(),
    ].join(' · ');
    final price = Uzs.format(item.subtotal);
    final muted = colors.onSurfaceVariant;

    return Padding(
      key: ValueKey('restaurant-cart-line-${item.id}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox.square(
              dimension: 64,
              child: ProductImageView(
                imageUrl: item.product.imageUrl,
                iconSize: 24,
                memCacheWidth: 256,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dishLineName(item.product),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                if (configuration.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      configuration,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: muted,
                        height: 1.3,
                      ),
                    ),
                  ),
                if (!item.isOrderable)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      l10n.productUnavailable,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final priceStyle = TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                      color: item.isOrderable ? colors.onSurface : muted,
                    );
                    final priceBlock = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          price,
                          key: ValueKey('restaurant-cart-price-${item.id}'),
                          maxLines: 1,
                          softWrap: false,
                          style: priceStyle,
                        ),
                        // Bir nechta bo'lsa — bittasining narxi.
                        if (item.quantity > 1)
                          Text(
                            '${Uzs.format(item.unitPrice)} × ${item.quantity}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                              height: 1.3,
                            ),
                          ),
                      ],
                    );
                    final control = !item.isOrderable
                        ? TextButton.icon(
                            key: ValueKey('restaurant-cart-remove-${item.id}'),
                            onPressed: enabled
                                ? () => unawaited(controller.remove(item))
                                : null,
                            icon: const Icon(Icons.delete_outline),
                            label: Text(
                              l10n.commonDelete,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : _LineStepper(
                            key: ValueKey('restaurant-cart-stepper-${item.id}'),
                            quantity: item.quantity,
                            semanticLabel: l10n.cartItemsCount(item.quantity),
                            onDecrement: enabled
                                ? () => unawaited(controller.decrement(item))
                                : null,
                            onIncrement: enabled
                                ? () => unawaited(controller.increment(item))
                                : null,
                          );
                    // Narx hech qachon kichraymaydi: yonida joy yetmasa
                    // (tor ekran / katta shrift) tugma pastki qatorga tushadi.
                    final fits =
                        _textWidth(price, priceStyle, context) +
                            AppSpacing.sm +
                            _controlReserve(context) <=
                        constraints.maxWidth;
                    if (fits) {
                      return Row(
                        children: [
                          Expanded(child: priceBlock),
                          const SizedBox(width: AppSpacing.sm),
                          control,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        priceBlock,
                        const SizedBox(height: AppSpacing.sm),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: control,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

double _textWidth(String text, TextStyle style, BuildContext context) {
  final painter = TextPainter(
    // Text widget'i kabi joriy shrift (Inter) bilan o'lchanadi.
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Stepper (yoki "O'chirish") uchun ajratiladigan eng katta joy.
double _controlReserve(BuildContext context) =>
    40 * 2 + MediaQuery.textScalerOf(context).scale(16) * 2.5 + 2;

/// Ixcham `− n +`: narxga joy qoldiradi (narx kichraymasin).
class _LineStepper extends StatelessWidget {
  const _LineStepper({
    required this.quantity,
    required this.semanticLabel,
    required this.onDecrement,
    required this.onIncrement,
    super.key,
  });

  final int quantity;
  final String semanticLabel;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    Widget button(IconData icon, String tooltip, VoidCallback? onPressed) =>
        IconButton(
          color: colors.primary,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          padding: EdgeInsets.zero,
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 20),
        );
    return Semantics(
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.primary),
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(Icons.remove, l10n.cartDecreaseQuantity, onDecrement),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 28),
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
            ),
            button(Icons.add, l10n.cartIncreaseQuantity, onIncrement),
          ],
        ),
      ),
    );
  }
}
