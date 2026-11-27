import 'package:flutter/material.dart';

import '../../store_scope/store_type.dart';
import '../theme/app_dimens.dart';
import 'ornament_canvas.dart';

/// The Ofiyat canvas. The ornament is fixed to the viewport, not the content.
class OfiyatBackground extends StatelessWidget {
  const OfiyatBackground({required this.child, super.key});

  static const canvas = Colors.white;
  static const ornamentAsset = 'assets/stores/ofiyat-ornament.svg';
  static const cardElevation = 2.0;
  static const cardShadow = Color(0x220F172A);
  static const cardOutline = Color(0xFFF0F1F3);

  static RoundedRectangleBorder cardShape(double radius) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: const BorderSide(color: cardOutline),
      );

  final Widget child;

  static Widget forStore(StoreType? store, {required Widget child}) =>
      store == StoreType.restaurant ? OfiyatBackground(child: child) : child;

  /// Null preserves the shared screen's current theme for other stores.
  static Color? colorFor(StoreType? store) =>
      store == StoreType.restaurant ? canvas : null;

  @override
  Widget build(BuildContext context) => OrnamentCanvas(
    asset: ornamentAsset,
    child: CardTheme(
      data: CardTheme.of(context).copyWith(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: cardElevation,
        shadowColor: cardShadow,
        shape: cardShape(AppRadius.lg),
      ),
      child: child,
    ),
  );
}
