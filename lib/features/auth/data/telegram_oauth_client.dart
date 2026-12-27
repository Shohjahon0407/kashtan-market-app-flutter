import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/telegram_login_bridge.dart';

/// `oauth.telegram.org/crossapp` dan Telegram ilovasidagi tasdiq oynasi
/// havolasini (`tg://resolve?domain=oauth&startapp=...`) oladi. Olinmasa
/// `null` — chaqiruvchi veb manzilga (`auth_url`) o‘tadi.
typedef TelegramAppLinkResolver = Future<Uri?> Function(Uri crossappUrl);

/// So‘rov QURILMANING o‘zidan ketadi (server orqali emas): Telegram tasdiq
/// oynasida so‘rov kelgan qurilma va shahar ko‘rsatiladi — u mijozniki
/// bo‘lishi kerak. API klienti ishlatilmaydi: bu boshqa domen, token va til
/// sarlavhalari Telegram’ga yuborilmasin.
final telegramAppLinkResolverProvider = Provider<TelegramAppLinkResolver>((
  ref,
) {
  final isIos = ref.watch(telegramLoginBridgeProvider).platform == 'ios';
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Accept': 'application/json',
        'User-Agent': 'BeshKashtan (${isIos ? 'iOS' : 'Android'})',
      },
    ),
  );
  ref.onDispose(dio.close);
  return (crossappUrl) => resolveTelegramAppLink(dio, crossappUrl);
});

Future<Uri?> resolveTelegramAppLink(Dio dio, Uri crossappUrl) async {
  try {
    final response = await dio.getUri<Object?>(crossappUrl);
    return parseTelegramAppLink(response.data);
  } on DioException {
    return null;
  }
}

/// `{"url": "tg://resolve?..."}` (yoki `{"result": {"url": ...}}`).
///
/// Faqat Telegram havolasi qabul qilinadi; Telegram xatoni ham HTTP 200
/// bilan qaytaradi (`{"error": "Invalid redirect_uri"}`) — u holda `null`.
Uri? parseTelegramAppLink(Object? data) {
  if (data is! Map) return null;
  final result = data['result'];
  final raw = data['url'] ?? (result is Map ? result['url'] : null);
  final uri = raw is String ? Uri.tryParse(raw) : null;
  if (uri == null) return null;
  final isTelegram =
      uri.scheme == 'tg' || (uri.scheme == 'https' && uri.host == 't.me');
  return isTelegram ? uri : null;
}
