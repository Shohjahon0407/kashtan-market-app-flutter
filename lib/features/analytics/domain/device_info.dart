import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/localization/locale_controller.dart';

/// Qurilma va ilova versiyasi — faollik hodisalari bilan birga yuboriladi
/// (`events/` tanasidagi `device`). Shaxsiy ma'lumot yo'q: model, OS, versiya.
/// Yuklanmaguncha `null` — hodisalar `device`siz ketadi.
final deviceInfoProvider =
    NotifierProvider<DeviceInfoController, Map<String, Object?>?>(
      DeviceInfoController.new,
    );

class DeviceInfoController extends Notifier<Map<String, Object?>?> {
  @override
  Map<String, Object?>? build() => null;

  Future<void> load() async {
    try {
      final info = await readDeviceInfo();
      if (!ref.mounted) return;
      String? locale;
      try {
        locale = ref.read(localeControllerProvider).code;
      } on Object {
        locale = null;
      }
      state = {...info, 'locale': ?locale};
    } on Object {
      // Plagin ishlamasa (test, noma'lum platforma) — hodisalar baribir ketadi.
    }
  }
}

Future<Map<String, Object?>> readDeviceInfo() async {
  final package = await PackageInfo.fromPlatform();
  final info = <String, Object?>{
    'platform': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
    'app_version': package.version,
    'build': package.buildNumber,
  };
  final plugin = DeviceInfoPlugin();
  if (kIsWeb) {
    final web = await plugin.webBrowserInfo;
    info['model'] = web.browserName.name;
  } else if (defaultTargetPlatform == TargetPlatform.android) {
    final android = await plugin.androidInfo;
    info['os_version'] = android.version.release;
    info['model'] = android.model;
    info['manufacturer'] = android.manufacturer;
  } else if (defaultTargetPlatform == TargetPlatform.iOS) {
    final ios = await plugin.iosInfo;
    info['os_version'] = ios.systemVersion;
    info['model'] = ios.utsname.machine;
    info['manufacturer'] = 'Apple';
  }
  return info;
}
