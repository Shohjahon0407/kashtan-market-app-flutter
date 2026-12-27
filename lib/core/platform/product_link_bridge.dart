import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ulashilgan mahsulot havolasi uchun platforma ko‘prigi.
///
/// Android’da `https://api.beshkashtan.uz/p/<uuid>` App Link’ini
/// `ProductLinkActivity` ushlab, mahsulot id’sini `MainActivity` orqali shu
/// yerga uzatadi. iOS’da hozircha yo‘q (Associated Domains sozlangach
/// qo‘shiladi).
abstract interface class ProductLinkBridge {
  /// Havoladan kelgan mahsulot id’lari. Ilova yopiq bo‘lgan bo‘lsa (cold
  /// start) id birinchi obunada keladi.
  Stream<String> get productIds;

  /// Play Install Referrer satri — ilova ulashilgan havoladan o‘rnatilgan
  /// bo‘lsa `share_product=<uuid>`. Faqat BIR MARTA qaytadi; keyin `null`.
  Future<String?> takeInstallReferrer();
}

/// iOS, veb va testlar: havola kelmaydi.
final class UnsupportedProductLinkBridge implements ProductLinkBridge {
  const UnsupportedProductLinkBridge();

  @override
  Stream<String> get productIds => const Stream<String>.empty();

  @override
  Future<String?> takeInstallReferrer() async => null;
}

/// Android: `MainActivity` dagi `product_link` kanallari.
final class AndroidProductLinkBridge implements ProductLinkBridge {
  const AndroidProductLinkBridge();

  static const _events = EventChannel(
    'uz.beshkashtan.customer/product_link_events',
  );
  static const _method = MethodChannel('uz.beshkashtan.customer/product_link');

  @override
  Stream<String> get productIds => _events
      .receiveBroadcastStream()
      .where((event) => event is String)
      .cast<String>();

  @override
  Future<String?> takeInstallReferrer() async {
    try {
      return await _method.invokeMethod<String>('takeInstallReferrer');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Default — o‘chiq. `main.dart` Android’da [AndroidProductLinkBridge] bilan
/// almashtiradi, shunda testlar platforma kanaliga tegmaydi.
final productLinkBridgeProvider = Provider<ProductLinkBridge>(
  (ref) => const UnsupportedProductLinkBridge(),
);
