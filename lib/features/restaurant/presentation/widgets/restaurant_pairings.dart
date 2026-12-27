import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/theme/ofiyat_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../cart/data/cart_models.dart';
import '../../../catalog/presentation/widgets/product_image.dart';
import '../../domain/dish_sizes.dart';
import '../../domain/restaurant_menu_providers.dart';
import '../restaurant_dish_sheet.dart';
import 'restaurant_add_button.dart';

class RestaurantPairings extends ConsumerWidget {
  const RestaurantPairings({super.key, required this.cart});
  final CartData cart;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref
        .watch(restaurantBrowseProvider)
        ?.pairings(cart.items.map((item) => item.product));
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: OfiyatTheme.soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, bottom: 8),
            child: Text(
              AppLocalizations.of(context).restaurantPair,
              style: theme.textTheme.titleMedium,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: items.map((dish) {
                void open() => showRestaurantDishSheet(context, dish);
                return Card(
                  key: ValueKey('restaurant-pair-${dish.id}'),
                  margin: const EdgeInsets.only(right: 8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: open,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox.square(
                              dimension: 84,
                              child: ProductImageView(
                                imageUrl: dish.imageUrl,
                                memCacheWidth: 240,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 144,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  dishLineName(dish),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  Uzs.format(dish.price),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: 48,
                                  child: RestaurantAddButton(
                                    dish: dish,
                                    onConfigure: open,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
