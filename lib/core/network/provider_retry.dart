import 'dart:async';

import 'api_failure.dart';

/// Ilova bo'ylab Riverpod provider'lari uchun qayta urinish siyosati.
///
/// Riverpod 3 default'i HAR QANDAY `Exception` ni 10 martagacha (6.4 s gacha
/// kutib) qayta uradi. `ApiFailure implements Exception` bo'lgani uchun 400,
/// 404 kabi o'zgarmaydigan xatolar ham ~40 s davomida qayta so'ralar, ekran
/// esa xato o'rniga skeleton ko'rsatib turardi. Dio allaqachon transport
/// xatolarini qayta uradi; bu yerda faqat vaqtinchalik xatolarga bir necha
/// qo'shimcha urinish qoldiriladi.
Duration? appProviderRetry(int retryCount, Object error) {
  if (retryCount >= maxProviderRetries) return null;
  final transient =
      error is NetworkFailure ||
      error is ServerFailure ||
      error is TimeoutException;
  if (!transient) return null;
  return Duration(seconds: 1 << retryCount); // 1 s, 2 s, 4 s
}

/// [appProviderRetry] dagi qo'shimcha urinishlar soni.
const maxProviderRetries = 3;
