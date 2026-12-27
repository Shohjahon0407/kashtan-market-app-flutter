import 'dart:async';

import 'api_failure.dart';

/// Ilova bo'ylab Riverpod provider'lari uchun qayta urinish siyosati.
///
/// Riverpod 3 default'i HAR QANDAY `Exception` ni 10 martagacha (6.4 s gacha
/// kutib) qayta uradi. `ApiFailure implements Exception` bo'lgani uchun 400,
/// 404 kabi o'zgarmaydigan xatolar ham ~40 s davomida qayta so'ralar, ekran
/// esa xato o'rniga skeleton ko'rsatib turardi.
///
/// Dio ([RetryInterceptor]) transport xatolarini allaqachon qayta uradi.
/// Provider darajasida yana 3 marta urinish = bitta ekran uchun 12 tagacha
/// so'rov: ishlamaydigan Wi-Fi'da foydalanuvchi 1.5–2 daqiqa spinner ko'rardi.
/// Endi:
/// - taymaut — qayta urinilmaydi (Dio urindi; tezda "Qayta urinish" chiqadi);
/// - ulanish xatosi — 1 marta, 2 s dan keyin;
/// - server 5xx (deploy/qisqa uzilish) — 2 marta, 1 s va 2 s.
Duration? appProviderRetry(int retryCount, Object error) {
  if (retryCount >= maxProviderRetries) return null;
  if (error is TimeoutException) return null;
  if (error is NetworkFailure) {
    if (error.isTimeout || retryCount >= 1) return null;
    return const Duration(seconds: 2);
  }
  if (error is ServerFailure) return Duration(seconds: 1 << retryCount);
  return null;
}

/// [appProviderRetry] dagi qo'shimcha urinishlarning eng ko'p soni.
const maxProviderRetries = 2;
