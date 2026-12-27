import 'dart:ui' show SemanticsAction;

import 'package:beshkashtan_customer/core/routing/store_navigation.dart';
import 'package:beshkashtan_customer/core/store_scope/store_type.dart';
import 'package:beshkashtan_customer/core/ui/theme/app_theme.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:beshkashtan_customer/features/cart/data/cart_models.dart';
import 'package:beshkashtan_customer/features/cart/domain/cart_controller.dart';
import 'package:beshkashtan_customer/features/restaurant/presentation/widgets/ofiyat_navigation_decoration.dart';
import 'package:beshkashtan_customer/features/store/presentation/store_shell.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _Guest extends AuthController {
  @override
  AuthState build() => const AuthState.unauthenticated();
}

class _Cart extends CartController {
  _Cart(super.storeType);

  @override
  Future<CartState> build() async =>
      CartState(cart: CartData.empty(storeType.wire));

  void setBadgeCount(int count) => state = AsyncData(
    CartState(
      cart: CartData.fromJson({
        'store_type': storeType.wire,
        'total_quantity': count,
        'items': List.generate(count, (i) => {'id': '$i', 'quantity': 2}),
      }),
    ),
  );
}

void main() {
  testWidgets('Ofiyat icons, semantics and badge fit a 320dp navbar at 200%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const store = StoreType.restaurant;
    final router = GoRouter(
      initialLocation: storeTabLocation(store, StoreTab.catalog),
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) =>
              StoreShell(storeType: store, navigationShell: shell),
          branches: [
            for (final tab in StoreTab.values)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: storeTabLocation(store, tab),
                    builder: (_, _) => const SizedBox.expand(),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer(
      overrides: [
        authControllerProvider.overrideWith(_Guest.new),
        cartControllerProvider.overrideWith2(_Cart.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light(),
          locale: const Locale('uz'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final nav = find.byType(NavigationBar);
    Iterable<double> indicators() => tester
        .widgetList<NavigationIndicator>(find.byType(NavigationIndicator))
        .map((indicator) => indicator.animation.value);
    final catalog = find.byKey(const ValueKey('store-nav-catalog'));
    final cart = find.byKey(const ValueKey('store-nav-cart'));
    final orders = find.byKey(const ValueKey('store-nav-orders'));
    expect(
      tester.widget<NavigationBar>(nav).indicatorShape,
      isA<OfiyatNavIndicator>(),
    );
    expect(find.byType(OfiyatNavIcon), findsNWidgets(2));
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(indicators(), [1, 0, 0]);
    for (final tab in [catalog, cart, orders]) {
      expect(tester.getSize(tab).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(tab).height, greaterThanOrEqualTo(48));
    }
    final l10n = AppLocalizations.of(tester.element(nav));
    for (final label in [
      l10n.restaurantMenuTab,
      l10n.navCart,
      l10n.navOrders,
    ]) {
      expect(
        tester.semantics.simulatedAccessibilityTraversal().any((node) {
          final data = node.getSemanticsData();
          return data.label.contains(label) &&
              data.hasAction(SemanticsAction.tap);
        }),
        isTrue,
        reason: label,
      );
    }

    final badge = find.descendant(of: cart, matching: find.byType(Badge));
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    final controller =
        container.read(cartControllerProvider(store).notifier) as _Cart;
    controller.setBadgeCount(4);
    await tester.pumpAndSettle();
    expect(find.descendant(of: cart, matching: find.text('4')), findsOneWidget);

    await tester.tap(cart);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationBar>(nav).selectedIndex, 1);
    expect(indicators(), [0, 1, 0]);
    controller.setBadgeCount(101);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: cart, matching: find.text('99+')),
      findsOneWidget,
    );
    controller.setBadgeCount(0);
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
    expect(tester.takeException(), isNull);
  });
}
