import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../store_scope/store_type.dart';
import '../theme/app_dimens.dart';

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
  Widget build(BuildContext context) => ColoredBox(
    color: canvas,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final diameter = math.min(
                      480.0,
                      math.min(
                        constraints.maxWidth * 1.12,
                        constraints.maxHeight * .82,
                      ),
                    );
                    if (diameter <= 0) return const SizedBox.shrink();
                    return Stack(
                      children: [
                        Positioned(
                          top: constraints.maxHeight - diameter * .82,
                          right: -diameter * .43,
                          width: diameter,
                          height: diameter,
                          child: SvgPicture.asset(ornamentAsset),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        CardTheme(
          data: CardTheme.of(context).copyWith(
            color: Colors.white,
            surfaceTintColor: Colors.transparent,
            elevation: cardElevation,
            shadowColor: cardShadow,
            shape: cardShape(AppRadius.lg),
          ),
          // Keep ink reactions and ListTile colors in front of the canvas.
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ],
    ),
  );
}
