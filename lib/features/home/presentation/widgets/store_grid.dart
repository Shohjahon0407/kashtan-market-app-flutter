import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/store_scope/store_type.dart';
import '../../../../core/ui/theme/app_dimens.dart';
import '../../../../core/ui/theme/contrast.dart';
import '../../../../core/ui/widgets/marketplace_background.dart';
import '../../../../core/ui/widgets/ornament_loading.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../data/home_models.dart';
import '../home_palette.dart';
import '../store_hub_copy.dart';
import 'home_store_surface.dart';
import 'ofiyat_dish_rotation.dart';

/// Backend tartibidagi ixcham, ikki ustunli do'kon kartalari.
class StoreGrid extends StatelessWidget {
  const StoreGrid({
    super.key,
    required this.items,
    required this.onTap,
    this.trailingCard,
    this.homeLayout = false,
  });

  final List<StoreHubItem> items;
  final ValueChanged<StoreHubItem> onTap;
  final Widget? trailingCard;
  final bool homeLayout;

  @override
  Widget build(BuildContext context) {
    if (homeLayout) {
      return HomeStoreCardRows(
        count: items.length,
        itemBuilder: (context, index) => HomeStoreCard(
          key: ValueKey('home-store-${items[index].storeTypeWire}'),
          item: items[index],
          onTap: () => onTap(items[index]),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.lg,
        crossAxisSpacing: AppSpacing.lg,
        childAspectRatio:
            0.90 /
            (MediaQuery.textScalerOf(context).scale(13) / 13).clamp(1, 2),
      ),
      itemCount: items.length + (trailingCard == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index == items.length) return trailingCard!;
        return _StoreCard(
          key: ValueKey('home-store-${items[index].storeTypeWire}'),
          item: items[index],
          number: index + 1,
          onTap: () => onTap(items[index]),
        );
      },
    );
  }
}

/// Responsive grid used by the standalone store picker.
class HomeStoreCardRows extends StatelessWidget {
  const HomeStoreCardRows({
    required this.count,
    required this.itemBuilder,
    super.key,
  });

  final int count;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = AppSpacing.md;
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final useSingleColumn = (constraints.maxWidth - gap) / 2 < 136 * scale;
      final columns = useSingleColumn ? 1 : 2;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < count; index += columns) ...[
            if (index != 0) const SizedBox(height: gap),
            if (columns == 1)
              itemBuilder(context, index)
            else
              // Fit the copy in the taller card, not a fixed image/text split.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: itemBuilder(context, index)),
                    const SizedBox(width: gap),
                    Expanded(
                      child: index + 1 < count
                          ? itemBuilder(context, index + 1)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
          ],
        ],
      );
    },
  );
}

/// Lokal fallback rasmlar. Tanlangan Shashlik, Ofiyat va Go'sht fotosi ustuvor.
const Map<StoreType, String> _cardAssets = {
  StoreType.household: 'assets/stores/household.webp',
  StoreType.restaurant: 'assets/stores/restaurant.webp',
  StoreType.grocery: 'assets/stores/grocery.webp',
  StoreType.shashlik: 'assets/stores/shashlik.webp',
  StoreType.meat: 'assets/stores/meat.webp',
};

Color _fallbackAccent(StoreType? type) => switch (type) {
  StoreType.household => const Color(0xFF2563A8),
  StoreType.restaurant => const Color(0xFF0B7C5C),
  StoreType.grocery => const Color(0xFF15803D),
  StoreType.shashlik => const Color(0xFF334155),
  StoreType.meat => const Color(0xFF9F1239),
  null => const Color(0xFF64748B),
};

IconData _fallbackIcon(StoreType? type) => switch (type) {
  StoreType.grocery => Icons.shopping_basket_outlined,
  StoreType.household => Icons.inventory_2_outlined,
  StoreType.restaurant => Icons.restaurant_outlined,
  StoreType.shashlik => Icons.outdoor_grill_outlined,
  StoreType.meat => Icons.kebab_dining_outlined,
  null => Icons.storefront_outlined,
};

class HomeStoreCard extends StatelessWidget {
  const HomeStoreCard({
    required this.item,
    required this.onTap,
    this.directory = false,
    this.tile = false,
    super.key,
  });

  final StoreHubItem item;
  final VoidCallback onTap;
  final bool directory;
  final bool tile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = item.accentColor ?? _fallbackAccent(item.storeType);
    final title = item.label.trim().isEmpty
        ? item.storeTypeWire
        : item.label.trim();
    final l10n = AppLocalizations.of(context);
    final homePhoto = switch ((directory, item.storeType)) {
      (true, StoreType.household) =>
        'assets/categories/household/assorted-goods.webp',
      (true, StoreType.meat) => 'assets/products/meat/beef-meat.webp',
      _ => null,
    };
    final cardImage = _CardImage(
      item: item,
      accent: accent,
      displayAsset: homePhoto,
    );
    final image = ExcludeSemantics(
      key: ValueKey('home-store-photo-${item.storeTypeWire}'),
      child: switch ((directory, item.storeType)) {
        (true, StoreType.household) => HouseholdPhotoRotation(
          fallback: cardImage,
        ),
        (true, StoreType.shashlik) => ShashlikPhotoRotation(
          fallback: Image.asset(
            _cardAssets[StoreType.shashlik]!,
            cacheWidth: 480,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                _IconFallback(accent: accent, type: StoreType.shashlik),
          ),
        ),
        _ => cardImage,
      },
    );
    if (directory) {
      final (heading, description, color) = switch (item.storeType) {
        StoreType.household => (
          l10n.homeHouseholdSubtitle,
          tile ? l10n.homeHouseholdBrand : l10n.homeHouseholdDescription,
          HomePalette.household,
        ),
        StoreType.shashlik => (
          l10n.homeShashlikTitle,
          tile ? l10n.homeMarinadeCaption : l10n.homeShashlikDescription,
          HomePalette.marinade,
        ),
        StoreType.meat => (
          l10n.storeMeat,
          l10n.storeMeatAssortment,
          HomePalette.meat,
        ),
        StoreType.grocery => (
          title,
          l10n.homeGrocerySubtitle,
          HomePalette.sage,
        ),
        _ => (title, storeHubSubtitle(item, l10n), HomePalette.muted),
      };
      if (tile) {
        return _StoreTile(
          title: heading,
          caption: description,
          image: image,
          color: color,
          onTap: onTap,
        );
      }
      return _DirectoryRow(
        title: heading,
        description: description,
        color: color,
        image: image,
        onTap: onTap,
      );
    }

    final subtitle = storeHubSubtitle(item, l10n);
    return Semantics(
      button: true,
      child: Material(
        color: colors.surface,
        elevation: MarketplaceSurface.elevation,
        shadowColor: MarketplaceSurface.shadow,
        surfaceTintColor: Colors.transparent,
        shape: MarketplaceSurface.cardShape(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          focusColor: colors.primary.withValues(alpha: 0.12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(aspectRatio: 1.5, child: image),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontSize: 16,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreTile extends StatelessWidget {
  const _StoreTile({
    required this.title,
    required this.caption,
    required this.image,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String caption;
  final Widget image;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mint = color == HomePalette.household;
    final accent = mint ? const Color(0xFF00554E) : const Color(0xFF8B4114);
    return HomeStoreSurface(
      color: color,
      onTap: onTap,
      background: Stack(
        children: [
          if (mint)
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFC2F1E7), Color(0xFFEEFCF5)],
                  ),
                ),
              ),
            ),
          Positioned(
            top: -35,
            left: -12,
            width: 165,
            height: 165,
            child: SvgPicture.asset(
              'assets/stores/besh-kashtan-ornament.svg',
              colorFilter: const ColorFilter.mode(
                Color(0xBBFFFFFF),
                BlendMode.srcIn,
              ),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).width * .245).clamp(78, 112),
              child: image,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 1, 10, 0),
            child: Text(
              title,
              style: text.titleMedium?.copyWith(
                color: HomePalette.title,
                fontWeight: FontWeight.w800,
                fontSize: 17,
                height: 1.14,
                letterSpacing: -.42,
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    caption,
                    style: text.bodySmall?.copyWith(
                      fontSize: 13,
                      color: accent,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      letterSpacing: -.3,
                    ),
                  ),
                ),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: const Color(0xE6FFFFFF),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 17,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectoryRow extends StatelessWidget {
  const _DirectoryRow({
    required this.title,
    required this.description,
    required this.color,
    required this.image,
    required this.onTap,
  });

  final String title;
  final String description;
  final Color color;
  final Widget image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return HomeStoreSurface(
      color: color,
      onTap: onTap,
      background: Stack(
        children: [
          Positioned(
            left: -24,
            top: -24,
            width: 142,
            height: 142,
            child: SvgPicture.asset(
              'assets/stores/besh-kashtan-ornament.svg',
              colorFilter: const ColorFilter.mode(
                Color(0xBAFFFFFF),
                BlendMode.srcIn,
              ),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final stacked =
              width < 270 || MediaQuery.textScalerOf(context).scale(16) >= 24;
          final photoWidth = (width * .285).clamp(80.0, 110.0);
          final photo = ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              width: photoWidth,
              height: photoWidth * .82,
              child: image,
            ),
          );
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleMedium?.copyWith(
                  fontSize: width < 320 ? 16 : 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                  height: 1.2,
                  color: HomePalette.title,
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  description,
                  style: text.bodySmall?.copyWith(
                    fontSize: 13,
                    height: 1.3,
                    color: HomePalette.subtitle,
                  ),
                ),
              ],
            ],
          );
          const arrow = CircleAvatar(
            radius: 14,
            backgroundColor: Color(0xCDFFFFFF),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 21,
              color: HomePalette.accent,
            ),
          );
          return Padding(
            padding: EdgeInsets.all(width < 320 ? 8 : 10),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [photo, arrow],
                      ),
                      const SizedBox(height: 10),
                      copy,
                    ],
                  )
                : Row(
                    children: [
                      photo,
                      SizedBox(width: width < 320 ? 7 : 12),
                      Expanded(child: copy),
                      const SizedBox(width: 4),
                      arrow,
                    ],
                  ),
          );
        },
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    required this.item,
    required this.number,
    required this.onTap,
    super.key,
  });

  final StoreHubItem item;
  final int number;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = item.accentColor ?? _fallbackAccent(item.storeType);
    final title = item.label.trim().isEmpty
        ? item.storeTypeWire
        : item.label.trim();

    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xs),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _CardImage(item: item, accent: accent),
                    Positioned(
                      left: 0,
                      top: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: accent),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          child: Text(
                            number.toString().padLeft(2, '0'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: _onAccent(accent),
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 7, 7, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontSize: 13,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (item.subtitle.trim().isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.subtitle.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _fallbackIcon(item.storeType),
                        size: 15,
                        color: accent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _onAccent(Color background) => onAccent(background);
}

/// Shashlik, Ofiyat, Go'sht: tanlangan lokal foto -> server -> ikon.
/// Boshqa do'konlar: server -> lokal asset -> ikon.
class _CardImage extends StatelessWidget {
  const _CardImage({
    required this.item,
    required this.accent,
    this.displayAsset,
  });

  final StoreHubItem item;
  final Color accent;
  final String? displayAsset;

  @override
  Widget build(BuildContext context) {
    final asset = _cardAssets[item.storeType];
    Widget icon() => _IconFallback(accent: accent, type: item.storeType);
    Widget local() => asset == null
        ? icon()
        : Image.asset(
            asset,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => icon(),
          );

    Widget remoteOr(Widget Function() fallback) {
      final url = item.imageUrl;
      if (url == null) return fallback();
      return CachedNetworkImage(
        memCacheWidth: 480,
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, _) =>
            asset == null ? const OrnamentLoading.image() : fallback(),
        errorWidget: (_, _, _) => fallback(),
      );
    }

    final homeAsset = displayAsset;
    if (homeAsset != null) {
      return Image.asset(
        homeAsset,
        cacheWidth: 480,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => remoteOr(local),
      );
    }
    final preferredPhoto = switch (item.storeType) {
      StoreType.shashlik || StoreType.restaurant || StoreType.meat => true,
      _ => false,
    };
    if (preferredPhoto && asset != null) {
      return Image.asset(
        asset,
        cacheWidth: 480,
        fit: BoxFit.cover,
        // Keep storefront signage visible in the wide card image area.
        alignment: item.storeType == StoreType.shashlik
            ? Alignment.center
            : Alignment.topCenter,
        errorBuilder: (_, _, _) => remoteOr(icon),
      );
    }
    return remoteOr(local);
  }
}

class _IconFallback extends StatelessWidget {
  const _IconFallback({required this.accent, required this.type});

  final Color accent;
  final StoreType? type;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(
          _fallbackIcon(type),
          color: accent.withValues(alpha: 0.72),
          size: 32,
        ),
      ),
    );
  }
}
