import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show SliverConstraints, SliverGridLayout;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/failure_l10n.dart';
import '../../../../core/routing/auth_gate.dart';
import '../../../../core/routing/store_navigation.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_buttons.dart';
import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../core/ui/widgets/marketplace_background.dart';
import '../../../../core/ui/widgets/smooth_press.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../cart/domain/cart_controller.dart';
import '../../../favorites/domain/favorites_controller.dart';
import '../../../recommendations/domain/interaction_tracker.dart';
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
    this.marketplace = false,
    this.showReport = true,
    this.onTap,
    this.track,
    super.key,
  });

  /// Analitika: berilsa, karta ko'rsatilishi va bosilishi yoziladi.
  final ProductTrack? track;

  /// Savat tavsiyalarida shikoyat bayroqchasi chiqmaydi: u yerda qizil
  /// bayroq ogohlantirishga o'xshab qolardi (shikoyat mahsulot sahifasida).
  final bool showReport;

  final ProductSummary product;
  final StoreType storeType;
  final bool compact;
  final bool catalogStyle;
  final bool browsingLayout;
  final bool marketplace;
  final VoidCallback? onTap;

  /// Leaves a stable 48dp action row without taking height from the photo
  /// when two scaled title lines or a fallback category heading are needed.
  /// [hasStockLine] — kartalarda "Qoldiq: N ta" qatori chiqadi (Xozmak).
  static SliverGridDelegateWithFixedCrossAxisCount browsingGrid(
    BuildContext context, {
    required double width,
    required double spacing,
    bool hasCategoryHeading = false,
    bool hasStockLine = false,
  }) => _browsingGridFor(
    MediaQuery.textScalerOf(context),
    width: width,
    spacing: spacing,
    hasCategoryHeading: hasCategoryHeading,
    hasStockLine: hasStockLine,
  );

  /// [browsingGrid] ning kengligi sliver'dan olinadigan varianti.
  ///
  /// `SliverLayoutBuilder` + [browsingGrid] har scroll kadrida (scrollOffset
  /// o'zgarishi bilan) yangi delegate quradi va ko'rinib turgan barcha
  /// kartalarni qayta qurardi (30 kadrda 222 ta build). Bu delegate kenglikni
  /// `getLayout` ichida hisoblaydi — build faqat ma'lumot o'zgarganda.
  static SliverGridDelegate browsingGridDelegate(
    BuildContext context, {
    required double spacing,
    bool hasCategoryHeading = false,
    bool hasStockLine = false,
    bool marketplace = false,
  }) => _BrowsingGridDelegate(
    marketplace: marketplace,
    textScaler: MediaQuery.textScalerOf(context),
    spacing: spacing,
    hasCategoryHeading: hasCategoryHeading,
    hasStockLine: hasStockLine,
  );

  static int marketplaceColumns(double width, double spacing) => width >= 860
      ? 4
      : width >= 600
      ? 3
      : (width - spacing) / 2 >= 120
      ? 2
      : 1;

  static double marketplaceHeight(double width, TextScaler scale) =>
      width + _HouseholdCaption.height(scale);

  static SliverGridDelegateWithFixedCrossAxisCount _browsingGridFor(
    TextScaler scale, {
    required double width,
    required double spacing,
    required bool hasCategoryHeading,
    required bool hasStockLine,
    bool marketplace = false,
  }) {
    final columns = marketplace
        ? marketplaceColumns(width, spacing)
        : (width - spacing) / 2 >= 120
        ? 2
        : 1;
    final tileWidth = (width - spacing * (columns - 1)) / columns;
    // Nom (15, 2 qator) + narx (14) + [qoldiq (12)] + tugma.
    final caption = scale.scale(15) * 2.4 + scale.scale(14) * 1.2 + 49 + 16 + 8;
    final stock = hasStockLine ? ProductStockLeftLine.extent(scale) : 0.0;
    final heading = hasCategoryHeading ? scale.scale(12) * 2.5 + 5 : 0.0;
    if (marketplace) {
      return SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: spacing,
        mainAxisSpacing: 18,
        mainAxisExtent: (marketplaceHeight(tileWidth, scale) + heading)
            .ceilToDouble(),
      );
    }
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      crossAxisSpacing: spacing,
      mainAxisSpacing: spacing,
      mainAxisExtent: (tileWidth * .84 + caption + stock + heading)
          .ceilToDouble(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final track = this.track;
    if (track != null) {
      // Ko'rsatilish: tracker sessiyada bir joyda bir marta yozadi, shuning
      // uchun takroriy rebuild bepul (Set tekshiruvi). Provider holatiga
      // tegmaydi — build ichida xavfsiz.
      ref
          .read(interactionTrackerProvider)
          .recordImpression(product.id, track, storeType: storeType);
    }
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
        showReport &&
        !inReview &&
        ref.watch(reportButtonEnabledProvider(storeType));
    // Restoran taomlari sevimlilarga qo'shilmaydi (restoranda sevimlilar yo'q).
    final showFavorite =
        storeType != StoreType.restaurant &&
        product.storeType != StoreType.restaurant;

    return Card(
      color: marketplace
          ? Colors.transparent
          : browsingLayout
          ? MarketplaceSurface.browseTint
          : null,
      elevation: marketplace ? 0 : null,
      shape: marketplace ? const RoundedRectangleBorder() : null,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () {
          if (track != null) {
            ref
                .read(interactionTrackerProvider)
                .recordClick(product.id, track, storeType: storeType);
          }
          final onTap = this.onTap;
          onTap != null
              ? onTap()
              : openStoreProduct(context, storeType, product.id);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                clipBehavior: marketplace ? Clip.antiAlias : Clip.none,
                decoration: BoxDecoration(
                  color: marketplace ? XozmakTheme.canvas : null,
                  borderRadius: BorderRadius.circular(marketplace ? 16 : 0),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProductImageView(
                      imageUrl: product.imageUrl,
                      fit: imageFit,
                      imageBuilder: (context, imageProvider) =>
                          ProductImageMagnifier(
                            key: ValueKey(
                              'product-card-magnifier-${product.id}',
                            ),
                            child: Image(image: imageProvider, fit: imageFit),
                          ),
                    ),
                    if (marketplace && product.oldPrice != null && !inReview)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        right: 6,
                        child: _DiscountTag(product: product),
                      ),
                    if (showReportButton)
                      Positioned(
                        top: AppSpacing.xs,
                        left: AppSpacing.xs,
                        child: Material(
                          color: theme.colorScheme.surface.withValues(
                            alpha: 0.9,
                          ),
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
                                  Icon(
                                    Icons.hourglass_top,
                                    size: 13,
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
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
                          color: theme.colorScheme.surface.withValues(
                            alpha: 0.9,
                          ),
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
                                      reason: 'favorites',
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
                              isFavorite
                                  ? Icons.favorite
                                  : Icons.favorite_border,
                              color: isFavorite
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    // Tekshiruvdagi mahsulot to'liq KO'RINIB turishi kerak —
                    // scrim faqat oddiy "mavjud emas" holatiga. Omborda
                    // qolmagan (qoldiq 0) mahsulot ham "Tugadi".
                    if (!product.isAvailableForBrowsing && !inReview)
                      Positioned.fill(
                        child: ColoredBox(
                          color: theme.colorScheme.surface.withValues(
                            alpha: 0.65,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Text(
                                product.isSoldOut || product.stockLeft == 0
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
            ),
            if (marketplace)
              _HouseholdCaption(product: product, inReview: inReview)
            else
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
                    SizedBox(
                      height: compact || catalogStyle ? 3 : AppSpacing.xs,
                    ),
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
                              fontSize: 14,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      ProductStockLeftLine(product: product),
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
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      Uzs.format(product.price),
                                      maxLines: 1,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontSize: 14,
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                  ),
                                ),
                                ProductStockLeftLine(product: product),
                              ],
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
                      // Narx — kartadagi eng muhim ma'lumot: katta shriftda ham
                      // "10 000 s…" bo'lib kesilmaydi, sig'guncha kichrayadi.
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            Uzs.format(product.price),
                            maxLines: 1,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: compact ? 14 : null,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      ProductStockLeftLine(product: product),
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
    if (!await requireAuthentication(context, ref, reason: 'report') ||
        !context.mounted) {
      return;
    }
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

class _HouseholdCaption extends StatelessWidget {
  const _HouseholdCaption({required this.product, required this.inReview});

  final ProductSummary product;
  final bool inReview;

  static double height(TextScaler scale) =>
      8 +
      scale.scale(18) * 1.25 +
      4 +
      scale.scale(14) * 2.55 +
      6 +
      48 +
      ProductStockLeftLine.extent(scale);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: height(scale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          SizedBox(
            height: scale.scale(18) * 1.25,
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(
                Uzs.format(product.price),
                key: ValueKey('browse-price-${product.id}'),
                style: const TextStyle(
                  fontSize: 18,
                  letterSpacing: -.4,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: XozmakTheme.text,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w500,
                color: XozmakTheme.secondaryText,
              ),
            ),
          ),
          if (ProductStockLeftLine.shows(product))
            ProductStockLeftLine(product: product)
          else if (product.reviewsCount > 0 &&
              product.averageRating != null &&
              product.averageRating! > 0 &&
              product.averageRating! <= 5)
            SizedBox(
              height: ProductStockLeftLine.extent(scale),
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFF3A419),
                      size: 16,
                    ),
                    Text(
                      ' ${product.averageRating!.toStringAsFixed(1)}  (${product.reviewsCount})',
                      style: const TextStyle(
                        color: XozmakTheme.secondaryText,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          ProductCartControl(
            product: product,
            storeType: StoreType.household,
            inReview: inReview,
            large: true,
            marketplace: true,
          ),
        ],
      ),
    );
  }
}

class _DiscountTag extends StatelessWidget {
  const _DiscountTag({required this.product});
  final ProductSummary product;

  @override
  Widget build(BuildContext context) {
    final old = num.tryParse(product.oldPrice ?? '');
    final now = num.tryParse(product.price);
    if (old == null ||
        now == null ||
        !old.isFinite ||
        !now.isFinite ||
        now <= 0 ||
        old <= now) {
      return const SizedBox.shrink();
    }
    final percent = (100 * (old - now) / old).floor();
    if (percent < 1) return const SizedBox.shrink();
    return IgnorePointer(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.only(right: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                key: ValueKey('xozmak-discount-${product.id}'),
                decoration: BoxDecoration(
                  color: XozmakTheme.sun,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  child: Text(
                    '−$percent%',
                    style: const TextStyle(
                      color: XozmakTheme.text,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                Uzs.format(product.oldPrice),
                style: const TextStyle(
                  color: AppColors.lightTextSecondary,
                  decoration: TextDecoration.lineThrough,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
    this.marketplace = false,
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
  final bool marketplace;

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
          // Faqat savat UMUMAN yuklanmagan bo'lsa: eski qiymat bilan kelgan
          // xato (fonda yangilash) qo'shishni to'smaydi.
          hasError: async.hasError && value == null,
          // 999 / ombor qoldig'i / go'sht og'irligi chegarasida "+" o'chadi —
          // controller bunday so'rovni baribir jim rad etadi.
          canAdd: value?.cart.canIncrease(product, line: line) ?? true,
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
            color: cornerWhenEmpty
                ? colors.surface
                : marketplace
                ? XozmakTheme.soft
                : colors.primaryContainer,
            border: cornerWhenEmpty
                ? Border.all(color: colors.outlineVariant)
                : null,
            borderRadius: BorderRadius.circular(
              marketplace ? 24 : AppRadius.md,
            ),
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
                    onPressed: view.canAdd
                        ? () => _runMutation(
                            context,
                            ref,
                            () => controller.increment(simpleLine),
                          )
                        : null,
                  ),
                )
              else
                Expanded(
                  flex: 1,
                  child: _SmallStepButton(
                    icon: Icons.add,
                    onPressed: view.canAdd
                        ? () => _runMutation(
                            context,
                            ref,
                            () => controller.increment(simpleLine),
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final child = marketplace
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!inReview) ...[
                  const Icon(Icons.shopping_basket_outlined, size: 18),
                  const SizedBox(width: 6),
                ],
                Text(
                  inReview
                      ? l10n.productInReview
                      : product.requiresConfiguration
                      ? l10n.productChooseOptions
                      : l10n.productAddShort,
                ),
              ],
            ),
          )
        : iconOnlyWhenEmpty
        ? Icon(
            Icons.add,
            size: large ? 24 : 18,
            semanticLabel: l10n.productAddShort,
          )
        // Katta shriftda "Xarid qil…" bo'lib kesilmasin — sig'guncha kichrayadi.
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              inReview ? l10n.productInReview : l10n.productAddShort,
              maxLines: 1,
            ),
          );
    final onPressed =
        inReview ||
            !product.isPurchasable ||
            product.isSoldOut ||
            product.stockLeft == 0 ||
            waitingForCart ||
            (!product.requiresConfiguration && !view.canAdd)
        ? null
        : view.hasError
        ? () => retryCartLoad(context, ref, storeType)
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
                          semanticLabel: l10n.productAddShort,
                        ),
                      )
                    : child,
              )
            : FilledButton.tonal(
                key: ValueKey('product-card-buy-${product.id}'),
                style: FilledButton.styleFrom(
                  foregroundColor: marketplace ? XozmakTheme.ink : null,
                  backgroundColor: marketplace ? XozmakTheme.soft : null,
                  shape: marketplace ? const StadiumBorder() : null,
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? AppSpacing.xs : AppSpacing.sm,
                  ),
                  // Asosiy harakat tugmasi: ixcham kartada ham 13 (avval 11).
                  textStyle:
                      (compact
                              ? Theme.of(context).textTheme.labelMedium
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

/// Savat yuklanmay qolgan (xato, qiymat yo'q): "qo'shish" bosilsa savat
/// qayta so'raladi va sababi aytiladi — tugma jimgina o'chib qolmaydi.
void retryCartLoad(BuildContext context, WidgetRef ref, StoreType storeType) {
  unawaited(ref.read(cartControllerProvider(storeType).notifier).refresh());
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).errorNetwork)),
    );
}

/// [onOpenCart] berilsa xabarda «Savatga o'tish» tugmasi bo'ladi (sahifada
/// savatga boshqa yo'l ko'rinmasa).
void showProductAddedSnackBar(
  BuildContext context, {
  VoidCallback? onOpenCart,
}) {
  final l10n = AppLocalizations.of(context);
  final colors = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: Duration(seconds: onOpenCart == null ? 2 : 4),
        // Tugmali xabar ham o'zi yopiladi.
        persist: false,
        action: onOpenCart == null
            ? null
            : SnackBarAction(
                label: l10n.productAddedOpenCart,
                onPressed: onOpenCart,
              ),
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

/// "Qoldiq: N ta" — faqat qoldiq hisoblanadigan do'konda (Xozmak) va
/// mahsulot KAM qolganda ([lowStockThreshold] va undan kam). Ko'p qoldiq
/// kartani shovqinga to'ldirardi. 0 da odatda hech narsa (kartada "Tugadi"
/// pardasi bor); pardasiz kartalar [showSoldOut] bilan "Tugadi" yozadi.
class ProductStockLeftLine extends StatelessWidget {
  const ProductStockLeftLine({
    required this.product,
    this.showSoldOut = false,
    super.key,
  });

  final ProductSummary product;
  final bool showSoldOut;

  /// Shundan ko'p qolgan mahsulotda son ko'rsatilmaydi.
  static const lowStockThreshold = 5;

  /// Qoldiq soni ko'rsatiladimi (0 < qoldiq <= [lowStockThreshold]).
  static bool isLowStock(int? left) =>
      left != null && left > 0 && left <= lowStockThreshold;

  /// Grid/lenta balandligiga qoldiq qatori uchun joy kerakmi.
  static bool shows(ProductSummary product) => isLowStock(product.stockLeft);

  static const _fontSize = 12.0;
  static const _lineHeight = 1.2;
  static const _gap = 2.0;

  /// Qat'iy balandlikli grid/lentalar uchun qator balandligi (zaxira bilan).
  static double extent(TextScaler scale) =>
      scale.scale(_fontSize) * _lineHeight + _gap + 1;

  @override
  Widget build(BuildContext context) {
    final left = product.stockLeft;
    final soldOut = left == 0 && showSoldOut;
    if (!soldOut && !isLowStock(left)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: _gap),
      // Son hech qachon "…" bilan kesilmaydi — sig'masa kichrayadi.
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            soldOut ? l10n.productSoldOut : l10n.productStockLeft(left ?? 0),
            key: ValueKey('product-stock-left-${product.id}'),
            maxLines: 1,
            style: theme.textTheme.labelMedium?.copyWith(
              fontSize: _fontSize,
              height: _lineHeight,
              fontWeight: FontWeight.w600,
              color: soldOut
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _SmallStepButton extends StatelessWidget {
  const _SmallStepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final button = SmoothPress(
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
    if (onPressed != null) return button;
    // Chegarada o'chgan "+" bosilganda bosish kartaga o'tib, mahsulot
    // sahifasini ochib yubormasin.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: button,
    );
  }
}

class _BrowsingGridDelegate extends SliverGridDelegate {
  const _BrowsingGridDelegate({
    required this.textScaler,
    required this.marketplace,
    required this.spacing,
    required this.hasCategoryHeading,
    required this.hasStockLine,
  });

  final TextScaler textScaler;
  final bool marketplace;
  final double spacing;
  final bool hasCategoryHeading;
  final bool hasStockLine;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) =>
      ProductCard._browsingGridFor(
        textScaler,
        width: constraints.crossAxisExtent,
        marketplace: marketplace,
        spacing: spacing,
        hasCategoryHeading: hasCategoryHeading,
        hasStockLine: hasStockLine,
      ).getLayout(constraints);

  @override
  bool shouldRelayout(_BrowsingGridDelegate oldDelegate) =>
      oldDelegate.textScaler != textScaler ||
      oldDelegate.marketplace != marketplace ||
      oldDelegate.spacing != spacing ||
      oldDelegate.hasCategoryHeading != hasCategoryHeading ||
      oldDelegate.hasStockLine != hasStockLine;
}
