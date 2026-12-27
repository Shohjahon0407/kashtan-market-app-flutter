import 'package:flutter/material.dart';

import '../../store_scope/store_type.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import 'ofiyat_background.dart';
import 'ornament_canvas.dart';

abstract final class MarketplaceSurface {
  static const canvas = Colors.white;
  static const browseTint = Color(0xBFFFFFFF);
  // Soyasiz, ingichka chegarali kartochkalar (minimalizm).
  static const elevation = 0.0;
  static const shadow = Color(0x220F172A);
  static const outline = AppColors.lightBorder;

  static RoundedRectangleBorder cardShape([double radius = AppRadius.md]) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: outline),
      );
}

/// Only decorates the screen body: maps, sticky actions and external
/// payment pages keep their own surfaces.
///
/// [ornament] — xira naqsh faqat bosh sahifada; qolgan ekranlar toza fon.
class MarketplaceBackground extends StatelessWidget {
  const MarketplaceBackground({
    this.storeType,
    this.canvasColor = MarketplaceSurface.canvas,
    this.ornament = false,
    required this.child,
    super.key,
  });

  final StoreType? storeType;
  final Color canvasColor;
  final bool ornament;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (storeType == StoreType.restaurant) {
      return OfiyatBackground(child: child);
    }
    final body = CardTheme(
      data: CardTheme.of(context).copyWith(
        color: MarketplaceSurface.canvas,
        surfaceTintColor: Colors.transparent,
        elevation: MarketplaceSurface.elevation,
        shadowColor: MarketplaceSurface.shadow,
        shape: MarketplaceSurface.cardShape(),
      ),
      child: child,
    );
    if (ornament) return OrnamentCanvas(color: canvasColor, child: body);
    return ColoredBox(
      color: canvasColor,
      // Ink reaksiyalari va ListTile ranglari fon ustida qoladi.
      child: Material(type: MaterialType.transparency, child: body),
    );
  }
}

extension MarketplaceScreenBody on Widget {
  Widget withMarketplaceBackground({
    StoreType? storeType,
    Color canvasColor = MarketplaceSurface.canvas,
    bool ornament = false,
  }) => MarketplaceBackground(
    storeType: storeType,
    canvasColor: canvasColor,
    ornament: ornament,
    child: this,
  );
}
