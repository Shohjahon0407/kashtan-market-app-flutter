import 'package:flutter/material.dart';

import '../../../core/store_scope/store_type.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/presentation/single_page_cart.dart';
import 'widgets/restaurant_cart_line.dart';
import 'widgets/restaurant_pairings.dart';

class RestaurantCartScreen extends StatelessWidget {
  const RestaurantCartScreen({this.initialFocus, super.key});
  final String? initialFocus;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SinglePageCart(
      storeType: StoreType.restaurant,
      initialFocus: initialFocus,
      heading: l.restaurantCartDishes,
      countLabel: (cart) => l.cartItemsCount(cart.totalQuantity),
      lineBuilder: (item, enabled) =>
          RestaurantCartLine(item: item, enabled: enabled),
      suggestionsBuilder: (cart) => RestaurantPairings(cart: cart),
    );
  }
}
