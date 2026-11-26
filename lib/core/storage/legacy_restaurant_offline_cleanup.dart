import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Olib tashlangan "internetsiz restoran menyusi" telefonda qoldirgan
/// papkalar: menyu JSON'i (`restaurant_offline_v1`) va yuklab olingan
/// rasmlar (`restaurant_images_v1`, 5000 tagacha fayl).
///
/// Ilova har ishga tushganda tekshiriladi; papka yo'q bo'lsa hech narsa
/// qilmaydi. Xato bo'lsa jim o'tadi — ilova ishiga ta'sir qilmaydi.
Future<void> deleteLegacyRestaurantOfflineData() async {
  if (kIsWeb || Platform.environment['FLUTTER_TEST'] == 'true') return;
  try {
    final base = await getApplicationSupportDirectory();
    for (final name in const [
      'restaurant_offline_v1',
      'restaurant_images_v1',
    ]) {
      final dir = Directory('${base.path}/$name');
      if (dir.existsSync()) await dir.delete(recursive: true);
    }
  } on Object {
    // Best-effort tozalash.
  }
}
