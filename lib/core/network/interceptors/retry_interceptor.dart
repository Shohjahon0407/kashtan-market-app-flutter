import 'dart:async';

import 'package:dio/dio.dart';

import 'connectivity_interceptor.dart';

/// FAQAT tarmoq/taymaut xatolarida qayta uradi.
///
/// 4xx va 5xx qayta urilmaydi: 400 hech qachon o'zgarmaydi, 500 esa
/// idempotent bo'lmagan POST'ni (masalan buyurtma yaratish) ikki marta
/// bajarib yuborishi mumkin.
///
/// `Idempotency-Key`li mutatsiya faqat so'rov serverga YETMAGANI aniq
/// bo'lganda (ulanish xatosi/ulanish taymauti) qayta yuboriladi. Javob
/// kutish taymautida server allaqachon ishlayotgan bo'ladi: qayta yuborish
/// uning user-lock'ida navbatga turib worker'ni band qiladi va spinnerni
/// ~46 s gacha cho'zardi. Bunday holatda tiklash kalit orqali bo'ladi
/// (masalan checkout'dagi `by-checkout-key`).
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required this.bareDio,
    this.maxAttempts = 2,
    this.delays = const [
      Duration(milliseconds: 300),
      Duration(milliseconds: 900),
    ],
  });

  final Dio bareDio;
  final int maxAttempts;
  final List<Duration> delays;

  static const String _attemptKey = 'retry.attempt';

  /// `extra` kaliti: so'rov holatni o'zgartirmaydi, GET kabi qayta
  /// yuborish xavfsiz ([ApiClient.post] `retrySafe`).
  static const String retrySafeKey = 'retry.safe';

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (!_isRetryable(err)) {
      handler.next(err);
      return;
    }

    final options = err.requestOptions;
    final attempt = (options.extra[_attemptKey] as int?) ?? 0;
    if (attempt >= maxAttempts) {
      handler.next(err);
      return;
    }

    final delay = attempt < delays.length ? delays[attempt] : delays.last;
    await Future<void>.delayed(delay);

    options.extra[_attemptKey] = attempt + 1;
    // Yakunlangan FormData'ni qayta yuborib bo'lmaydi ("already finalized").
    final data = options.data;
    if (data is FormData) options.data = data.clone();
    try {
      handler.resolve(await bareDio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  static bool _isRetryable(DioException err) {
    // Offline sababli yuborilmagan so'rovni qayta urinish ma'nosiz.
    if (err.error is OfflineShortCircuit) return false;
    // A timeout may occur AFTER the server committed a mutation. Only safe
    // reads and explicitly idempotent requests may be replayed automatically.
    final request = err.requestOptions;
    final safe =
        request.method == 'GET' ||
        request.method == 'HEAD' ||
        request.extra[retrySafeKey] == true;
    final idempotent = request.headers.entries.any(
      (entry) =>
          entry.key.toLowerCase() == 'idempotency-key' &&
          entry.value != null &&
          entry.value.toString().trim().isNotEmpty,
    );
    if (safe) return _isRetryableType(err);
    if (!idempotent) return false;
    return _requestNeverReachedServer(err);
  }

  /// So'rov serverga umuman yetib bormagan: qayta yuborish yuk qo'shmaydi.
  static bool _requestNeverReachedServer(DioException err) =>
      err.type == DioExceptionType.connectionError ||
      err.type == DioExceptionType.connectionTimeout;

  static bool _isRetryableType(DioException err) => switch (err.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => true,
    _ => false,
  };
}
