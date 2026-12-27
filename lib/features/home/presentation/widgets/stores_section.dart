import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../restaurant/domain/restaurant_browse.dart';
import '../../data/home_models.dart';
import '../home_palette.dart';
import 'home_store_surface.dart';
import 'ofiyat_dish_rotation.dart';
import 'store_grid.dart';

/// Bosh ekran va do'konlar ro'yxati bir xil katalogdan foydalanadi.
class StoresSection extends StatelessWidget {
  const StoresSection({
    super.key,
    required this.items,
    this.prioritizeOfiyat = false,
  });

  final List<StoreHubItem> items;
  final bool prioritizeOfiyat;

  @override
  Widget build(BuildContext context) {
    void openStore(StoreHubItem item) =>
        context.push(Routes.storeCatalog(item.storeTypeWire));

    final visibleItems = items.where((item) => item.isEnabled).toList();
    if (visibleItems.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).homeNoStores));
    }
    visibleItems.sort(_compareHomeStores);
    if (prioritizeOfiyat) {
      return _PrioritizedHomeStores(items: visibleItems, onStoreTap: openStore);
    }

    return StoreGrid(items: visibleItems, homeLayout: true, onTap: openStore);
  }

  static int _compareHomeStores(StoreHubItem left, StoreHubItem right) {
    final priority = _homeStorePriority(
      left.storeType,
    ).compareTo(_homeStorePriority(right.storeType));
    if (priority != 0) return priority;
    return left.sortOrder.compareTo(right.sortOrder);
  }

  static int _homeStorePriority(StoreType? storeType) => switch (storeType) {
    StoreType.household => 0,
    StoreType.grocery => 1,
    StoreType.shashlik => 2,
    StoreType.restaurant => 3,
    StoreType.meat => 4,
    null => 5,
  };
}

class _PrioritizedHomeStores extends StatelessWidget {
  const _PrioritizedHomeStores({required this.items, required this.onStoreTap});

  final List<StoreHubItem> items;
  final ValueChanged<StoreHubItem> onStoreTap;

  @override
  Widget build(BuildContext context) {
    final ofiyat = items
        .where((i) => i.storeType == StoreType.restaurant)
        .firstOrNull;
    final household = items
        .where((i) => i.storeType == StoreType.household)
        .firstOrNull;
    final marinade = items
        .where((i) => i.storeType == StoreType.shashlik)
        .firstOrNull;

    Widget card(StoreHubItem item, {bool tile = false}) => HomeStoreCard(
      key: ValueKey('home-store-${item.storeTypeWire}'),
      item: item,
      directory: true,
      tile: tile,
      onTap: () => onStoreTap(item),
    );

    return HomePhotoRotationSequence(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final pair =
              household != null &&
              marinade != null &&
              constraints.maxWidth >= 284 &&
              MediaQuery.textScalerOf(context).scale(16) <= 19;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              if (ofiyat != null) ...[
                _OfiyatHero(onOpenMenu: () => onStoreTap(ofiyat)),
                _MealShortcuts(width: constraints.maxWidth),
              ],
              if (pair)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      Expanded(child: card(household, tile: true)),
                      Expanded(child: card(marinade, tile: true)),
                    ],
                  ),
                ),
              for (final item in items)
                if (item.storeType != StoreType.restaurant &&
                    !(pair && (item == household || item == marinade)))
                  card(item),
            ],
          );
        },
      ),
    );
  }
}

/// Use stable menu paths, not CRM identifiers or a second menu request.
class _MealShortcuts extends StatelessWidget {
  const _MealShortcuts({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final shortcuts = [
      (RestaurantCategory.osh, l10n.restaurantCategoryOsh, 'choyxona-osh'),
      (RestaurantCategory.soup, l10n.restaurantCategorySoup, 'qaynatma-shorva'),
      (RestaurantCategory.grill, l10n.homePreparedGrill, 'qiyma-shashlik'),
    ];
    final narrow = width < 322;
    final large =
        width < 284 || MediaQuery.textScalerOf(context).scale(13) > 14;
    Widget shortcut(RestaurantCategory category, String label, String photo) {
      final button = Semantics(
        button: true,
        child: Material(
          color: const Color(0xFFF1F6FB),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('home-meal-${category.path}'),
            onTap: () => context.push(
              Routes.storeCategoryProducts(
                StoreType.restaurant.wire,
                category.path,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: narrow ? 1 : 4,
                  vertical: 5,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox.square(
                      dimension: narrow ? 24 : 31,
                      child: FutureBuilder<Uint8List>(
                        future: DefaultAssetBundle.of(context)
                            .loadStructuredBinaryData(
                              'assets/stores/ofiyat-home-$photo.svg',
                              Uint8List.sublistView,
                            ),
                        builder: (_, snapshot) {
                          const fallback = Icon(
                            Icons.restaurant_rounded,
                            size: 19,
                          );
                          final bytes = snapshot.data;
                          if (bytes == null) return fallback;
                          return SvgPicture.memory(
                            bytes,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => fallback,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: narrow ? 12 : 12.5,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                              letterSpacing: -.25,
                              color: const Color(0xFF073871),
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      return large
          ? button
          : Expanded(
              flex: category == RestaurantCategory.osh ? 9 : 11,
              child: button,
            );
    }

    return Flex(
      key: const ValueKey('home-meal-shortcuts'),
      direction: large ? Axis.vertical : Axis.horizontal,
      spacing: 6,
      crossAxisAlignment: large
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        for (final (category, label, photo) in shortcuts)
          shortcut(category, label, photo),
      ],
    );
  }
}

class _OfiyatHero extends StatelessWidget {
  const _OfiyatHero({required this.onOpenMenu});

  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return HomeStoreSurface(
      key: const ValueKey('home-ofiyat-hero'),
      color: const Color(0xFF073871),
      onTap: onOpenMenu,
      background: Image.asset(
        key: const ValueKey('home-ofiyat-atlas'),
        'assets/stores/ofiyat-home-atlas-v2.webp',
        fit: BoxFit.cover,
        alignment: Alignment.topLeft,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final stacked =
              width < 278 || MediaQuery.textScalerOf(context).scale(16) >= 22;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const _OfiyatWordmark(),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l10n.homeOfiyatTitle,
                      style: text.titleSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: width < 320 ? 12.5 : 14,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                l10n.homePreparedMeals,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: (width * .065).clamp(20.0, 28.0),
                  letterSpacing: -.6,
                  height: 1.12,
                  color: Colors.white,
                ),
              ),
            ],
          );
          final action = Container(
            key: const ValueKey('home-ofiyat-order'),
            constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
            padding: EdgeInsets.symmetric(
              horizontal: width < 320 ? 7 : 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: HomePalette.accent,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Colors.white, width: 1.4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    l10n.homeOfiyatOrderAction,
                    textAlign: TextAlign.center,
                    style: text.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: width < 320 ? 13 : 14,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ],
            ),
          );
          final photo = SizedBox.square(
            key: const ValueKey('home-ofiyat-photo'),
            dimension: (width * (stacked ? .53 : .415)).clamp(108.0, 194.0),
            child: const OfiyatDishRotation(),
          );
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: const [
                  Color(0xFF062D68),
                  Color(0xDF073871),
                  Color(0x10073871),
                ],
                stops: [0, stacked ? .64 : .4, 1],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(width < 320 ? 12 : 16, 10, 8, 10),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        copy,
                        const SizedBox(height: 10),
                        Center(child: photo),
                        const SizedBox(height: 10),
                        Center(child: action),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              copy,
                              const SizedBox(height: 14),
                              action,
                            ],
                          ),
                        ),
                        photo,
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _OfiyatWordmark extends StatelessWidget {
  const _OfiyatWordmark();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      key: const ValueKey('home-ofiyat-wordmark'),
      width: 41,
      height: 41,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66052751),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Ofiyat',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: HomePalette.deepGreen,
                fontFamily: 'serif',
                fontSize: 15,
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Milliy Taomlari',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                color: HomePalette.deepGreen,
                fontFamily: 'serif',
                fontSize: 6,
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class HomeErrorView extends StatelessWidget {
  const HomeErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        children: [
          Icon(Icons.cloud_off_outlined, color: colors.outline),
          const SizedBox(height: AppSpacing.sm),
          Text(message, textAlign: TextAlign.center),
          TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
        ],
      ),
    );
  }
}
