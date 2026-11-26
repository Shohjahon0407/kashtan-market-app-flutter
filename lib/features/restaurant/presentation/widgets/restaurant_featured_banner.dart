import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/widgets/auto_advance_pager.dart';
import '../../../catalog/data/product_models.dart';
import '../../../catalog/presentation/widgets/product_image.dart';
import '../../domain/restaurant_menu.dart';
import 'restaurant_add_button.dart';
import 'restaurant_menu_layout.dart';

/// Menyu tepasidagi "Top taomlar" banneri: admin tanlagan taomlar bittadan,
/// har biri 2,5 soniya ko'rinadi. Bitta taom bo'lsa aylanmaydi.
///
/// Balandligi `RestaurantMenuLayout.bannerExtent(count)` ga teng — menyu
/// bo'limlari offsetlari shunga tayanadi.
class RestaurantFeaturedBanner extends StatelessWidget {
  const RestaurantFeaturedBanner({
    required this.featured,
    required this.layout,
    required this.onOpen,
    super.key,
  });

  final List<RestaurantFeaturedDish> featured;
  final RestaurantMenuLayout layout;
  final ValueChanged<ProductSummary> onOpen;

  @override
  Widget build(BuildContext context) {
    if (featured.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      key: const ValueKey('restaurant-featured-banner'),
      height: layout.bannerExtent(featured.length),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          RestaurantMenuLayout.horizontalPadding,
          RestaurantMenuLayout.bannerTop,
          RestaurantMenuLayout.horizontalPadding,
          RestaurantMenuLayout.bannerBottom,
        ),
        child: AutoAdvancePager(
          visibilityKey: const ValueKey('restaurant-featured-visibility'),
          pageViewKey: const ValueKey('restaurant-featured-pages'),
          indicatorKeyPrefix: 'restaurant-featured-indicator',
          indicatorPadding: const EdgeInsets.only(
            top: RestaurantMenuLayout.bannerIndicatorTop,
          ),
          interval: RestaurantMenuLayout.bannerInterval,
          height: layout.bannerCardHeight,
          itemCount: featured.length,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: _FeaturedCard(
              item: featured[index],
              layout: layout,
              onOpen: () => onOpen(featured[index].dish),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({
    required this.item,
    required this.layout,
    required this.onOpen,
  });

  final RestaurantFeaturedDish item;
  final RestaurantMenuLayout layout;
  final VoidCallback onOpen;

  /// Standart fon — iliq och rang: yashil tugma va to'q matn yaxshi ko'rinadi.
  static const _background = Color(0xFFFFF3E0);
  static const _foreground = Color(0xFF1F2933);

  @override
  Widget build(BuildContext context) {
    final dish = item.dish;
    final background = item.backgroundColor ?? _background;
    final foreground = item.textColor ?? _foreground;
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: ValueKey('restaurant-featured-${dish.id}'),
      color: background,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('restaurant-featured-open-${dish.id}'),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(RestaurantMenuLayout.bannerPadding),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Rasm kvadrat (karta kengligining 45% igacha), lekin narx
              // hech qachon kesilmasin: tor ekran yoki katta shriftda rasm
              // kichrayadi (eng kamida 28%).
              const gap = 12.0;
              final price = _textWidth(
                context,
                Uzs.format(dish.price),
                RestaurantMenuLayout.bannerPriceStyle,
              );
              final photo = math.max(
                constraints.maxWidth * .28,
                math.min(
                  math.min(constraints.maxHeight, constraints.maxWidth * .45),
                  constraints.maxWidth - gap - price,
                ),
              );
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.badge.isNotEmpty) ...[
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical:
                                    RestaurantMenuLayout.bannerBadgePadding,
                              ),
                              child: Text(
                                item.badge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: RestaurantMenuLayout.bannerBadgeStyle
                                    .copyWith(color: colors.onPrimary),
                              ),
                            ),
                          ),
                          const SizedBox(
                            height: RestaurantMenuLayout.bannerGap,
                          ),
                        ],
                        Text(
                          dish.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: RestaurantMenuLayout.bannerNameStyle.copyWith(
                            color: foreground,
                          ),
                        ),
                        const SizedBox(height: RestaurantMenuLayout.bannerGap),
                        // Oxirgi chora (juda tor ekran): kesilmasdan kichrayadi.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            Uzs.format(dish.price),
                            key: ValueKey(
                              'restaurant-featured-price-${dish.id}',
                            ),
                            maxLines: 1,
                            softWrap: false,
                            style: RestaurantMenuLayout.bannerPriceStyle
                                .copyWith(
                                  color: item.textColor ?? colors.primary,
                                ),
                          ),
                        ),
                        const SizedBox(height: RestaurantMenuLayout.bannerGap),
                        SizedBox(
                          height: layout.controlHeight,
                          width: double.infinity,
                          child: RestaurantAddButton(
                            dish: dish,
                            onConfigure: onOpen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: gap),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox.square(
                      dimension: photo,
                      child: ProductImageView(
                        imageUrl: item.imageUrl,
                        iconSize: 36,
                        memCacheWidth: 600,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

double _textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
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
