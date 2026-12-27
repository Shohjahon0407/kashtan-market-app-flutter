import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ko'rilgan videolarning fayl keshi.
///
/// Oldindan HECH NARSA yuklanmaydi (egasining qarori) — faqat foydalanuvchi
/// ko'rgan video diskda qoladi va keyingi safar (shu jumladan oflaynda)
/// fayldan o'ynatiladi. Orqaga scroll qilganda ham qayta yuklanmaydi.
class VideoCache {
  static final _manager = CacheManager(
    Config(
      'bk_video_cache',
      stalePeriod: const Duration(days: 14),
      // Reel 22–47 MB: 40 ta fayl 1–2 GB bo'lardi. 12 ta ~300–500 MB.
      maxNrOfCacheObjects: 12,
    ),
  );

  /// Keshda bo'lsa fayl, bo'lmasa null (yuklab O'TIRMAYDI).
  Future<File?> cachedFile(String url) async {
    if (kIsWeb) return null;
    try {
      final info = await _manager.getFileFromCache(url);
      return info?.file;
    } on Object {
      return null;
    }
  }

  /// Ayni paytda yuklanayotgan URL'lar — bir video ikki marta yuklanmasin.
  final _inFlight = <String>{};

  /// Ko'rilayotgan videoni fonda keshga tushiradi — faqat Wi-Fi/Ethernet'da
  /// (mobil internetda stream'dan tashqari yana 20–50 MB yuklamaslik uchun)
  /// va bir vaqtda bittadan.
  void storeInBackground(String url) {
    if (kIsWeb || _inFlight.isNotEmpty || !_inFlight.add(url)) return;
    () async {
      try {
        final types = await Connectivity().checkConnectivity();
        final unmetered =
            types.contains(ConnectivityResult.wifi) ||
            types.contains(ConnectivityResult.ethernet);
        if (!unmetered) return;
        // downloadFile o'zi keshga yozadi; xatosi bizni qiziqtirmaydi.
        await _manager.downloadFile(url);
      } on Object {
        // Kesh — qo'shimcha qulaylik, xatosi o'ynatishga ta'sir qilmaydi.
      } finally {
        _inFlight.remove(url);
      }
    }();
  }
}

final videoCacheProvider = Provider<VideoCache>((ref) => VideoCache());
