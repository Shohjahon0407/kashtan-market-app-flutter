import 'package:beshkashtan_customer/features/app_update/domain/app_update_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object> payload(int build) => {
    'enabled': true,
    'latest_build_number': build,
    'latest_version': '1.2.0',
    'store_url': androidStoreUrl,
  };
  test('only a strictly newer integer build offers an update', () {
    expect(AndroidAppRelease.parse(payload(4), 3)?.version, '1.2.0');
    for (final build in [2, 3]) {
      expect(AndroidAppRelease.parse(payload(build), 3), isNull);
    }
    for (final value in [
      null,
      <Object?>[],
      <String, Object?>{},
      {...payload(4), 'enabled': false},
      {...payload(4), 'latest_build_number': '4'},
      {...payload(4), 'latest_version': '  '},
      {...payload(4), 'store_url': 'https://evil.example/app'},
    ]) {
      expect(AndroidAppRelease.parse(value, 3), isNull);
    }
  });
  test('checks once per process/service and fails open', () async {
    var requests = 0;
    final service = AppUpdateService.android(
      enabled: true,
      readBuild: () async => '3',
      fetchRelease: () async {
        requests++;
        return payload(4);
      },
    );
    final results = await Future.wait([service.check(), service.check()]);
    expect(results.every((value) => value?.version == '1.2.0'), isTrue);
    expect(requests, 1);
    await service.check();
    expect(requests, 1);
    final failed = AppUpdateService.android(
      enabled: true,
      readBuild: () async => '3',
      fetchRelease: () async => throw Exception('offline/404/timeout'),
    );
    expect(await failed.check(), isNull);
    final disabled = AppUpdateService.android(
      enabled: false,
      readBuild: () async => throw StateError('must not read'),
      fetchRelease: () async => throw StateError('must not fetch'),
    );
    expect(await disabled.check(), isNull);
  });
  test('only native store releases are enabled', () {
    for (final platform in TargetPlatform.values) {
      expect(
        supportsStoreUpdate(release: true, web: false, platform: platform),
        platform == TargetPlatform.android || platform == TargetPlatform.iOS,
      );
      expect(
        supportsStoreUpdate(release: true, web: true, platform: platform),
        false,
      );
      expect(
        supportsStoreUpdate(release: false, web: false, platform: platform),
        false,
      );
    }
  });
  test(
    'Play app is preferred with browser fallback and safe failures',
    () async {
      const android = AndroidAppRelease(buildNumber: 4, version: '1.2.0');
      final urls = <Uri>[];
      expect(
        await openStoreUpdate(android, (uri) async {
          urls.add(uri);
          return uri.scheme == 'https';
        }),
        true,
      );
      expect(urls.map((url) => url.scheme), ['market', 'https']);
      urls.clear();
      expect(
        await openStoreUpdate(android, (uri) async {
          urls.add(uri);
          return true;
        }),
        true,
      );
      expect(urls.length, 1);
      expect(
        await openStoreUpdate(
          android,
          (_) async => throw Exception('no handler'),
        ),
        false,
      );
    },
  );

  group('App Store', () {
    String lookup(String version) =>
        '{"resultCount":1,"results":[{"version":"$version"}]}';

    test('faqat yangiroq versiya taklif qilinadi', () {
      for (final (store, installed, offered) in [
        ('1.1.13', '1.1.12', true),
        ('1.2', '1.1.12', true),
        ('1.10.0', '1.9.9', true),
        ('1.1.12', '1.1.12', false),
        // Apple tekshiruvchisi yangi versiyani ochadi, do'konda hali eskisi.
        ('1.1.7', '1.1.12', false),
      ]) {
        final release = IosAppRelease.parse(lookup(store), installed);
        expect(release?.version, offered ? store : null, reason: store);
      }
    });

    test('kutilmagan javobda taklif yo\u2018q', () async {
      for (final body in [
        '',
        'html',
        '{"resultCount":0,"results":[]}',
        '{"results":[{"version":5}]}',
        '{"results":[{"version":"beta"}]}',
        null,
      ]) {
        final service = AppUpdateService.ios(
          enabled: true,
          readVersion: () async => '1.1.12',
          fetchRelease: () async => body,
        );
        expect(await service.check(), isNull, reason: '$body');
      }
    });

    test('App Store ilovasi, ochilmasa sayt', () async {
      final urls = <Uri>[];
      await openStoreUpdate(const IosAppRelease(version: '1.1.13'), (
        uri,
      ) async {
        urls.add(uri);
        return uri.scheme == 'https';
      });
      expect(urls.map((url) => url.scheme), ['itms-apps', 'https']);
      expect(urls.last.toString(), iosStoreUrl);
    });
  });
}
