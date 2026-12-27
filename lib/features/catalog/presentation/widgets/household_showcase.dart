import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/theme/app_colors.dart';
import '../../../../core/ui/theme/xozmak_theme.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../../store/data/store_models.dart';
import 'household_category_landing.dart';
import 'product_image.dart';

/// Only show navigable offers. A banner tap must never add a bundle to cart.
class HouseholdShowcase extends StatelessWidget {
  const HouseholdShowcase({
    required this.landing,
    required this.onCategory,
    required this.onProduct,
    super.key,
  });

  final StoreLandingData landing;
  final ValueChanged<String> onCategory;
  final ValueChanged<String> onProduct;

  @override
  Widget build(BuildContext context) {
    final slides = <_Slide>[];
    final categories = buildHouseholdCategorySections(landing.categories);
    final ids = {
      for (final group in categories)
        for (final item in group.items) item.category.id,
    };
    for (final banner in landing.banners) {
      final product = banner.targetProductId;
      final category = banner.targetCategoryId;
      if (banner.title.trim().isEmpty ||
          banner.imageUrl == null ||
          (product == null && !ids.contains(category))) {
        continue;
      }
      slides.add((
        title: banner.title,
        photo: ProductImageView(imageUrl: banner.imageUrl),
        onTap: () =>
            product != null ? onProduct(product) : onCategory(category!),
      ));
    }
    if (slides.isEmpty) {
      // One photo-backed destination per department, without preview requests.
      for (final group in categories) {
        final item = group.items
            .where((item) => item.assetPath != null)
            .firstOrNull;
        if (item == null) continue;
        slides.add((
          title: item.category.name,
          photo: HouseholdCategoryImage(item: item, cacheWidth: 512),
          onTap: () => onCategory(item.category.id),
        ));
      }
    }
    if (slides.isEmpty) return const SizedBox.shrink();
    final count = math.min(XozmakTheme.showcaseColors.length, slides.length);
    return _ShowcasePager(
      key: ValueKey(count),
      slides: slides.take(count).toList(),
    );
  }
}

typedef _Slide = ({String title, Widget photo, VoidCallback onTap});

class _ShowcasePager extends StatefulWidget {
  const _ShowcasePager({super.key, required this.slides});

  final List<_Slide> slides;

  @override
  State<_ShowcasePager> createState() => _ShowcasePagerState();
}

class _ShowcasePagerState extends State<_ShowcasePager>
    with WidgetsBindingObserver {
  static const _interval = Duration(seconds: 4);
  final _controller = PageController(keepPage: false);
  final _pointers = <int>{};
  Timer? _timer;
  int _page = 0;
  bool _allowMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final media = MediaQuery.of(context);
    final current = ModalRoute.isCurrentOf(context) ?? true;
    _allowMotion =
        TickerMode.valuesOf(context).enabled &&
        current &&
        !media.disableAnimations &&
        !media.accessibleNavigation;
    _schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _schedule();

  void _schedule() {
    _timer?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!_allowMotion ||
        _pointers.isNotEmpty ||
        widget.slides.length < 2 ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _timer = Timer(_interval, () {
      if (!_controller.hasClients ||
          _controller.position.isScrollingNotifier.value) {
        _schedule();
        return;
      }
      unawaited(
        _controller.nextPage(
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeInOutCubic,
        ),
      );
      _schedule();
    });
  }

  void _releasePointer(PointerEvent event) {
    _pointers.remove(event.pointer);
    _schedule();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.slides.length;
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        const SizedBox(height: 10),
        SizedBox(
          height: math.max(
            116,
            MediaQuery.textScalerOf(context).scale(22) * 2.65 + 57,
          ),
          child: Listener(
            onPointerDown: (event) {
              _pointers.add(event.pointer);
              _timer?.cancel();
            },
            onPointerUp: _releasePointer,
            onPointerCancel: _releasePointer,
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (notification) {
                if (notification.depth == 0) _schedule();
                return false;
              },
              child: PageView.builder(
                key: ValueKey('household-showcase-$count'),
                controller: _controller,
                itemCount: count == 1 ? 1 : null,
                onPageChanged: (index) => setState(() => _page = index % count),
                itemBuilder: (context, page) {
                  final index = page % count;
                  final slide = widget.slides[index];
                  final tint = XozmakTheme.showcaseColors[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Material(
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(20),
                      color: tint,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: FractionallySizedBox(
                              widthFactor: .56,
                              heightFactor: 1,
                              child: slide.photo,
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [tint, tint, tint.withValues(alpha: 0)],
                                stops: const [0, .45, .78],
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: .57,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      slide.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        height: 1.1,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.45,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    DecoratedBox(
                                      decoration: const ShapeDecoration(
                                        color: XozmakTheme.sun,
                                        shape: StadiumBorder(),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                l10n.catalogExplore,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors
                                                      .lightTextPrimary,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 16,
                                                color:
                                                    AppColors.lightTextPrimary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              key: ValueKey('household-showcase-slide-$index'),
                              onTap: slide.onTap,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 9, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: i == _page ? 16 : 6,
                    height: 6,
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: i == _page
                          ? XozmakTheme.primary
                          : AppColors.lightBorderStrong,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
