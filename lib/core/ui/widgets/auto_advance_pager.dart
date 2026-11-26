import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../routing/routes.dart';

/// O'zi aylanadigan karusel (banner): har [interval] da keyingi sahifa.
///
/// Aylanish faqat foydalanuvchi uni haqiqatan ko'rib turganda ishlaydi —
/// to'xtaydi, agar:
/// - karusel ekranda 15% dan kam ko'rinsa ([VisibilityDetector]);
/// - ilova fonda bo'lsa;
/// - ustidan boshqa sahifa yoki oyna ochilgan bo'lsa (`appRouteObserver` va
///   `ModalRoute.isCurrent` — masalan taom oynasi);
/// - foydalanuvchi o'zi surayotgan bo'lsa;
/// - sahifa 2 tadan kam bo'lsa yoki tizimda animatsiyalar o'chirilgan bo'lsa.
class AutoAdvancePager extends StatefulWidget {
  const AutoAdvancePager({
    required this.itemCount,
    required this.itemBuilder,
    required this.height,
    required this.visibilityKey,
    this.pageViewKey,
    this.indicatorKeyPrefix = 'pager-indicator',
    this.interval = const Duration(milliseconds: 2500),
    this.indicatorPadding = const EdgeInsets.only(top: 12, bottom: 8),
    this.onPageChanged,
    this.onLastPageTick,
    this.footer,
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Sahifalar balandligi (indikatorlarsiz).
  final double height;
  final Key visibilityKey;
  final Key? pageViewKey;

  /// Indikator nuqtalari kaliti: `'$indicatorKeyPrefix-$index'`.
  final String indicatorKeyPrefix;
  final Duration interval;
  final EdgeInsetsGeometry indicatorPadding;
  final ValueChanged<int>? onPageChanged;

  /// Oxirgi sahifada taymer ishlaganda chaqiriladi. `true` qaytarsa boshiga
  /// qaytilmaydi (masalan, keyingi sahifalar yuklanmoqda).
  final bool Function()? onLastPageTick;

  /// Indikatorlar ostidagi qo'shimcha widget (masalan "Qayta urinish").
  final Widget? footer;

  @override
  State<AutoAdvancePager> createState() => _AutoAdvancePagerState();
}

class _AutoAdvancePagerState extends State<AutoAdvancePager>
    with WidgetsBindingObserver, RouteAware {
  final _pages = PageController();
  Timer? _timer;
  ModalRoute<dynamic>? _route;
  bool _visible = false,
      _foreground = true,
      _covered = false,
      _dragging = false;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_route != route) {
      appRouteObserver.unsubscribe(this);
      _route = route;
      if (route != null) appRouteObserver.subscribe(this, route);
    }
    _sync();
  }

  @override
  void didUpdateWidget(covariant AutoAdvancePager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= widget.itemCount && widget.itemCount > 0) {
      _index = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) _pages.jumpToPage(0);
      });
    }
    _sync();
  }

  @override
  void didPushNext() {
    _covered = true;
    _sync();
  }

  @override
  void didPopNext() {
    _covered = false;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    _timer?.cancel();
    _timer = null;
    if (!mounted ||
        !_visible ||
        !_foreground ||
        _covered ||
        _dragging ||
        widget.itemCount < 2 ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _timer = Timer.periodic(widget.interval, (_) {
      if (!_pages.hasClients || !(ModalRoute.of(context)?.isCurrent ?? true)) {
        return;
      }
      if (_index == widget.itemCount - 1 &&
          (widget.onLastPageTick?.call() ?? false)) {
        return;
      }
      _go((_index + 1) % widget.itemCount);
    });
  }

  void _go(int page) {
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      unawaited(
        _pages.animateToPage(
          page,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubic,
        ),
      );
    }
  }

  Widget _indicators(BuildContext context) {
    // Ko'p sahifada ham ixcham: eng ko'pi 7 ta nuqta.
    final total = widget.itemCount;
    final count = math.min(7, total);
    final start = (_index - count ~/ 2).clamp(0, total - count);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: MaterialLocalizations.of(
        context,
      ).tabLabel(tabIndex: _index + 1, tabCount: total),
      child: Padding(
        padding: widget.indicatorPadding,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(count, (offset) {
            final index = start + offset;
            final active = index == _index;
            final edge =
                (offset == 0 && start > 0) ||
                (offset == count - 1 && index < total - 1);
            return AnimatedContainer(
              key: ValueKey('${widget.indicatorKeyPrefix}-$index'),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 20 : (edge ? 4 : 6),
              height: 6,
              decoration: BoxDecoration(
                color: active
                    ? colors.primary
                    : colors.onSurface.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(10),
              ),
            );
          }),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    appRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();
    final footer = widget.footer;
    return VisibilityDetector(
      key: widget.visibilityKey,
      onVisibilityChanged: (info) {
        final visible = info.visibleFraction > .15;
        if (_visible != visible) {
          _visible = visible;
          _sync();
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: widget.height,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification is ScrollStartNotification &&
                    notification.dragDetails != null) {
                  _dragging = true;
                  _sync();
                }
                if (notification is ScrollEndNotification) {
                  _dragging = false;
                  _sync();
                }
                return false;
              },
              child: PageView.builder(
                key: widget.pageViewKey,
                controller: _pages,
                itemCount: widget.itemCount,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  _sync();
                  widget.onPageChanged?.call(index);
                },
                itemBuilder: widget.itemBuilder,
              ),
            ),
          ),
          if (widget.itemCount > 1) _indicators(context),
          ?footer,
        ],
      ),
    );
  }
}
