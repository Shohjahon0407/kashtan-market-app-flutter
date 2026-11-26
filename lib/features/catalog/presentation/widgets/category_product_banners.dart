import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../core/ui/widgets/auto_advance_pager.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../data/category_banners.dart';
import 'product_image.dart';

class CategoryProductBanners extends StatelessWidget {
  const CategoryProductBanners({
    required this.banners,
    required this.onTap,
    required this.onLoadMore,
    this.hasMore = false,
    this.loadMoreFailed = false,
    super.key,
  });
  final List<CategoryProductBanner> banners;
  final ValueChanged<CategoryProductBanner> onTap;
  final VoidCallback onLoadMore;
  final bool hasMore, loadMoreFailed;

  @override
  Widget build(BuildContext context) {
    if (banners.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: LayoutBuilder(
        builder: (context, constraints) => AutoAdvancePager(
          visibilityKey: ValueKey(
            'category-banner-visibility-${banners.first.id}',
          ),
          pageViewKey: const ValueKey('category-banner-carousel'),
          indicatorKeyPrefix: 'category-banner-indicator',
          height: banners
              .map(
                (banner) =>
                    _BannerCard.height(context, banner, constraints.maxWidth),
              )
              .reduce(math.max),
          itemCount: banners.length,
          // Oxirgi bannerda: keyingi sahifa bo'lsa boshiga qaytmay yuklaymiz.
          onLastPageTick: () {
            if (!hasMore) return false;
            if (!loadMoreFailed) onLoadMore();
            return true;
          },
          onPageChanged: (index) {
            if (index >= banners.length - 3 && hasMore && !loadMoreFailed) {
              onLoadMore();
            }
          },
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: _BannerCard(
              banner: banners[index],
              onTap: () => onTap(banners[index]),
            ),
          ),
          footer: loadMoreFailed
              ? TextButton(onPressed: onLoadMore, child: Text(l10n.commonRetry))
              : null,
        ),
      ),
    );
  }
}

Color _color(String raw, Color fallback) =>
    RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(raw)
    ? Color(int.parse('FF${raw.substring(1)}', radix: 16))
    : fallback;

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner, required this.onTap});
  final CategoryProductBanner banner;
  final VoidCallback onTap;
  static const titleStyle = TextStyle(
    fontSize: 18,
    height: 1.2,
    fontWeight: FontWeight.w800,
  );
  static const bodyStyle = TextStyle(fontSize: 12, height: 1.35);
  static const labelStyle = TextStyle(
    fontSize: 12,
    height: 1.2,
    fontWeight: FontWeight.w700,
  );
  static const priceStyle = TextStyle(
    fontSize: 16,
    height: 1.2,
    fontWeight: FontWeight.w900,
  );
  static double height(
    BuildContext context,
    CategoryProductBanner banner,
    double width,
  ) {
    final textWidth = math.max(50.0, (width - 48) * .58);
    double measure(String text, TextStyle style, [double inset = 0]) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(20, textWidth - inset));
      final result = painter.height;
      painter.dispose();
      return result;
    }

    return math.max(
      180,
      48 +
          measure(banner.title, titleStyle) +
          (banner.subtitle.isEmpty
              ? 0
              : measure(banner.subtitle, bodyStyle) + 8) +
          (banner.badge.isEmpty
              ? 0
              : measure(banner.badge, labelStyle, 16) + 20) +
          measure(Uzs.format(banner.product.price), priceStyle) +
          8 +
          measure(
            banner.cta.isEmpty
                ? AppLocalizations.of(context).categoryAdDetails
                : banner.cta,
            labelStyle,
            44,
          ) +
          26,
    );
  }

  @override
  Widget build(BuildContext context) {
    final foreground = _color(banner.textColor, Colors.white);
    return Material(
      color: _color(banner.backgroundColor, const Color(0xFF087F65)),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                flex: 58,
                child: DefaultTextStyle(
                  style: bodyStyle.copyWith(color: foreground),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (banner.badge.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: foreground.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(banner.badge, style: labelStyle),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(banner.title, style: titleStyle),
                      if (banner.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(banner.subtitle),
                      ],
                      const SizedBox(height: 8),
                      Text(Uzs.format(banner.product.price), style: priceStyle),
                      const SizedBox(height: 8),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  banner.cta.isEmpty
                                      ? AppLocalizations.of(
                                          context,
                                        ).categoryAdDetails
                                      : banner.cta,
                                  style: labelStyle.copyWith(
                                    color: const Color(0xFF123D32),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward,
                                size: 16,
                                color: Color(0xFF123D32),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 42,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: ColoredBox(
                      color: Colors.white,
                      child: ProductImageView(
                        imageUrl: banner.imageUrl ?? banner.product.imageUrl,
                        fit: BoxFit.contain,
                        memCacheWidth: 480,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
