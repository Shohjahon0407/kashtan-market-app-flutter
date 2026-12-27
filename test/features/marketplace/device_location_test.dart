import 'dart:async';

import 'package:beshkashtan_customer/features/checkout/domain/device_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

Position fix({DateTime? timestamp, double accuracy = 5}) => Position(
  latitude: 41.31,
  longitude: 69.24,
  timestamp: timestamp ?? DateTime.now(),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

Matcher failsWith(DeviceLocationFailure reason) => throwsA(
  isA<DeviceLocationException>().having(
    (error) => error.reason,
    'reason',
    reason,
  ),
);

void main() {
  test('passive access check never opens the permission dialog', () async {
    var prompts = 0;
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.denied,
      requestPermission: () async {
        prompts++;
        return LocationPermission.whileInUse;
      },
      serviceEnabled: () async => true,
    );
    await expectLater(
      service.checkAccess(),
      failsWith(DeviceLocationFailure.denied),
    );
    expect(prompts, 0);
    await service.prepare();
    expect(prompts, 1);
  });
  test(
    'asks permission before checking GPS; granted permission is not asked again',
    () async {
      final events = <String>[];
      var granted = false;
      final service = DeviceLocationService(
        checkPermission: () async =>
            granted ? LocationPermission.whileInUse : LocationPermission.denied,
        requestPermission: () async {
          events.add('permission');
          granted = true;
          return LocationPermission.whileInUse;
        },
        serviceEnabled: () async {
          events.add('gps');
          return true;
        },
        currentPosition: () async {
          events.add('fix');
          return fix();
        },
      );
      await service.prepare();
      final position = await service.resolve();
      expect(events, ['permission', 'gps', 'gps', 'fix']);
      expect(position.accuracy, 5);
    },
  );

  for (final permission in [
    LocationPermission.denied,
    LocationPermission.deniedForever,
  ]) {
    test('$permission does not request a GPS fix', () async {
      final service = DeviceLocationService(
        checkPermission: () async => permission,
        requestPermission: () async => permission,
        serviceEnabled: () async => fail('Must not access GPS'),
        currentPosition: () async => fail('Must not request a position'),
      );
      await expectLater(
        service.resolve(),
        failsWith(
          permission == LocationPermission.deniedForever
              ? DeviceLocationFailure.deniedForever
              : DeviceLocationFailure.denied,
        ),
      );
    });
  }

  test('GPS disabled has a separate failure', () async {
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      android: false,
      serviceEnabled: () async => false,
      currentPosition: () async => fail('Must not request a position'),
    );
    await expectLater(
      service.resolve(),
      failsWith(DeviceLocationFailure.serviceDisabled),
    );
  });

  test(
    'Android: GPS o\'chiq bo\'lsa joylashuv so\'raladi (tizim yoqish oynasini '
    'chiqaradi); jim tekshiruv oyna ochmaydi',
    () async {
      var requests = 0;
      final service = DeviceLocationService(
        checkPermission: () async => LocationPermission.whileInUse,
        locationAccuracy: () async => LocationAccuracyStatus.precise,
        android: true,
        serviceEnabled: () async => false,
        currentPosition: () async {
          requests++;
          return fix();
        },
      );
      await expectLater(
        service.checkAccess(),
        failsWith(DeviceLocationFailure.serviceDisabled),
      );
      expect(requests, 0);
      final position = await service.resolve();
      expect(position.accuracy, 5);
      expect(requests, 1);
    },
  );

  test('Android: GPS yoqish rad etilsa serviceDisabled bo\'ladi', () async {
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      locationAccuracy: () async => LocationAccuracyStatus.precise,
      android: true,
      serviceEnabled: () async => false,
      currentPosition: () async =>
          throw const LocationServiceDisabledException(),
    );
    await expectLater(
      service.resolve().catchError(
        (Object error) =>
            throw DeviceLocationException(locationFailureOf(error)),
      ),
      failsWith(DeviceLocationFailure.serviceDisabled),
    );
  });

  test('taxminiy ruxsatda aniq joylashuv bir marta so\'raladi', () async {
    var now = DateTime(2026, 11, 20, 10);
    var precise = 0;
    var accuracy = LocationAccuracyStatus.reduced;
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      locationAccuracy: () async => accuracy,
      requestFullAccuracy: () async => precise++,
      serviceEnabled: () async => true,
      currentPosition: () async => fix(),
      now: () => now,
    );
    await service.prepare();
    await service.resolve();
    expect(precise, 1, reason: 'ketma-ket ikkinchi oyna chiqmaydi');
    await service.checkAccess();
    expect(precise, 1, reason: 'jim tekshiruv so\'ramaydi');
    now = now.add(const Duration(minutes: 11));
    await service.prepare();
    expect(precise, 2);
    accuracy = LocationAccuracyStatus.precise;
    now = now.add(const Duration(minutes: 11));
    await service.prepare();
    expect(precise, 2, reason: 'aniq ruxsat bo\'lsa so\'ralmaydi');
  });

  test('Android: taxminiy ruxsatda ruxsat qayta so\'raladi', () async {
    var prompts = 0;
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      requestPermission: () async {
        prompts++;
        return LocationPermission.whileInUse;
      },
      locationAccuracy: () async => LocationAccuracyStatus.reduced,
      android: true,
      serviceEnabled: () async => true,
    );
    await service.prepare();
    expect(prompts, 1);
  });

  test('yangi va aniq oxirgi joy bo\'lsa GPS kutilmaydi', () async {
    final now = DateTime(2026, 11, 27, 12);
    var fixes = 0;
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      locationAccuracy: () async => LocationAccuracyStatus.precise,
      serviceEnabled: () async => true,
      lastKnownPosition: () async => fix(
        timestamp: now.subtract(const Duration(seconds: 5)),
        accuracy: 12,
      ),
      currentPosition: () async {
        fixes++;
        return fix(timestamp: now);
      },
      now: () => now,
    );
    final position = await service.resolve();
    expect(position.accuracy, 12);
    expect(fixes, 0);
  });

  test('eski yoki noaniq oxirgi joy e\'tiborsiz — yangi GPS fix', () async {
    final now = DateTime(2026, 11, 27, 12);
    for (final last in [
      fix(timestamp: now.subtract(const Duration(minutes: 5)), accuracy: 10),
      fix(timestamp: now, accuracy: 800),
      null,
    ]) {
      var fixes = 0;
      final service = DeviceLocationService(
        checkPermission: () async => LocationPermission.whileInUse,
        locationAccuracy: () async => LocationAccuracyStatus.precise,
        serviceEnabled: () async => true,
        lastKnownPosition: () async => last,
        currentPosition: () async {
          fixes++;
          return fix(accuracy: 7);
        },
        now: () => now,
      );
      expect((await service.resolve()).accuracy, 7);
      expect(fixes, 1);
    }
  });

  testWidgets('GPS o\'chiq bo\'lsa (yoqish oynasi) 15 s emas, 45 s kutiladi', (
    tester,
  ) async {
    final pending = Completer<Position>();
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      locationAccuracy: () async => LocationAccuracyStatus.precise,
      android: true,
      serviceEnabled: () async => false,
      currentPosition: () => pending.future,
    );
    var failed = false;
    final result = service.resolve().catchError((Object _) {
      failed = true;
      return fix();
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(failed, isFalse, reason: 'foydalanuvchi oynani o\'qiyapti');
    await tester.pump(const Duration(seconds: 30));
    await result;
    expect(failed, isTrue);
    pending.complete(fix());
  });

  test('checkout and address form share a single in-flight fix', () async {
    final pending = Completer<Position>();
    var requests = 0;
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      serviceEnabled: () async => true,
      currentPosition: () {
        requests++;
        return pending.future;
      },
    );
    final first = service.resolve();
    final second = service.resolve();
    expect(identical(first, second), isTrue);
    pending.complete(fix());
    expect(await first, same(await second));
    expect(requests, 1);
  });

  test(
    'old coordinates are rejected while low accuracy remains explicit metadata',
    () {
      expect(
        () => validateFreshLocation(
          fix(timestamp: DateTime.now().subtract(const Duration(minutes: 2))),
        ),
        failsWith(DeviceLocationFailure.stale),
      );
      final approximate = fix(accuracy: 1000);
      validateFreshLocation(approximate);
      expect(approximate.accuracy, 1000);
    },
  );

  // Haqiqiy qurilmada native `timeLimit` 15 s; bu himoya chegarasi esa
  // undan 2 s ko'proq (soxta manbada native limit yo'q).
  testWidgets('one-shot GPS acquisition is bounded to 15 (+2) seconds', (
    tester,
  ) async {
    final pending = Completer<Position>();
    final service = DeviceLocationService(
      checkPermission: () async => LocationPermission.whileInUse,
      locationAccuracy: () async => LocationAccuracyStatus.precise,
      serviceEnabled: () async => true,
      currentPosition: () => pending.future,
    );
    final assertion = expectLater(
      service.resolve(),
      failsWith(DeviceLocationFailure.timeout),
    );
    await tester.pump();
    await tester.pump(
      DeviceLocationService.fixTimeout + const Duration(seconds: 2),
    );
    await assertion;
    pending.complete(fix());
  });
}
