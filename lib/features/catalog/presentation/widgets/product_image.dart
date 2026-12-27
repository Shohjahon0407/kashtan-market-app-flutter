import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/ui/widgets/ornament_loading.dart';

class ProductImageView extends StatelessWidget {
  const ProductImageView({
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.iconSize = 38,
    this.imageBuilder,
    this.memCacheWidth = 700,
    this.keepPreviousImage = false,
    this.disableFade = false,
    super.key,
  });

  final String? imageUrl;
  final BoxFit fit;
  final double iconSize;
  final ImageWidgetBuilder? imageBuilder;
  final int memCacheWidth;
  final bool keepPreviousImage;
  final bool disableFade;

  /// Match CachedNetworkImage/OctoImage's resized provider exactly. Warming
  /// the original full-size provider would decode a different cache key.
  static ImageProvider<Object> decodedProvider(
    String url, {
    int memCacheWidth = 700,
  }) => ResizeImage.resizeIfNeeded(
    memCacheWidth,
    null,
    CachedNetworkImageProvider(url),
  );

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) return _fallback(context);
    return CachedNetworkImage(
      imageUrl: imageUrl!,
      fit: fit,
      imageBuilder: imageBuilder,
      // Rasm almashganda (masalan, to'liq ekran ko'rgichida) oq crossfade
      // bo'lmasin — tayyor rasm darhol to'liq ko'rinadi.
      fadeInDuration: disableFade
          ? Duration.zero
          : const Duration(milliseconds: 500),
      fadeOutDuration: Duration.zero,
      placeholderFadeInDuration: Duration.zero,
      useOldImageOnUrlChange: keepPreviousImage,
      // Dekodlangan rasm xotirada ~700px kenglikda saqlanadi: grid/reyllarda
      // scroll ravon bo'ladi va RAM ancha tejaladi (fayl keshi to'liq qoladi).
      memCacheWidth: memCacheWidth,
      placeholder: (_, _) => ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const OrnamentLoading.image(),
      ),
      errorWidget: (_, _, _) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: iconSize,
          color: colors.outlineVariant,
        ),
      ),
    );
  }
}
