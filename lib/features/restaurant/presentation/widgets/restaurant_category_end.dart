import 'package:flutter/material.dart';

import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../generated/l10n/app_localizations.dart';

/// Offers the menu overview after an intentional pull from the end of a list.
class RestaurantCategoryEnd extends StatefulWidget {
  const RestaurantCategoryEnd({
    required this.onOpenMenu,
    required this.child,
    super.key,
  });

  final VoidCallback onOpenMenu;
  final Widget child;

  /// Keep the boundary fixed while the footer shows the pull progress.
  static const physics = AlwaysScrollableScrollPhysics(
    parent: ClampingScrollPhysics(),
  );

  @override
  State<RestaurantCategoryEnd> createState() => _RestaurantCategoryEndState();
}

class _RestaurantCategoryEndState extends State<RestaurantCategoryEnd> {
  static const _pullThreshold = 72.0;
  static const _edgeTolerance = 1.0;
  final _progress = ValueNotifier<double>(0);
  final _visible = ValueNotifier<bool>(false);
  bool _eligible = false;
  bool _navigating = false;
  int _gesture = 0;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _gesture++;
      _eligible =
          notification.dragDetails != null &&
          notification.metrics.extentAfter <= _edgeTolerance;
      _progress.value = 0;
    } else if ((notification is ScrollUpdateNotification &&
            notification.metrics.extentAfter > _edgeTolerance) ||
        (notification is OverscrollNotification &&
            notification.dragDetails != null &&
            notification.overscroll < 0)) {
      _cancelPull();
    } else if (notification is OverscrollNotification &&
        _eligible &&
        notification.dragDetails != null &&
        notification.overscroll > 0) {
      _recordPull(notification.overscroll);
    } else if (notification is ScrollEndNotification) {
      _finishPull(atEnd: notification.metrics.extentAfter <= _edgeTolerance);
    }
    // Keep pull-to-refresh and the normal scroll listeners working.
    return false;
  }

  void _recordPull(double distance) {
    _visible.value = true;
    _progress.value = (_progress.value + distance / _pullThreshold).clamp(
      0.0,
      1.0,
    );
  }

  void _finishPull({required bool atEnd}) {
    final shouldOpen = atEnd && _eligible && _progress.value >= 1;
    _eligible = false;
    _progress.value = 0;
    if (shouldOpen) {
      final gesture = _gesture;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && gesture == _gesture) _openMenu();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  void _cancelPull() {
    _gesture++;
    _eligible = false;
    _progress.value = 0;
    _visible.value = false;
  }

  void _openMenu() {
    if (_navigating || ModalRoute.of(context)?.isCurrent == false) return;
    _navigating = true;
    widget.onOpenMenu();
  }

  @override
  void dispose() {
    _progress.dispose();
    _visible.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerCancel: (_) => _cancelPull(),
    child: NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ValueListenableBuilder<bool>(
              valueListenable: _visible,
              child: GestureDetector(
                // A follow-up swipe may start on the revealed footer itself.
                excludeFromSemantics: true,
                onVerticalDragStart: (_) {
                  _gesture++;
                  _eligible = true;
                  _progress.value = 0;
                },
                onVerticalDragUpdate: (details) {
                  if (!_eligible) return;
                  if (details.delta.dy < 0) {
                    _recordPull(-details.delta.dy);
                  } else if (details.delta.dy > 0) {
                    _cancelPull();
                  }
                },
                onVerticalDragEnd: (_) => _finishPull(atEnd: true),
                onVerticalDragCancel: _cancelPull,
                child: _CategoryEndFooter(
                  progress: _progress,
                  onTap: _openMenu,
                ),
              ),
              builder: (context, visible, footer) => IgnorePointer(
                ignoring: !visible,
                child: ExcludeSemantics(
                  excluding: !visible,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, .25),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: visible ? footer : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _CategoryEndFooter extends StatelessWidget {
  const _CategoryEndFooter({required this.progress, required this.onTap});

  final ValueNotifier<double> progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('restaurant-pull-to-categories'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: ValueListenableBuilder<double>(
                    valueListenable: progress,
                    builder: (context, value, _) => SizedBox.square(
                      dimension: 48,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            key: const ValueKey('restaurant-pull-progress'),
                            value: value,
                            color: colors.primary,
                            backgroundColor: colors.primary.withValues(
                              alpha: .16,
                            ),
                            strokeWidth: 3,
                          ),
                          Center(
                            child: Transform.translate(
                              offset: Offset(
                                0,
                                MediaQuery.disableAnimationsOf(context)
                                    ? 0
                                    : -4 * value,
                              ),
                              child: Icon(
                                value >= 1 ? Icons.check : Icons.arrow_upward,
                                color: colors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.restaurantCategories,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.restaurantPullForCategories,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
