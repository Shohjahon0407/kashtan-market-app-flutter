import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../generated/l10n/app_localizations.dart';
import '../theme/meat_theme.dart';
import 'ornament_canvas.dart';

/// The marketplace ornament stays still while its green highlight travels
/// around the pattern. The SVG is shared with the background, not redrawn.
class OrnamentLoading extends StatefulWidget {
  const OrnamentLoading({
    this.compact = false,
    this.decorative = false,
    super.key,
  });

  const OrnamentLoading.image({super.key}) : compact = true, decorative = true;

  final bool compact;

  /// Image placeholders should not add a status to every product card.
  final bool decorative;

  @override
  State<OrnamentLoading> createState() => _OrnamentLoadingState();
}

class _OrnamentLoadingState extends State<OrnamentLoading>
    with SingleTickerProviderStateMixin {
  static const _showDelay = Duration(milliseconds: 140);
  static const _slowDelay = Duration(seconds: 5);
  AnimationController? _sweep;
  Timer? _showTimer;
  Timer? _slowTimer;
  bool _visible = false;
  bool _slow = false;
  bool _reduceMotion = false;

  bool get _isPage => !widget.compact && !widget.decorative;

  @override
  void initState() {
    super.initState();
    _startPresentation();
  }

  void _startPresentation() {
    _showTimer?.cancel();
    _slowTimer?.cancel();
    _slow = false;
    _visible = !_isPage;
    if (!_isPage) return;
    _showTimer = Timer(_showDelay, () {
      setState(() => _visible = true);
      _play();
    });
    _slowTimer = Timer(_slowDelay, () => setState(() => _slow = true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _sweep?.stop();
    } else {
      _play();
    }
  }

  @override
  void didUpdateWidget(OrnamentLoading oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.decorative != widget.decorative ||
        oldWidget.compact != widget.compact) {
      _sweep?.reset();
      _startPresentation();
      _play();
    }
  }

  void _play() {
    // One sweep, then rest. No ongoing raster work just to indicate a wait.
    if (!_visible || _reduceMotion) return;
    final sweep = _sweep ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    if (!sweep.isAnimating && !sweep.isCompleted) {
      sweep.forward();
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _slowTimer?.cancel();
    _sweep?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Short requests can finish without ever flashing a loading indicator.
    if (!_visible) return const SizedBox.shrink();
    final meat = Theme.of(context).colorScheme.primary == MeatTheme.primary;
    final base = meat ? MeatTheme.soft : const Color(0xFFC6D7E7);
    final highlight = meat ? MeatTheme.primary : const Color(0xFF16795E);
    final sweep = _sweep;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final label = _slow
        ? l10n?.commonLoadingSlow ?? 'This is taking a little longer…'
        : l10n?.commonLoading ?? 'Loading…';
    final glyph = SvgPicture.asset(
      OrnamentCanvas.assetPath,
      excludeFromSemantics: true,
    );
    Widget staticGlyph(Widget child) => ColorFiltered(
      colorFilter: ColorFilter.mode(highlight, BlendMode.srcIn),
      child: child,
    );

    final content = Center(
      child: Padding(
        padding: EdgeInsets.all(widget.compact ? 4 : 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: widget.compact ? 42 : 138,
                child: RepaintBoundary(
                  child: _reduceMotion || sweep == null
                      ? staticGlyph(glyph)
                      : AnimatedBuilder(
                          animation: sweep,
                          child: glyph,
                          builder: (context, child) => sweep.isCompleted
                              ? staticGlyph(child!)
                              : ShaderMask(
                                  blendMode: BlendMode.srcIn,
                                  shaderCallback: (bounds) => SweepGradient(
                                    colors: [base, base, highlight, base, base],
                                    stops: const [0, 0.30, 0.54, 0.74, 1],
                                    transform: GradientRotation(
                                      sweep.value * 2 * math.pi,
                                    ),
                                  ).createShader(bounds),
                                  child: child,
                                ),
                        ),
                ),
              ),
              if (!widget.compact && !widget.decorative) ...[
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 264),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (widget.decorative) return ExcludeSemantics(child: content);
    return Semantics(
      container: true,
      liveRegion: !widget.compact,
      label: label,
      child: ExcludeSemantics(child: content),
    );
  }
}

class OrnamentLoadingSliver extends StatelessWidget {
  const OrnamentLoadingSliver({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) => compact
      ? const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: OrnamentLoading(compact: true),
          ),
        )
      : const SliverFillRemaining(
          hasScrollBody: false,
          child: OrnamentLoading(),
        );
}
