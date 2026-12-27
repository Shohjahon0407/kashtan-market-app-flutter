import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/ui/formatters/uzs.dart';
import '../../../../generated/l10n/app_localizations.dart';
import '../../domain/catalog_controller.dart';
import '../../domain/product_share.dart';

/// Tizimning «Ulashish» oynasini ochadi. Testlarda almashtiriladi.
typedef ProductSharer = Future<void> Function(String text, {Rect? origin});

final productSharerProvider = Provider<ProductSharer>(
  (ref) => (text, {origin}) async {
    await SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    );
  },
);

/// Mahsulot havolasini ulashish tugmasi (mahsulot sahifasi va taom oynasi).
///
/// Matn: «Nomi — narxi» va `https://api.beshkashtan.uz/p/<id>`. Mahsulot hali
/// yuklanmagan bo'lsa faqat havola ulashiladi — tugma kutib turmaydi.
class ProductShareButton extends ConsumerWidget {
  const ProductShareButton({required this.productId, this.style, super.key});

  final String productId;

  /// Rasm ustidagi tugma uchun (oq fon). Berilmasa oddiy AppBar belgisi.
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final icon = Icon(Icons.adaptive.share_outlined);
    final tooltip = AppLocalizations.of(context).productShare;
    void share() {
      // Faqat allaqachon yuklangan ma'lumot: ulashish uchun so'rov yuborilmaydi.
      final detail = productDetailProvider(productId);
      final product = ref.exists(detail)
          ? ref.read(detail).value?.product
          : null;
      // iPad'da ulashish oynasi shu tugmaga «bog'lanadi».
      final box = context.findRenderObject();
      final origin = box is RenderBox && box.hasSize
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      ref.read(productSharerProvider)(
        ProductShareLink.message(
          productId: productId,
          name: product?.name,
          price: product == null ? null : Uzs.format(product.price),
        ),
        origin: origin,
      );
    }

    const key = ValueKey('product-share-button');
    return style == null
        ? IconButton(key: key, tooltip: tooltip, onPressed: share, icon: icon)
        : IconButton.filledTonal(
            key: key,
            tooltip: tooltip,
            style: style,
            onPressed: share,
            icon: icon,
          );
  }
}
