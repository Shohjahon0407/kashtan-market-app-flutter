import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Bosh sahifa fonidagi xira naqsh. Boshqa ekranlar naqshsiz — mazmunga
/// xalaqit bermasin (minimalizm, 2026-12).
class OrnamentCanvas extends StatelessWidget {
  const OrnamentCanvas({
    required this.child,
    this.color = Colors.white,
    super.key,
  });

  static const assetPath = 'assets/stores/ofiyat-ornament.svg';

  /// Naqsh chiziqlari yumshoq dog‘ bo‘lib ko‘rinadi, matn bilan raqobatlashmaydi.
  static const blurSigma = 3.0;
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color,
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
                          // Statik qatlam: Skia filtrlangan natijani
                          // keshlaydi, scroll paytida qayta hisoblanmaydi.
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: blurSigma,
                              sigmaY: blurSigma,
                            ),
                            child: SvgPicture.asset(assetPath),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        // Ink reactions and ListTile colors stay in front of the ornament.
        Material(type: MaterialType.transparency, child: child),
      ],
    ),
  );
}
