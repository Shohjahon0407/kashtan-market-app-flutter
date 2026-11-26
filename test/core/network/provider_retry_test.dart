import 'dart:async';

import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/provider_retry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('vaqtinchalik xatolar 1/2/4 s bilan 3 marta qayta urinadi', () {
    for (final error in <Object>[
      const NetworkFailure(),
      const ServerFailure('', 502),
      TimeoutException('slow'),
    ]) {
      expect(appProviderRetry(0, error), const Duration(seconds: 1));
      expect(appProviderRetry(1, error), const Duration(seconds: 2));
      expect(appProviderRetry(2, error), const Duration(seconds: 4));
      expect(appProviderRetry(3, error), isNull, reason: '$error');
    }
  });

  test('o‘zgarmaydigan xatolar qayta urilmaydi', () {
    for (final error in <Object>[
      const ValidationFailure('bad', {}),
      const NotFoundFailure(),
      const UnauthorizedFailure(),
      const ForbiddenFailure(),
      const CancelledFailure(),
      const UnknownFailure(),
      StateError('bug'),
    ]) {
      expect(appProviderRetry(0, error), isNull, reason: '$error');
    }
  });
}
