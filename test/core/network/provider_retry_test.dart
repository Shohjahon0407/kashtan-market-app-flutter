import 'dart:async';

import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/provider_retry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ulanish xatosi 1 marta, server 5xx 2 marta qayta urinadi', () {
    expect(
      appProviderRetry(0, const NetworkFailure()),
      const Duration(seconds: 2),
    );
    expect(appProviderRetry(1, const NetworkFailure()), isNull);

    const server = ServerFailure('', 502);
    expect(appProviderRetry(0, server), const Duration(seconds: 1));
    expect(appProviderRetry(1, server), const Duration(seconds: 2));
    expect(appProviderRetry(2, server), isNull);
  });

  test('taymautda provider qayta urinmaydi (Dio allaqachon urindi)', () {
    expect(appProviderRetry(0, const NetworkFailure.timeout()), isNull);
    expect(appProviderRetry(0, TimeoutException('slow')), isNull);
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
