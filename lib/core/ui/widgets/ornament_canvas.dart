import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// An inert, viewport-relative ornament underneath the interactive content.
class OrnamentCanvas extends StatelessWidget {
  const OrnamentCanvas({
    required this.asset,
    required this.child,
    this.opacity = 1,
    super.key,
  });

  final String asset;
  final Widget child;
  final double opacity;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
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
                    final ornament = SvgPicture.asset(asset);
                    return Stack(
                      children: [
                        Positioned(
                          top: constraints.maxHeight - diameter * .82,
                          right: -diameter * .43,
                          width: diameter,
                          height: diameter,
                          child: opacity == 1
                              ? ornament
                              : Opacity(opacity: opacity, child: ornament),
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
