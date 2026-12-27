import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/theme/ofiyat_theme.dart';
import '../../../../core/ui/widgets/ofiyat_background.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../catalog/data/product_models.dart';
import '../../../catalog/presentation/widgets/product_image.dart';
import '../../domain/dish_sizes.dart';
import '../../domain/restaurant_menu_view.dart';
import 'restaurant_add_button.dart';
import 'restaurant_menu_layout.dart';

class RestaurantDishCard extends StatelessWidget {
  const RestaurantDishCard({
    required this.dish,
    required this.layout,
    required this.nameLines,
    required this.onOpen,
    this.exact = false,
    this.sectionId = 'dish',
    this.imageUrl,
    super.key,
  });

  final bool exact;
  final String sectionId;
  final String? imageUrl;
  final ProductSummary dish;
  final RestaurantMenuLayout layout;

  /// Nom uchun ajratilgan qatorlar (1 yoki 2).
  final int nameLines;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final available = canOrderDish(dish);
    final l10n = AppLocalizations.of(context);
    final sizes = dish.sizeGroup;
    final amount = menuPrice(dish, exact: exact);
    final formatted = Uzs.format(amount.price);
    final priceText = amount.from ? l10n.dishPriceFrom(formatted) : formatted;
    final title = SizedBox(
      height: layout.nameHeightFor(nameLines),
      child: Text(
        exact ? dishLineName(dish) : dishTitle(dish),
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
            priceText,
            key: ValueKey('restaurant-$sectionId-price-${dish.id}'),
            maxLines: 1,
            style: RestaurantMenuLayout.priceStyle(theme.textTheme).copyWith(
              color: available ? OfiyatTheme.ink : colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );

    final photo = imageUrl ?? dish.imageUrl;
    Widget image = (photo ?? '').isEmpty
        ? const ColoredBox(
            color: OfiyatTheme.soft,
            child: Icon(
              Icons.rice_bowl_outlined,
              size: 44,
              color: OfiyatTheme.pressed,
            ),
          )
        : ProductImageView(imageUrl: photo, memCacheWidth: 560, iconSize: 32);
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
      key: ValueKey('restaurant-$sectionId-${dish.id}'),
      color: RestaurantMenuLayout.cardFill,
      elevation: OfiyatBackground.cardElevation,
      shadowColor: OfiyatBackground.cardShadow,
      shape: OfiyatBackground.cardShape(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('restaurant-$sectionId-open-${dish.id}'),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: ValueKey('restaurant-$sectionId-image-${dish.id}'),
              height: layout.imageHeight,
              child: sizes == null
                  ? image
                  : Stack(
                      fit: StackFit.expand,
                      children: [
                        image,
                        PositionedDirectional(
                          top: AppSpacing.sm,
                          start: AppSpacing.sm,
                          child: _SizesBadge(
                            key: ValueKey(
                              'restaurant-$sectionId-sizes-${dish.id}',
                            ),
                            text: l10n.dishSizeCount(sizes.sizes.length),
                          ),
                        ),
                      ],
                    ),
            ),
            Ink(
              key: ValueKey('restaurant-$sectionId-caption-${dish.id}'),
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

/// Rasm ustidagi "3 o'lcham" belgisi (karta balandligiga ta'sir qilmaydi).
class _SizesBadge extends StatelessWidget {
  const _SizesBadge({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: OfiyatTheme.sun,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          text,
          maxLines: 1,
          style: theme.textTheme.labelMedium?.copyWith(
            color: OfiyatTheme.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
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
