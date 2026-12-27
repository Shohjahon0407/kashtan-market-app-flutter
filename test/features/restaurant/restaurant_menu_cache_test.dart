import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/localization/uzbek_transliterator.dart';
import 'package:beshkashtan_customer/core/network/connectivity_controller.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/storage/account_scope.dart';
import 'package:beshkashtan_customer/features/catalog/domain/catalog_controller.dart';
import 'package:beshkashtan_customer/features/restaurant/domain/restaurant_menu_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/restaurant_fixtures.dart';

void main() {
  test(
    'reopening Ofiyat reuses a recent menu without another request',
    () async {
      final api = FakeRestaurantCatalogApi([
        restaurantDish('osh', 'Osh', category: null),
      ]);
      final container = ProviderContainer(
        overrides: [
          apiLangProvider.overrideWithValue('uz'),
          uzScriptProvider.overrideWithValue(UzScript.none),
          accountScopeProvider.overrideWithValue('guest'),
          connectivityRecoveryProvider.overrideWithValue(0),
          catalogApiProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);

      final first = container.listen(restaurantDishesProvider, (_, _) {});
      await container.read(restaurantDishesProvider.future);
      first.close();
      await container.pump();
      expect(container.exists(restaurantDishesProvider), isFalse);

      final reopened = container.listen(restaurantDishesProvider, (_, _) {});
      addTearDown(reopened.close);
      final dishes = await container.read(restaurantDishesProvider.future);
      expect(dishes.single.id, 'osh');
      expect(api.menuCalls, 1);
    },
  );
}
