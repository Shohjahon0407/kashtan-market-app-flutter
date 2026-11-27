import 'package:flutter/material.dart';

import '../../store_scope/store_type.dart';
import '../theme/app_dimens.dart';
import 'ofiyat_background.dart';
import 'ornament_canvas.dart';

abstract final class MarketplaceSurface {
  static const canvas = Colors.white;
  static const browseTint = Color(0xBFFFFFFF);
  static const elevation = 2.0;
  static const shadow = Color(0x220F172A);
  static const outline = Color(0xFFF0F1F3);

  static RoundedRectangleBorder cardShape([double radius = AppRadius.md]) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: outline),
      );
}

/// Only decorates the screen body: maps, sticky actions and external
/// payment pages keep their own surfaces.
class MarketplaceBackground extends StatelessWidget {
  const MarketplaceBackground({
    this.storeType,
    this.quiet = false,
    required this.child,
    super.key,
  });

  final StoreType? storeType;
  final Widget child;
  final bool quiet;

  static String ornamentFor(StoreType? storeType) => switch (storeType) {
    StoreType.household => 'assets/stores/xozmak-girih.svg',
    StoreType.grocery => 'assets/stores/grocery-islimiy.svg',
    StoreType.shashlik => 'assets/stores/shashlik-ornament.svg',
    StoreType.meat => 'assets/stores/meat-ornament.svg',
    StoreType.restaurant => OfiyatBackground.ornamentAsset,
    null => 'assets/stores/besh-kashtan-ornament.svg',
  };

  @override
  Widget build(BuildContext context) {
    if (storeType == StoreType.restaurant) {
      return OfiyatBackground(child: child);
    }
    return OrnamentCanvas(
      asset: ornamentFor(storeType),
      opacity: quiet ? .55 : 1,
      child: CardTheme(
        data: CardTheme.of(context).copyWith(
          color: MarketplaceSurface.canvas,
          surfaceTintColor: Colors.transparent,
          elevation: MarketplaceSurface.elevation,
          shadowColor: MarketplaceSurface.shadow,
          shape: MarketplaceSurface.cardShape(),
        ),
        child: child,
      ),
    );
  }
}

extension MarketplaceScreenBody on Widget {
  Widget withMarketplaceBackground({
    StoreType? storeType,
    bool quiet = false,
  }) => MarketplaceBackground(storeType: storeType, quiet: quiet, child: this);
}
