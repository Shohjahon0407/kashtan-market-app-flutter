import '../../../core/config/app_config.dart';

/// Ulashilgan mahsulot havolasi: `https://api.beshkashtan.uz/p/<uuid>`.
///
/// Ilova o'rnatilgan telefonda havolani ilova ochadi (Android App Link),
/// aks holda shu manzilda mahsulot sahifasi va ilovani o'rnatish tugmasi
/// chiqadi (backend `apps/common/product_share.py`).
abstract final class ProductShareLink {
  static const _pathPrefix = '/p/';

  /// Play Install Referrer kaliti — backend bilan bir xil.
  static const referrerKey = 'share_product';

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  static Uri uriFor(String productId) =>
      Uri.parse('${AppConfig.productShareOrigin}$_pathPrefix$productId');

  /// Faqat uuid shaklidagi qiymat mahsulot id'si hisoblanadi: havola tashqi
  /// manbadan keladi, ixtiyoriy matn API yo'liga qo'shilmasligi kerak.
  static String? normalizeId(String? raw) {
    final value = raw?.trim().toLowerCase() ?? '';
    return _uuid.hasMatch(value) ? value : null;
  }

  /// `…/p/<uuid>` yoki `…/p/<uuid>/` → id; boshqa havola → null.
  static String? idFromUri(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length != 2 || segments.first != 'p') return null;
    return normalizeId(segments.last);
  }

  /// Install Referrer satri (`share_product=<uuid>&utm_source=…`) → id.
  static String? idFromInstallReferrer(String? referrer) {
    if (referrer == null || referrer.isEmpty) return null;
    for (final pair in referrer.split('&')) {
      final index = pair.indexOf('=');
      if (index <= 0) continue;
      if (Uri.decodeQueryComponent(pair.substring(0, index)) != referrerKey) {
        continue;
      }
      try {
        return normalizeId(Uri.decodeQueryComponent(pair.substring(index + 1)));
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// Ulashish oynasiga beriladigan matn: nom, narx va havola.
  static String message({
    required String productId,
    String? name,
    String? price,
  }) {
    final title = [
      if (name != null && name.trim().isNotEmpty) name.trim(),
      if (price != null && price.trim().isNotEmpty) price.trim(),
    ].join(' — ');
    final link = uriFor(productId).toString();
    return title.isEmpty ? link : '$title\n$link';
  }
}
