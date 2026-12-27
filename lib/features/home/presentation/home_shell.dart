import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/auth_gate.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/routing/routes.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../cart/domain/main_cart_overview_provider.dart';
import '../../checkout/domain/checkout_controller.dart';
import '../../orders/domain/orders_controller.dart';
import '../../restaurant/presentation/widgets/ofiyat_navigation_decoration.dart';
import '../domain/home_controller.dart';
import '../domain/home_tab_controller.dart';
import 'home_palette.dart';

/// Branches are kept alive so cart, feed and profile keep their scroll position.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int? _publishedIndex;
  bool _showCartBadge = false;

  @override
  void initState() {
    super.initState();
    // Wait for the initial route and any auth/guest cart transition to settle.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _showCartBadge = true);
    });
  }

  void _publishTab(int index) {
    if (_publishedIndex == index) return;
    _publishedIndex = index;
    ref.read(homeTabProvider.notifier).set(HomeTab.values[index]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shell = widget.navigationShell;
    final index = shell.currentIndex;
    // Deep link / tizim "orqa" tugmasi orqali ham branch almashishi mumkin —
    // build paytida provider o'zgartirib bo'lmaydi, kadrdan keyin.
    if (_publishedIndex != index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _publishTab(shell.currentIndex);
      });
    }
    // Let the store directory finish first on a cold start.
    final ready = ref.watch(
      homeControllerProvider.select((h) => h.hasValue || h.hasError),
    );
    final lines = _showCartBadge && (ready || index == HomeTab.cart.index)
        ? ref.watch(homeCartLineCountProvider)
        : 0;
    final activeOrders = ref.watch(activeOrdersCountProvider);
    final pendingCheckout = ref.watch(pendingCheckoutProvider).value;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 400;
    final theme = Theme.of(context);
    return BackNavigationGuard(
      child: Theme(
        data: theme.copyWith(
          appBarTheme: theme.appBarTheme.copyWith(
            titleTextStyle: theme.textTheme.titleLarge?.copyWith(
              color: HomePalette.title,
              fontWeight: FontWeight.w800,
            ),
          ),
          navigationBarTheme: theme.navigationBarTheme.copyWith(
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 24,
                color: states.contains(WidgetState.selected)
                    ? HomePalette.deepGreen
                    : HomePalette.subtitle,
              ),
            ),
          ),
        ),
        child: Scaffold(
          body: Column(
            children: [
              if (pendingCheckout != null)
                SafeArea(
                  bottom: false,
                  child: MaterialBanner(
                    content: Text(l10n.checkoutResumePending),
                    actions: [
                      TextButton(
                        onPressed: () =>
                            context.push(Routes.checkout(pendingCheckout.wire)),
                        child: Text(l10n.commonContinue),
                      ),
                    ],
                  ),
                ),
              Expanded(child: shell),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: HomePalette.outline)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: NavigationBar(
                height: 66,
                labelPadding: const EdgeInsets.only(top: 4),
                labelTextStyle: WidgetStateProperty.resolveWith((states) {
                  final selected = states.contains(WidgetState.selected);
                  return TextStyle(
                    fontFamily: compact ? 'RobotoCondensed' : null,
                    fontSize: screenWidth < 350 ? 11 : 12,
                    letterSpacing: -.32,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? HomePalette.deepGreen
                        : HomePalette.subtitle,
                  );
                }),
                backgroundColor: HomePalette.card,
                indicatorColor: HomePalette.sage,
                indicatorShape: const OfiyatNavIndicator(),
                selectedIndex: index,
                onDestinationSelected: (target) async {
                  if ((target == HomeTab.orders.index ||
                          target == HomeTab.profile.index) &&
                      !await requireAuthentication(
                        context,
                        ref,
                        reason: HomeTab.values[target].name,
                      )) {
                    return;
                  }
                  if (!context.mounted) return;
                  _switchTo(target);
                },
                destinations: [
                  NavigationDestination(
                    key: const ValueKey('home-nav-home'),
                    icon: const Icon(Icons.home_outlined),
                    selectedIcon: const Icon(Icons.home),
                    label: l10n.navHome,
                  ),
                  NavigationDestination(
                    key: const ValueKey('home-nav-videos'),
                    icon: const Icon(Icons.play_circle_outline),
                    selectedIcon: const Icon(Icons.play_circle),
                    label: l10n.navVideos,
                  ),
                  NavigationDestination(
                    key: const ValueKey('home-nav-cart'),
                    icon: _CartIcon(count: lines, selected: false),
                    selectedIcon: _CartIcon(count: lines, selected: true),
                    label: l10n.navCart,
                  ),
                  NavigationDestination(
                    key: const ValueKey('home-nav-orders'),
                    icon: _OrdersIcon(count: activeOrders, selected: false),
                    selectedIcon: _OrdersIcon(
                      count: activeOrders,
                      selected: true,
                    ),
                    label: l10n.navOrders,
                  ),
                  NavigationDestination(
                    key: const ValueKey('home-nav-profile'),
                    icon: const Icon(Icons.person_outline_rounded),
                    selectedIcon: const Icon(Icons.person_rounded),
                    label: l10n.profileTitle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _switchTo(int target) {
    if (target != widget.navigationShell.currentIndex) {
      final back = AppBackCoordinator.of(GoRouter.of(context));
      if (target == HomeTab.home.index) {
        back.clear();
      } else {
        back.remember();
      }
    }
    // Video tab almashishi bilanoq to'xtaydi (branch bir kadr kechikishi mumkin).
    _publishTab(target);
    widget.navigationShell.goBranch(
      target,
      // Faol tabni qayta bosish — branch boshiga (StoreShell'dagi kabi).
      initialLocation: target == widget.navigationShell.currentIndex,
    );
  }
}

class _CartIcon extends StatelessWidget {
  const _CartIcon({required this.count, required this.selected});
  final int count;
  final bool selected;
  @override
  Widget build(BuildContext context) => Badge(
    key: ValueKey('home-nav-cart-badge-$count'),
    backgroundColor: HomePalette.alert,
    isLabelVisible: count > 0,
    label: Text(count > 99 ? '99+' : '$count'),
    child: Icon(
      selected ? Icons.shopping_bag_rounded : Icons.shopping_bag_outlined,
      color: HomePalette.deepGreen,
      size: 26,
    ),
  );
}

class _OrdersIcon extends StatelessWidget {
  const _OrdersIcon({required this.count, required this.selected});

  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) => Badge(
    key: ValueKey('home-nav-orders-badge-$count'),
    backgroundColor: HomePalette.alert,
    isLabelVisible: count > 0,
    label: Text(count > 99 ? '99+' : '$count'),
    child: Icon(selected ? Icons.receipt_long : Icons.receipt_long_outlined),
  );
}
