import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/widgets/ofiyat_background.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/data/product_models.dart';
import '../../../catalog/presentation/widgets/product_image.dart';
import 'restaurant_add_button.dart';
import 'restaurant_menu_layout.dart';

/// Menyudagi taom kartasi (2 ustunli grid):
///
/// - rasm (1:1, kvadrat) — ustida hech narsa yo'q;
/// - nom ([nameLines] qator — grid qatoridagi eng uzun nom bo'yicha);
/// - narx — alohida qatorda, savatda bo'lsa ham kichraymaydi;
/// - narx ostida o'ngda ixcham `+` yoki `− n +`, ikkalasiga bir xil joy.
///
/// Kartaga bosilsa taom oynasi ([onOpen]) ochiladi.
class RestaurantDishCard extends StatelessWidget {
  const RestaurantDishCard({
    required this.dish,
    required this.layout,
    required this.nameLines,
    required this.onOpen,
    super.key,
  });

  final ProductSummary dish;
  final RestaurantMenuLayout layout;

  /// Nom uchun ajratilgan qatorlar (1 yoki 2).
  final int nameLines;
  final VoidCallback onOpen;

  bool get _available =>
      dish.isPurchasable && !dish.isSoldOut && !dish.inReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final available = _available;
    final title = SizedBox(
      height: layout.nameHeightFor(nameLines),
      child: Text(
        dish.name,
        maxLines: nameLines,
        overflow: TextOverflow.ellipsis,
        style: RestaurantMenuLayout.nameStyle(theme.textTheme),
      ),
    );
    final price = SizedBox(
      height: layout.priceHeight,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            Uzs.format(dish.price),
            key: ValueKey('restaurant-dish-price-${dish.id}'),
            maxLines: 1,
            style: RestaurantMenuLayout.priceStyle(theme.textTheme).copyWith(
              color: available ? colors.primary : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );

    Widget image = ProductImageView(imageUrl: dish.imageUrl, iconSize: 32);
    if (!available) {
      // Tugagan taom — rasm kulrang ("Tugadi" pastdagi tugma o'rnida).
      image = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0.2126, 0.7152, 0.0722, 0, 0, //
          0, 0, 0, 0.6, 0,
        ]),
        child: image,
      );
    }
    return Material(
      key: ValueKey('restaurant-dish-${dish.id}'),
      color: RestaurantMenuLayout.cardFill,
      elevation: OfiyatBackground.cardElevation,
      shadowColor: OfiyatBackground.cardShadow,
      shape: OfiyatBackground.cardShape(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('restaurant-dish-open-${dish.id}'),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: ValueKey('restaurant-dish-image-${dish.id}'),
              height: layout.imageHeight,
              child: image,
            ),
            Ink(
              key: ValueKey('restaurant-dish-caption-${dish.id}'),
              color: RestaurantMenuLayout.captionTint,
              padding: const EdgeInsets.fromLTRB(
                RestaurantMenuLayout.cardPadding,
                RestaurantMenuLayout.cardTopGap,
                RestaurantMenuLayout.cardPadding,
                RestaurantMenuLayout.cardBottomPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title,
                  const SizedBox(height: RestaurantMenuLayout.namePriceGap),
                  price,
                  const SizedBox(height: RestaurantMenuLayout.priceControlGap),
                  SizedBox(
                    height: layout.controlHeight,
                    child: available
                        ? RestaurantAddButton(dish: dish, onConfigure: onOpen)
                        : _UnavailableBar(text: _unavailableText(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _unavailableText(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (dish.inReview) return l10n.productInReview;
    if (dish.isSoldOut) return l10n.productSoldOut;
    return l10n.productUnavailable;
  }
}

/// Tugagan taom: tugma o'rnida kulrang yozuv.
class _UnavailableBar extends StatelessWidget {
  const _UnavailableBar({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              maxLines: 1,
              style: RestaurantMenuLayout.buttonLabelStyle(
                theme.textTheme,
              ).copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}
