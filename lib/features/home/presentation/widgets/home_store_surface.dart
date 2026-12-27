import 'package:flutter/material.dart';

/// One press target for the artwork, copy and visual action.
class HomeStoreSurface extends StatefulWidget {
  const HomeStoreSurface({
    super.key,
    required this.color,
    required this.onTap,
    required this.child,
    this.background,
  });

  final Color color;
  final VoidCallback onTap;
  final Widget child;
  final Widget? background;

  @override
  State<HomeStoreSurface> createState() => _HomeStoreSurfaceState();
}

class _HomeStoreSurfaceState extends State<HomeStoreSurface> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: AnimatedScale(
          scale: !reduceMotion && _pressed ? .985 : 1,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          child: Material(
            color: widget.color,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                if (widget.background case final art?)
                  Positioned.fill(child: ExcludeSemantics(child: art)),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: widget.onTap,
                    onHighlightChanged: (pressed) =>
                        setState(() => _pressed = pressed),
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
