import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ulashilgan mahsulot havolasi uchun platforma ko‘prigi.
///
/// Android’da `https://api.beshkashtan.uz/p/<uuid>` App Link’ini
/// `ProductLinkActivity` ushlab, mahsulot id’sini `MainActivity` orqali shu
/// yerga uzatadi. iOS’da xuddi shu havolani (Universal Link)
/// `AppDelegate.swift` dagi `ProductLinkHandler` uzatadi.
abstract interface class ProductLinkBridge {
  /// Havoladan kelgan mahsulot id’lari. Ilova yopiq bo‘lgan bo‘lsa (cold
  /// start) id birinchi obunada keladi.
  Stream<String> get productIds;

  /// Play Install Referrer satri — ilova ulashilgan havoladan o‘rnatilgan
  /// bo‘lsa `share_product=<uuid>`. Faqat BIR MARTA qaytadi; keyin `null`.
  Future<String?> takeInstallReferrer();
}

/// Veb va testlar: havola kelmaydi.
final class UnsupportedProductLinkBridge implements ProductLinkBridge {
  const UnsupportedProductLinkBridge();

  @override
  Stream<String> get productIds => const Stream<String>.empty();

  @override
  Future<String?> takeInstallReferrer() async => null;
}

const _events = EventChannel('uz.beshkashtan.customer/product_link_events');

Stream<String> _nativeProductIds() => _events
    .receiveBroadcastStream()
    .where((event) => event is String)
    .cast<String>();

/// iOS: Universal Link. App Store o‘rnatish manbasini bermaydi.
final class IosProductLinkBridge implements ProductLinkBridge {
  const IosProductLinkBridge();

  @override
  Stream<String> get productIds => _nativeProductIds();

  @override
  Future<String?> takeInstallReferrer() async => null;
}

/// Android: `MainActivity` dagi `product_link` kanallari.
final class AndroidProductLinkBridge implements ProductLinkBridge {
  const AndroidProductLinkBridge();

  static const _method = MethodChannel('uz.beshkashtan.customer/product_link');

  @override
  Stream<String> get productIds => _nativeProductIds();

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

/// Default — o‘chiq. `main.dart` Android va iOS’da haqiqiysiga almashtiradi,
/// shunda testlar platforma kanaliga tegmaydi.
final productLinkBridgeProvider = Provider<ProductLinkBridge>(
  (ref) => const UnsupportedProductLinkBridge(),
);
