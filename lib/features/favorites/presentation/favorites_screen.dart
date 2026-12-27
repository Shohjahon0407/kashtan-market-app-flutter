import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/failure_l10n.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/routing/back_navigation.dart';
import '../../../core/store_scope/store_type.dart';
import '../../../core/ui/theme/app_dimens.dart';
import '../../../core/ui/widgets/marketplace_background.dart';
import '../../../core/ui/widgets/ornament_loading.dart';
import '../../../generated/l10n/app_localizations.dart';
import '../../catalog/presentation/widgets/product_card.dart';
import '../../home/presentation/home_palette.dart';
import '../../recommendations/domain/interaction_tracker.dart';
import '../../store/presentation/widgets/store_state_views.dart';
import '../domain/favorites_controller.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({this.storeType, super.key});

  final StoreType? storeType;
  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  StoreType? selected;

  @override
  Widget build(BuildContext context) {
    final storeType = widget.storeType ?? selected;
    final l10n = AppLocalizations.of(context);
    final favorites = ref.watch(favoritesControllerProvider);
    final entries = favorites.value?.items ?? const [];
    final stores = entries
        .map((e) => e.product.storeType)
        .whereType<StoreType>()
        .toSet();
    final items = entries
        .where(
          (e) =>
              e.product.storeType != null &&
              (storeType == null || e.product.storeType == storeType),
        )
        .toList();
    return Scaffold(
      backgroundColor: MarketplaceSurface.canvas,
      appBar: AppBar(
        backgroundColor: MarketplaceSurface.canvas,
        leading: const AppBackButton(),
        title: Row(
          children: [
            Flexible(child: Text(l10n.favoritesTitle)),
            if (items.isNotEmpty) ...[
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: HomePalette.sage,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  child: Text(
                    '${items.length}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: HomePalette.deepGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        bottom:
            widget.storeType != null || (stores.length < 2 && selected == null)
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(52),
                child: SizedBox(
                  height: 52,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final store in <StoreType?>{
                        null,
                        ...stores,
                        ?selected,
                      })
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            backgroundColor: HomePalette.muted,
                            selectedColor: HomePalette.deepGreen,
                            labelStyle: TextStyle(
                              color: selected == store
                                  ? Colors.white
                                  : HomePalette.title,
                              fontWeight: FontWeight.w600,
                            ),
                            selected: selected == store,
                            onSelected: (_) => setState(() => selected = store),
                            label: Text(switch (store) {
                              null => l10n.commonAll,
                              StoreType.grocery => l10n.storeGrocery,
                              StoreType.meat => l10n.storeMeat,
                              StoreType.household => l10n.storeHousehold,
                              StoreType.shashlik => l10n.storeShashlik,
                              StoreType.restaurant => l10n.homeOfiyatTitle,
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(favoritesControllerProvider.notifier).refresh(),
        child: switch (favorites) {
          AsyncData() when items.isEmpty => StoreEmptyView(
            icon: Icons.favorite_border,
            title: l10n.favoritesEmpty,
          ),
          AsyncData() => LayoutBuilder(
            builder: (context, constraints) {
              // Har katak uchun butun ro'yxat qayta filtrlanmasin.

              return GridView.builder(
                key: PageStorageKey('favorites-${storeType?.wire}'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.screenH),
                gridDelegate: ProductCard.browsingGrid(
                  context,
                  width: constraints.maxWidth - 2 * AppSpacing.screenH,
                  spacing: AppSpacing.md,
                  hasStockLine: items.any(
                    (entry) => ProductStockLeftLine.shows(entry.product),
                  ),
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => ProductCard(
                  product: items[index].product,
                  storeType: items[index].product.storeType!,
                  browsingLayout: true,
                  track: ProductTrack(source: 'favorites', position: index),
                ),
              );
            },
          ),
          AsyncError(:final error) => StoreErrorView(
            message: error is ApiFailure
                ? error.localize(l10n)
                : l10n.errorUnknown,
            onRetry: () =>
                ref.read(favoritesControllerProvider.notifier).refresh(),
          ),
          _ => const CustomScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            slivers: [OrnamentLoadingSliver()],
          ),
        },
      ).withMarketplaceBackground(storeType: storeType),
    );
  }
}
