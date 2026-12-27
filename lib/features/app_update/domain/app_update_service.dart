import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_endpoints.dart';
import '../../../core/network/network_providers.dart';

const androidStoreUrl =
    'https://play.google.com/store/apps/details?id=uz.beshkashtan.customer';

const iosStoreUrl = 'https://apps.apple.com/app/id6831259775';

/// App Store'dagi haqiqiy versiya: Apple yangisini chiqargan zahoti o'zi
/// ko'rinadi, serverda hech narsa yozish shart emas.
const iosStoreLookupUrl =
    'https://itunes.apple.com/lookup?id=6831259775&country=uz';

sealed class AppRelease {
  const AppRelease({required this.version});
  final String version;

  /// Do'kon ilovasi, keyin brauzer.
  List<Uri> get storeUris;
}

class AndroidAppRelease extends AppRelease {
  const AndroidAppRelease({required this.buildNumber, required super.version});
  final int buildNumber;

  /// Market scheme prefers the store app. Devices without Play use HTTPS.
  @override
  List<Uri> get storeUris => [
    Uri.parse('market://details?id=uz.beshkashtan.customer'),
    Uri.parse(androidStoreUrl),
  ];

  static AndroidAppRelease? parse(Object? value, int installedBuild) {
    if (value is! Map || value['enabled'] != true) return null;
    final build = value['latest_build_number'];
    final version = value['latest_version'];
    if (build is! int ||
        build <= installedBuild ||
        build <= 0 ||
        version is! String ||
        version.trim().isEmpty ||
        value['store_url'] != androidStoreUrl) {
      return null;
    }
    return AndroidAppRelease(buildNumber: build, version: version.trim());
  }
}

class IosAppRelease extends AppRelease {
  const IosAppRelease({required super.version});

  @override
  List<Uri> get storeUris => [
    Uri.parse('itms-apps://itunes.apple.com/app/id6831259775'),
    Uri.parse(iosStoreUrl),
  ];

  /// Apple javobni `text/javascript` qilib beradi — satr ham qabul qilinadi.
  static IosAppRelease? parse(Object? value, String installedVersion) {
    final body = value is String ? jsonDecode(value) : value;
    final results = body is Map ? body['results'] : null;
    final app = results is List && results.isNotEmpty ? results.first : null;
    final version = app is Map ? app['version'] : null;
    if (version is! String) return null;
    final latest = _numbers(version);
    final installed = _numbers(installedVersion);
    if (latest == null || installed == null) return null;
    for (var i = 0; i < 3; i++) {
      if (latest[i] != installed[i]) {
        return latest[i] > installed[i]
            ? IosAppRelease(version: version.trim())
            : null;
      }
    }
    return null;
  }

  static List<int>? _numbers(String version) {
    final match = RegExp(
      r'^(\d+)\.(\d+)(?:\.(\d+))?$',
    ).firstMatch(version.trim());
    if (match == null) return null;
    return [for (var i = 1; i <= 3; i++) int.parse(match.group(i) ?? '0')];
  }
}

bool supportsStoreUpdate({
  required bool release,
  required bool web,
  required TargetPlatform platform,
}) =>
    release &&
    !web &&
    (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

/// Memoized for this process only. Resume does not repeat the check/offer.
class AppUpdateService {
  AppUpdateService({required this.enabled, required this.load});

  AppUpdateService.android({
    required bool enabled,
    required Future<String> Function() readBuild,
    required Future<Object?> Function() fetchRelease,
  }) : this(
         enabled: enabled,
         load: () async {
           final build = int.tryParse(await readBuild());
           if (build == null || build <= 0) return null;
           return AndroidAppRelease.parse(await fetchRelease(), build);
         },
       );

  AppUpdateService.ios({
    required bool enabled,
    required Future<String> Function() readVersion,
    required Future<Object?> Function() fetchRelease,
  }) : this(
         enabled: enabled,
         load: () async {
           final installed = await readVersion();
           return IosAppRelease.parse(await fetchRelease(), installed);
         },
       );

  final bool enabled;
  final Future<AppRelease?> Function() load;
  Future<AppRelease?>? _check;

  Future<AppRelease?> check() => _check ??= _load();
  Future<AppRelease?> _load() async {
    if (!enabled) return null;
    try {
      return await load();
    } catch (_) {
      // Optional check fails open: no snackbar, logout or navigation.
      return null;
    }
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  final enabled = supportsStoreUpdate(
    release: kReleaseMode,
    web: kIsWeb,
    platform: defaultTargetPlatform,
  );
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return AppUpdateService.ios(
      enabled: enabled,
      readVersion: () async => (await PackageInfo.fromPlatform()).version,
      fetchRelease: _fetchAppStoreRelease,
    );
  }
  return AppUpdateService.android(
    enabled: enabled,
    readBuild: () async => (await PackageInfo.fromPlatform()).buildNumber,
    fetchRelease: () => ref.read(apiClientProvider).get(Api.androidAppRelease),
  );
});

/// Alohida `Dio`: Apple'ga token yoki qurilma sarlavhalari ketmaydi.
Future<Object?> _fetchAppStoreRelease() async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  try {
    return (await dio.get<Object?>(iosStoreLookupUrl)).data;
  } finally {
    dio.close();
  }
}

typedef UpdateUrlLauncher = Future<bool> Function(Uri uri);

Future<bool> openStoreUpdate(
  AppRelease release,
  UpdateUrlLauncher launch,
) async {
  for (final uri in release.storeUris) {
    try {
      if (await launch(uri)) return true;
    } catch (_) {
      /* Try browser fallback. */
    }
  }
  return false;
}

final updateUrlLauncherProvider = Provider<UpdateUrlLauncher>(
  (ref) => (uri) async {
    if (uri.scheme == 'market') {
      return await const MethodChannel(
            'uz.beshkashtan.customer/app_update',
          ).invokeMethod<bool>('openGooglePlay') ??
          false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  },
);
