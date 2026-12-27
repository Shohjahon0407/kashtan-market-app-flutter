import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

/// Havolani tashqi ilovada ochadi; `false` — umuman ochilmadi.
typedef ExternalAppLauncher = Future<bool> Function(Uri uri);

/// Avval shu havolani ochadigan ILOVA (masalan, `t.me` → Telegram), u yo'q
/// bo'lsa tizim tanlovi/brauzer (Telegram'ni o'rnatishni taklif qiladi).
Future<bool> launchPreferringApp(Uri uri) async {
  try {
    if (await url_launcher.launchUrl(
      uri,
      mode: url_launcher.LaunchMode.externalNonBrowserApplication,
    )) {
      return true;
    }
  } on Exception {
    // Mos ilova yo'q yoki platforma rejimni qo'llamaydi — brauzerga o'tamiz.
  }
  try {
    return await url_launcher.launchUrl(
      uri,
      mode: url_launcher.LaunchMode.externalApplication,
    );
  } on Exception {
    return false;
  }
}

/// Alohida provider — testda fake bilan almashtiriladi.
final externalAppLauncherProvider = Provider<ExternalAppLauncher>(
  (ref) => launchPreferringApp,
);
