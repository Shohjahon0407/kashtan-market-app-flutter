import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/store_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/meat_theme.dart';
import '../../../core/ui/theme/ofiyat_theme.dart';
import '../../../core/ui/theme/shashlik_theme.dart';
import '../../../core/ui/theme/xozmak_theme.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../auth/domain/auth_controller.dart';
import '../../cart/domain/cart_controller.dart';
import '../../orders/domain/order_realtime_controller.dart';
import '../../restaurant/presentation/widgets/ofiyat_navigation_decoration.dart';
import 'widgets/marketplace_store_icon.dart';

class StoreShell extends ConsumerWidget {
  const StoreShell({
    required this.storeType,
    required this.navigationShell,
    super.key,
  });

  final StoreType storeType;
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(
      authControllerProvider.select((auth) => auth.isAuthenticated),
    )) {
      // Faqat tirik ushlab turish — har WS pong'da shell + NavigationBar
      // qayta qurilmasin.
      ref.listen(orderRealtimeProvider, (_, _) {});
    }
    final l10n = AppLocalizations.of(context);
    final meat = storeType == StoreType.meat;
    final mangal = storeType == StoreType.shashlik;
    final isOfiyat = storeType == StoreType.restaurant;
    final household = storeType == StoreType.household;
    final selectedIconColor = meat
        ? MeatTheme.primary
        : mangal
        ? ShashlikTheme.primary
        : household
        ? XozmakTheme.primary
        : isOfiyat
        ? OfiyatTheme.primary
        : Theme.of(context).colorScheme.primary;
    // Faqat soni kuzatiladi: savatdagi har yozuv/loading holati shell va
    // NavigationBar'ni qayta qurmasin.
    final cartQuantity = ref.watch(
      cartControllerProvider(
        storeType,
      ).select((cart) => cart.value?.cart.items.length ?? 0),
    );
    // Restoranda sevimlilar yo'q: branch saqlangan (indekslar barqaror),
    // lekin pastki menyuda ko'rsatilmaydi.
    final tabs = isOfiyat
        ? const [StoreTab.catalog, StoreTab.cart, StoreTab.orders]
        : StoreTab.values;
    final current = tabs.indexOf(StoreTab.values[navigationShell.currentIndex]);
    Widget cartBadge({required bool selected}) => Badge(
      isLabelVisible: cartQuantity > 0,
      label: Text(cartQuantity > 99 ? '99+' : '$cartQuantity'),
      child: OfiyatNavIcon.basket(color: selected ? selectedIconColor : null),
    );
    final shell = BackNavigationGuard(
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          indicatorShape: const OfiyatNavIndicator(),
          selectedIndex: current < 0 ? 0 : current,
          onDestinationSelected: (index) async {
            final tab = tabs[index];
            final protected =
                tab == StoreTab.favorites || tab == StoreTab.orders;
            if (protected &&
                !await requireAuthentication(context, ref, reason: tab.name)) {
              return;
            }
            if (!context.mounted) return;
            goToStoreTab(context, storeType, tab);
          },
          destinations: [
            for (final tab in tabs)
              switch (tab) {
                StoreTab.catalog => NavigationDestination(
                  key: const ValueKey('store-nav-catalog'),
                  icon: isOfiyat
                      ? const OfiyatNavIcon.lagan()
                      : MarketplaceStoreIcon(storeType: storeType),
                  selectedIcon: isOfiyat
                      ? OfiyatNavIcon.lagan(color: selectedIconColor)
                      : MarketplaceStoreIcon(
                          storeType: storeType,
                          color: selectedIconColor,
                        ),
                  label: isOfiyat ? l10n.restaurantMenuTab : l10n.navProducts,
                ),
                StoreTab.favorites => NavigationDestination(
                  key: const ValueKey('store-nav-favorites'),
                  icon: const Icon(Icons.favorite_border),
                  selectedIcon: const Icon(Icons.favorite),
                  label: l10n.navFavorites,
                ),
                StoreTab.cart => NavigationDestination(
                  key: const ValueKey('store-nav-cart'),
                  icon: cartBadge(selected: false),
                  selectedIcon: cartBadge(selected: true),
                  label: l10n.navCart,
                ),
                StoreTab.orders => NavigationDestination(
                  key: const ValueKey('store-nav-orders'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  selectedIcon: Icon(
                    Icons.receipt_long,
                    color: selectedIconColor,
                  ),
                  label: l10n.navOrders,
                ),
              },
          ],
        ),
      ),
    );
    if (meat) return MeatTheme.wrap(context, shell);
    if (mangal) return ShashlikTheme.wrap(context, shell);
    if (isOfiyat) return OfiyatTheme.wrap(context, shell);
    return household ? XozmakTheme.wrap(context, shell) : shell;
  }
}
