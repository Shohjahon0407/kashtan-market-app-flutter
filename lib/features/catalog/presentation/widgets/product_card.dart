import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/routing/auth_gate.dart';
import '../../../../core/routing/store_navigation.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_buttons.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/widgets/marketplace_background.dart';
import '../../../../core/ui/widgets/smooth_press.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../favorites/domain/favorites_controller.dart';
import '../../data/product_models.dart';
import '../../domain/product_report_controller.dart';
import 'product_image.dart';
import 'product_image_magnifier.dart';

class ProductCard extends ConsumerWidget {
  const ProductCard({
    required this.product,
    required this.storeType,
    this.compact = false,
    this.catalogStyle = false,
    this.browsingLayout = false,
    this.onTap,
    super.key,
  });

  final ProductSummary product;
  final StoreType storeType;
  final bool compact;
  final bool catalogStyle;
  final bool browsingLayout;
  final VoidCallback? onTap;

  /// Leaves a stable 48dp action row without taking height from the photo
  /// when two scaled title lines or a fallback category heading are needed.
  static SliverGridDelegateWithFixedCrossAxisCount browsingGrid(
    BuildContext context, {
    required double width,
    required double spacing,
    bool hasCategoryHeading = false,
  }) {
    final scale = MediaQuery.textScalerOf(context);
    final columns = (width - spacing) / 2 >= 120 ? 2 : 1;
    final tileWidth = (width - spacing * (columns - 1)) / columns;
    final caption = scale.scale(15) * 2.4 + scale.scale(13) * 1.2 + 49 + 16 + 8;
    final heading = hasCategoryHeading ? scale.scale(12) * 2.5 + 5 : 0.0;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      mainAxisExtent: (tileWidth * .84 + caption + heading).ceilToDouble(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final imageFit = storeType == StoreType.household
        ? BoxFit.contain
        : BoxFit.cover;
    // Faqat shu kartaga tegishli qismlar kuzatiladi — aks holda bitta "+"
    // bosilganda grid'dagi ~40 karta ikki marta qayta quriladi.
    final favoriteBusy = ref.watch(
      favoritesControllerProvider.select(
        (value) => value.value?.busyProductIds.isNotEmpty ?? false,
      ),
    );
    final isFavorite = ref.watch(
      favoritesControllerProvider.select(
        (value) => value.value?.contains(product.id) == true,
      ),
    );
    final reportBusy = ref.watch(
      productReportControllerProvider.select(
        (value) => value.isBusy(product.id),
      ),
    );
    final reported = ref.watch(
      productReportControllerProvider.select(
        (value) => value.isReported(product.id),
      ),
    );
    // Server flagi yoki shu sessiyada hozirgina yuborilgani — ikkalasi ham
    // "Tekshiruvda" holati.
    final inReview = product.inReview || reported;
    final showReportButton =
        !inReview && ref.watch(reportButtonEnabledProvider(storeType));
    // Restoran taomlari sevimlilarga qo'shilmaydi (restoranda sevimlilar yo'q).
    final showFavorite =
        storeType != StoreType.restaurant &&
        product.storeType != StoreType.restaurant;

    return Card(
      color: browsingLayout ? MarketplaceSurface.browseTint : null,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap ?? () => openStoreProduct(context, storeType, product.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImageView(
                    imageUrl: product.imageUrl,
                    fit: imageFit,
                    imageBuilder: (context, imageProvider) =>
                        ProductImageMagnifier(
                          key: ValueKey('product-card-magnifier-${product.id}'),
                          child: Image(image: imageProvider, fit: imageFit),
                        ),
                  ),
                  if (showReportButton)
                    Positioned(
                      top: AppSpacing.xs,
                      left: AppSpacing.xs,
                      child: Material(
                        color: theme.colorScheme.surface.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        child: IconButton(
                          key: ValueKey('product-card-report-${product.id}'),
                          visualDensity: VisualDensity.compact,
                          tooltip: l10n.reportProductButton,
                          onPressed: reportBusy
                              ? null
                              : () => _confirmAndReport(context, ref),
                          icon: Icon(
                            Icons.flag_outlined,
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  if (inReview)
                    Positioned(
                      top: AppSpacing.xs,
                      left: AppSpacing.xs,
                      child: Semantics(
                        key: ValueKey('product-card-in-review-${product.id}'),
                        label: l10n.productInReview,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: theme.colorScheme.tertiaryContainer
                                .withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.hourglass_top,
                                  size: 13,
                                  color: theme.colorScheme.onTertiaryContainer,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l10n.productInReview,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (showFavorite)
                    Positioned(
                      top: AppSpacing.xs,
                      right: AppSpacing.xs,
                      child: Material(
                        color: theme.colorScheme.surface.withValues(alpha: 0.9),
                        shape: const CircleBorder(),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: l10n.favoritesTitle,
                          onPressed: favoriteBusy
                              ? null
                              : () async {
                                  if (!await requireAuthentication(
                                    context,
                                    ref,
                                  )) {
                                    return;
                                  }
                                  if (!context.mounted) return;
                                  await ref
                                      .read(
                                        favoritesControllerProvider.notifier,
                                      )
                                      .toggle(product);
                                },
                          icon: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: isFavorite
                                ? theme.colorScheme.error
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  if (product.imageCount >= 2)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: AppSpacing.xs,
                      child: Center(
                        child: Semantics(
                          key: ValueKey(
                            'product-card-image-count-${product.id}',
                          ),
                          label: l10n.productImageCount(product.imageCount),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: 3,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.collections_outlined,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${product.imageCount}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Tekshiruvdagi mahsulot to'liq KO'RINIB turishi kerak —
                  // scrim faqat oddiy "mavjud emas" holatiga.
                  if (!product.isPurchasable && !inReview)
                    Positioned.fill(
                      child: ColoredBox(
                        color: theme.colorScheme.surface.withValues(
                          alpha: 0.65,
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Text(
                              product.isSoldOut
                                  ? l10n.productSoldOut
                                  : l10n.productUnavailable,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(
                compact || catalogStyle || browsingLayout
                    ? AppSpacing.sm
                    : AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (compact || catalogStyle || browsingLayout
                                ? theme.textTheme.labelLarge
                                : theme.textTheme.bodyMedium)
                            ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: compact || catalogStyle ? 3 : AppSpacing.xs),
                  if (browsingLayout) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Uzs.format(product.price),
                          key: ValueKey('browse-price-${product.id}'),
                          maxLines: 1,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ProductCartControl(
                      product: product,
                      storeType: storeType,
                      inReview: inReview,
                      iconOnlyWhenEmpty: true,
                      large: true,
                      cornerWhenEmpty: true,
                    ),
                  ] else if (catalogStyle)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            Uzs.format(product.price),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        ProductCartControl(
                          product: product,
                          storeType: storeType,
                          compact: true,
                          inReview: inReview,
                          iconOnlyWhenEmpty: true,
                          inlineCompact: true,
                        ),
                      ],
                    )
                  else ...[
                    Text(
                      Uzs.format(product.price),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (compact
                                  ? theme.textTheme.labelMedium
                                  : theme.textTheme.titleSmall)
                              ?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                    SizedBox(height: compact ? AppSpacing.xs : AppSpacing.sm),
                    ProductCartControl(
                      product: product,
                      storeType: storeType,
                      compact: compact,
                      inReview: inReview,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmAndReport(BuildContext context, WidgetRef ref) async {
    if (!await requireAuthentication(context, ref) || !context.mounted) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.reportProductConfirmTitle),
        content: Text(l10n.reportProductConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            style: AppButtons.dialogAction,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.reportProductConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final success = await ref
        .read(productReportControllerProvider.notifier)
        .report(product.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (success) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.reportProductSuccess)),
      );
      return;
    }
    final failure = ref.read(productReportControllerProvider).failure;
    if (failure != null) {
      messenger.showSnackBar(SnackBar(content: Text(failure.localize(l10n))));
    }
  }
}

class ProductCartControl extends ConsumerWidget {
  const ProductCartControl({
    required this.product,
    required this.storeType,
    this.compact = false,
    this.inReview = false,
    this.iconOnlyWhenEmpty = false,
    this.inlineCompact = false,
    this.quantityLabelBuilder,
    this.large = false,
    this.onAdded,
    this.cornerWhenEmpty = false,
    super.key,
  });

  final ProductSummary product;
  final StoreType storeType;
  final bool compact;
  final bool inReview;
  final bool iconOnlyWhenEmpty;
  final bool inlineCompact;
  final String Function(int quantity)? quantityLabelBuilder;
  final bool large;
  final VoidCallback? onAdded;

  /// Empty mini tiles show a corner add button; populated tiles keep a stepper.
  final bool cornerWhenEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final provider = cartControllerProvider(storeType);
    // Butun CartState emas, faqat shu mahsulotga kerakli qismlar — savatdagi
    // har bir o'zgarish grid'dagi barcha kartalarni qayta qurmasin.
    // Faqat SHU kartaga tegishli holat kuzatiladi: bitta mahsulot
    // o'zgarganda grid'dagi qolgan kartalar qayta qurilmaydi.
    final view = ref.watch(
      provider.select((async) {
        final value = async.value;
        final line = _simpleLine(value?.cart.items ?? const []);
        return (
          line: line,
          waiting: async.isLoading && value == null,
          hasError: async.hasError,
        );
      }),
    );
    final simpleLine = view.line;
    final controller = ref.read(provider.notifier);
    final waitingForCart = view.waiting;
    final height = large
        ? 48.0
        : inlineCompact
        ? 34.0
        : compact
        ? 32.0
        : 40.0;

    // Optimistic satr birinchi bosishdayoq stepperga aylanadi.
    if (simpleLine != null && !product.requiresConfiguration && !inReview) {
      return SizedBox(
        key: ValueKey('product-card-stepper-${product.id}'),
        width: inlineCompact
            ? quantityLabelBuilder == null
                  ? large
                        ? 144
                        : 104
                  : 156
            : double.infinity,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cornerWhenEmpty ? colors.surface : colors.primaryContainer,
            border: cornerWhenEmpty
                ? Border.all(color: colors.outlineVariant)
                : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              if (cornerWhenEmpty)
                SizedBox(
                  width: 48,
                  child: _SmallStepButton(
                    icon: Icons.remove,
                    onPressed: () => _runMutation(
                      context,
                      ref,
                      () => controller.decrement(simpleLine),
                    ),
                  ),
                )
              else
                Expanded(
                  flex: 1,
                  child: _SmallStepButton(
                    icon: Icons.remove,
                    onPressed: () => _runMutation(
                      context,
                      ref,
                      () => controller.decrement(simpleLine),
                    ),
                  ),
                ),
              Expanded(
                flex: quantityLabelBuilder == null ? 1 : 2,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      quantityLabelBuilder?.call(simpleLine.quantity) ??
                          '${simpleLine.quantity}',
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              if (cornerWhenEmpty)
                SizedBox(
                  width: 48,
                  child: _SmallStepButton(
                    icon: Icons.add,
                    onPressed: () => _runMutation(
                      context,
                      ref,
                      () => controller.increment(simpleLine),
                    ),
                  ),
                )
              else
                Expanded(
                  flex: 1,
                  child: _SmallStepButton(
                    icon: Icons.add,
                    onPressed: () => _runMutation(
                      context,
                      ref,
                      () => controller.increment(simpleLine),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final child = iconOnlyWhenEmpty
        ? Icon(Icons.add, size: large ? 24 : 18, semanticLabel: l10n.productBuy)
        : Text(
            inReview ? l10n.productInReview : l10n.productBuy,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
    final onPressed =
        inReview || !product.isPurchasable || waitingForCart || view.hasError
        ? null
        : product.requiresConfiguration
        ? () => openStoreProduct(context, storeType, product.id)
        : () => _addProduct(context, ref, controller);

    final button = SizedBox(
      width: inlineCompact || cornerWhenEmpty
          ? (large ? 48 : 36)
          : double.infinity,
      height: height,
      child: SmoothPress(
        enabled: onPressed != null,
        child: iconOnlyWhenEmpty
            ? FilledButton(
                key: ValueKey('product-card-buy-${product.id}'),
                onPressed: onPressed,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  backgroundColor: cornerWhenEmpty ? Colors.transparent : null,
                  disabledBackgroundColor: cornerWhenEmpty
                      ? Colors.transparent
                      : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(large ? 12 : 0),
                  ),
                ),
                child: cornerWhenEmpty
                    ? Container(
                        key: ValueKey('product-card-add-visual-${product.id}'),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: onPressed == null
                              ? colors.surfaceContainerHighest
                              : colors.primary,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.surface, width: 1.5),
                        ),
                        child: Icon(
                          Icons.add,
                          size: 19,
                          color: onPressed == null
                              ? colors.onSurfaceVariant
                              : colors.onPrimary,
                          semanticLabel: l10n.productBuy,
                        ),
                      )
                    : child,
              )
            : FilledButton.tonal(
                key: ValueKey('product-card-buy-${product.id}'),
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? AppSpacing.xs : AppSpacing.sm,
                  ),
                  textStyle:
                      (compact
                              ? Theme.of(context).textTheme.labelSmall
                              : Theme.of(context).textTheme.labelLarge)
                          ?.copyWith(fontWeight: FontWeight.w700),
                ),
                onPressed: onPressed,
                child: child,
              ),
      ),
    );
    return cornerWhenEmpty
        ? Align(alignment: Alignment.centerRight, child: button)
        : button;
  }

  CartItem? _simpleLine(List<CartItem> items) {
    for (final item in items) {
      if (item.product.id == product.id &&
          item.variant == null &&
          item.selectedAddons.isEmpty &&
          item.note.trim().isEmpty) {
        return item;
      }
    }
    return null;
  }

  Future<void> _addProduct(
    BuildContext context,
    WidgetRef ref,
    CartController controller,
  ) async {
    final success = await controller.addProduct(product);
    if (!context.mounted) return;
    if (success) {
      if (onAdded != null) {
        onAdded!();
      } else {
        showProductAddedSnackBar(context);
      }
      return;
    }
    final failure = ref
        .read(cartControllerProvider(storeType))
        .value
        ?.mutationFailure;
    if (failure == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(failure.localize(AppLocalizations.of(context)))),
      );
  }

  Future<void> _runMutation(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() mutation,
  ) async {
    await mutation();
    if (!context.mounted) return;
    final failure = ref
        .read(cartControllerProvider(storeType))
        .value
        ?.mutationFailure;
    if (failure == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(failure.localize(AppLocalizations.of(context)))),
      );
  }
}

void showProductAddedSnackBar(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: colors.primary),
            const SizedBox(width: AppSpacing.sm),
            Flexible(child: Text(l10n.productAdded)),
          ],
        ),
      ),
    );
}

class _SmallStepButton extends StatelessWidget {
  const _SmallStepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SmoothPress(
    enabled: onPressed != null,
    child: IconButton(
      onPressed: onPressed,
      tooltip: icon == Icons.add
          ? AppLocalizations.of(context).cartIncreaseQuantity
          : AppLocalizations.of(context).cartDecreaseQuantity,
      icon: Icon(icon, size: 18),
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.expand(),
      padding: EdgeInsets.zero,
    ),
  );
}
