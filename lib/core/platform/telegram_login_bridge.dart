import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// «Telegram orqali kirish» (OpenID Connect) uchun platforma ko‘prigi.
///
/// Mijoz Telegram’da kirishni tasdiqlagach Telegram ilovani App Link bilan
/// qaytaradi: `https://app<id>-login.tg.dev/tglogin?code=...`. Android’da
/// havolani `TelegramLoginRedirectActivity` ushlab, `MainActivity` ga uzatadi;
/// iOS’da Universal Link’ni `TelegramLoginHandler` (AppDelegate.swift) oladi.
abstract interface class TelegramLoginBridge {
  /// Shu qurilmada usul bormi.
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

  /// Telegram ilovasi ochilmaganda: kirish sahifasini ilova ICHIDAGI tizim
  /// oynasida ochadi va mijoz tugatguncha kutadi. Platformada bunday oyna
  /// bo‘lmasa — [TelegramWebLoginUnavailable] (chaqiruvchi brauzerni ochadi).
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  });
}

/// Ilova ichidagi kirish oynasining natijasi.
sealed class TelegramWebLoginResult {
  const TelegramWebLoginResult();
}

/// Telegram qaytish havolasini berdi (`?code=...` yoki `?error=...`).
final class TelegramWebLoginRedirected extends TelegramWebLoginResult {
  const TelegramWebLoginRedirected(this.uri);

  final Uri uri;
}

/// Mijoz oynani yopdi.
final class TelegramWebLoginCancelled extends TelegramWebLoginResult {
  const TelegramWebLoginCancelled();
}

/// Bu platformada (yoki eski iOS’da) ichki oyna yo‘q.
final class TelegramWebLoginUnavailable extends TelegramWebLoginResult {
  const TelegramWebLoginUnavailable();
}

/// Veb, testlar va usul yoqilmagan platforma.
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

  @override
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  }) async => const TelegramWebLoginUnavailable();
}

const _events = EventChannel('uz.beshkashtan.customer/telegram_login_events');
const _method = MethodChannel('uz.beshkashtan.customer/telegram_login');

Stream<Uri> _nativeRedirects() => _events
    .receiveBroadcastStream()
    .map((event) => event is String ? Uri.tryParse(event) : null)
    .where((uri) => uri != null)
    .cast<Uri>();

/// Android: `MainActivity` dagi `telegram_login_events` kanali.
final class AndroidTelegramLoginBridge implements TelegramLoginBridge {
  const AndroidTelegramLoginBridge();

  @override
  bool get isSupported => true;

  @override
  String get platform => 'android';

  @override
  Stream<Uri> get redirects => _nativeRedirects();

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

  @override
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  }) async => const TelegramWebLoginUnavailable();
}

/// iOS: `AppDelegate.swift` dagi `TelegramLoginHandler`. Imzo Apple jamoasiga
/// bog‘langan — qaytish domeni bitta, shuning uchun imzo yuborilmaydi.
final class IosTelegramLoginBridge implements TelegramLoginBridge {
  const IosTelegramLoginBridge();

  @override
  bool get isSupported => true;

  @override
  String get platform => 'ios';

  @override
  Stream<Uri> get redirects => _nativeRedirects();

  @override
  Future<List<String>> signingCerts() async => const [];

  @override
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  }) async {
    try {
      final url = await _method.invokeMethod<String>('webLogin', {
        'url': authUrl.toString(),
        'host': redirectUri.host,
        'path': redirectUri.path.isEmpty ? '/' : redirectUri.path,
      });
      final uri = url == null ? null : Uri.tryParse(url);
      return uri == null
          ? const TelegramWebLoginUnavailable()
          : TelegramWebLoginRedirected(uri);
    } on PlatformException catch (error) {
      return error.code == 'cancelled'
          ? const TelegramWebLoginCancelled()
          : const TelegramWebLoginUnavailable();
    } on MissingPluginException {
      return const TelegramWebLoginUnavailable();
    }
  }
}

/// Default — o‘chiq. `main.dart` platforma ko‘prigi bilan almashtiradi (SMS autofill servisi kabi), shunda testlar platforma
/// kanaliga tegmaydi.
final telegramLoginBridgeProvider = Provider<TelegramLoginBridge>(
  (ref) => const UnsupportedTelegramLoginBridge(),
);
