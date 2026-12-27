import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// «Telegram orqali kirish» (OpenID Connect) uchun platforma ko‘prigi.
///
/// Mijoz Telegram’da kirishni tasdiqlagach Telegram ilovani App Link bilan
/// qaytaradi: `https://app<id>-login.tg.dev/tglogin?code=...`. Android’da
/// havolani `TelegramLoginRedirectActivity` ushlab, `MainActivity` ga uzatadi.
abstract interface class TelegramLoginBridge {
  /// Shu qurilmada usul bormi (hozircha faqat Android; iOS keyingi bosqichda).
  bool get isSupported;

  /// `telegram-login/start` ga yuboriladigan platforma nomi.
  String get platform;

  /// Telegram’dan qaytish havolalari. Ilova Telegram’da turganda jarayon
  /// o‘ldirilgan bo‘lsa ham (cold start) havola birinchi obunada keladi.
  Stream<Uri> get redirects;

  /// Ilova imzosining SHA-256 lari (asl kalit birinchi, joriysi oxirida).
  /// Telegram har kalitga alohida qaytish domeni beradi — server shu bo‘yicha
  /// tanlaydi. Olinmasa bo‘sh ro‘yxat (server standart domenni oladi).
  Future<List<String>> signingCerts();
}

/// iOS, veb va testlar: usul o‘chiq (iOS’da hozircha bot kodi oqimi).
final class UnsupportedTelegramLoginBridge implements TelegramLoginBridge {
  const UnsupportedTelegramLoginBridge();

  @override
  bool get isSupported => false;

  @override
  String get platform => '';

  @override
  Stream<Uri> get redirects => const Stream<Uri>.empty();

  @override
  Future<List<String>> signingCerts() async => const [];
}

/// Android: `MainActivity` dagi `telegram_login_events` kanali.
final class AndroidTelegramLoginBridge implements TelegramLoginBridge {
  const AndroidTelegramLoginBridge();

  static const _events = EventChannel(
    'uz.beshkashtan.customer/telegram_login_events',
  );
  static const _method = MethodChannel(
    'uz.beshkashtan.customer/telegram_login',
  );

  @override
  bool get isSupported => true;

  @override
  String get platform => 'android';

  @override
  Stream<Uri> get redirects => _events
      .receiveBroadcastStream()
      .map((event) => event is String ? Uri.tryParse(event) : null)
      .where((uri) => uri != null)
      .cast<Uri>();

  @override
  Future<List<String>> signingCerts() async {
    try {
      final certs = await _method.invokeListMethod<String>('signingCerts');
      return certs ?? const [];
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }
}

/// Default — o‘chiq. `main.dart` Android’da [AndroidTelegramLoginBridge] bilan
/// almashtiradi (SMS autofill servisi kabi), shunda testlar platforma
/// kanaliga tegmaydi.
final telegramLoginBridgeProvider = Provider<TelegramLoginBridge>(
  (ref) => const UnsupportedTelegramLoginBridge(),
);
