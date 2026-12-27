import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../data/video_cache.dart';
import '../data/video_models.dart';
import '../domain/reel_gesture_math.dart';

/// Reels uchun player oynasi: faol video ± 1 ta controller tirik, qolgani
/// bo'shatiladi. Home lentasi va Videolar tabi bitta mantiqni ishlatadi.
///
/// UI'ga bog'liq emas: `onChanged` — controller tayyor/xato bo'lganda
/// `setState`, `onActiveReady` — markazdagi video initialize bo'lganda
/// (chaqiruvchi o'z shartlari bilan `play` qiladi).
class ReelPlayerPool {
  ReelPlayerPool({
    required this.cache,
    required this.soundOn,
    required this.onChanged,
    required this.onActiveReady,
  });

  final VideoCache cache;
  final bool Function() soundOn;
  final VoidCallback onChanged;
  final VoidCallback onActiveReady;

  final Map<String, VideoPlayerController> _controllers = {};
  final Map<String, String> _urls = {};
  final Set<String> _errors = {};
  final Set<String> _initializing = {};
  List<StoreVideo> _items = const [];
  int _center = 0;
  bool _disposed = false;

  /// Tarmoqdan (keshsiz) o'ynayotgan videolar — faqat ular keshlanishi mumkin.
  final Set<String> _streaming = {};

  /// Faol video shu muddat ko'rilgandan keyingina diskka yoziladi.
  static const cacheAfter = Duration(seconds: 8);
  Timer? _cacheTimer;

  /// [release] dan keyin [resume] chaqirilguncha yangi player yaratilmaydi.
  bool _released = false;

  /// Sekin tarmoqda initialize cheksiz osilib qolmasin.
  static const initializeTimeout = Duration(seconds: 20);

  VideoPlayerController? controllerFor(String id) => _controllers[id];
  bool hasError(String id) => _errors.contains(id);
  Iterable<VideoPlayerController> get controllers => _controllers.values;

  /// Oyna markazini [center]ga ko'chiradi: keraksiz controller'lar
  /// bo'shatiladi, yetishmayotganlari (avval AKTIV, keyin keyingisi, oxirida
  /// oldingisi — `calculateReelPlayerWindow`) yaratiladi.
  Future<void> syncWindow(List<StoreVideo> items, int center) async {
    if (_disposed || items.isEmpty) return;
    _items = items;
    _center = center.clamp(0, items.length - 1);
    if (_released) return;
    final orderedIndexes = calculateReelPlayerWindow(
      center: _center,
      itemCount: items.length,
    );
    final desired = <String>{
      for (final index in orderedIndexes) items[index].id,
    };
    final obsolete = _controllers.keys
        .where((id) => !desired.contains(id))
        .toList();
    for (final id in obsolete) {
      final controller = _controllers.remove(id);
      _urls.remove(id);
      if (controller != null) {
        await controller.pause();
        await controller.dispose();
      }
    }

    for (final index in orderedIndexes) {
      final video = items[index];
      final existing = _controllers[video.id];
      if (existing != null && _urls[video.id] != video.videoUrl) {
        _controllers.remove(video.id);
        _urls.remove(video.id);
        _errors.remove(video.id);
        await existing.pause();
        await existing.dispose();
      }
      if (_controllers.containsKey(video.id) ||
          _initializing.contains(video.id) ||
          _errors.contains(video.id)) {
        continue;
      }
      _initializing.add(video.id);
      VideoPlayerController? controller;
      // Initialize paytida [release] bo'lsa, bu player tashlanadi; [resume]
      // esa `_initializing` tufayli uni o'tkazib yuborgan bo'lishi mumkin —
      // tugagach oyna qayta tekshiriladi.
      var resync = false;
      try {
        final cachedFile = await cache.cachedFile(video.videoUrl);
        if (_disposed || _released || !_isDesired(video.id)) continue;
        controller = cachedFile != null
            ? VideoPlayerController.file(cachedFile)
            : VideoPlayerController.networkUrl(Uri.parse(video.videoUrl));
        if (cachedFile == null) {
          _streaming.add(video.id);
        } else {
          _streaming.remove(video.id);
        }
        _controllers[video.id] = controller;
        _urls[video.id] = video.videoUrl;
        await controller.initialize().timeout(initializeTimeout);
        if (_disposed || _controllers[video.id] != controller) {
          await controller.dispose();
          resync = true;
          continue;
        }
        // Keshga yozish bu yerda EMAS: ilgari oynadagi 3 ta videoning har biri
        // (ko'rilmagan qo'shnilar ham) stream bilan parallel to'liq qayta
        // yuklanardi — bitta reel uchun 45–90 MB. Endi faqat faol video,
        // [cacheAfter] ko'rilgach va Wi-Fi'da (`_scheduleActiveCache`).
        await controller.setLooping(true);
        await controller.setVolume(soundOn() ? 1 : 0);
        // Yuqoridagi ikki await paytida ham ekran yopilgan bo'lishi mumkin.
        if (_disposed || _controllers[video.id] != controller) {
          resync = true;
          continue;
        }
        onChanged();
        // Aktiv video tayyor bo'lishi bilan darhol o'ynaydi. Keyingi/oldingi
        // controllerlar tayyor bo'lishini kutmaydi.
        if (index == _center) onActiveReady();
      } on Object {
        final owned =
            controller == null || _controllers[video.id] == controller;
        if (owned) {
          if (controller != null) {
            _controllers.remove(video.id);
            _urls.remove(video.id);
          }
          await controller?.dispose();
          _errors.add(video.id);
        } else {
          // Oyna yoki [release] olib tashlagan player — video xatosi emas.
          await controller.dispose();
          resync = true;
        }
        if (!_disposed) onChanged();
      } finally {
        _initializing.remove(video.id);
        if (resync && !_disposed && !_released && _isDesired(video.id)) {
          unawaited(Future<void>(() => syncWindow(_items, _center)));
        }
      }
    }
    if (!_disposed && !_released) {
      onActiveReady();
      _scheduleActiveCache();
    }
  }

  /// Faol video [cacheAfter] davomida faol qolsa, uni diskka yozadi (keyingi
  /// safar va oflaynda fayldan o'ynaydi). Varaqlab o'tilgan videolar
  /// yuklanmaydi — mobil internet tejaladi.
  void _scheduleActiveCache() {
    _cacheTimer?.cancel();
    if (_items.isEmpty) return;
    final video = _items[_center.clamp(0, _items.length - 1)];
    if (!_streaming.contains(video.id)) return;
    _cacheTimer = Timer(cacheAfter, () {
      if (_disposed || _released) return;
      final current = _items.isEmpty
          ? null
          : _items[_center.clamp(0, _items.length - 1)];
      final controller = _controllers[video.id];
      if (current?.id != video.id ||
          controller == null ||
          !controller.value.isInitialized ||
          !_streaming.contains(video.id)) {
        return;
      }
      cache.storeInBackground(video.videoUrl);
    });
  }

  /// Ekran ko'rinmay qolganda (boshqa tab, ilova fonda) barcha player'lar
  /// bo'shatiladi: pauzadagi 3 ta player ham arzon telefonda xotira va
  /// apparat dekoderini band qilib turadi. Ko'rilgan video diskda keshda
  /// qoladi, [resume] uni tezda qayta ochadi.
  Future<void> release() async {
    if (_disposed || _released) return;
    _released = true;
    _cacheTimer?.cancel();
    final controllers = _controllers.values.toList();
    _controllers.clear();
    _urls.clear();
    _errors.clear();
    onChanged();
    // Avval hammasi bir zumda to'xtaydi (ovoz qolmasin), keyin bo'shatiladi.
    for (final controller in controllers) {
      unawaited(controller.pause());
    }
    for (final controller in controllers) {
      await controller.dispose();
    }
  }

  /// [release] dan keyin oynani qayta quradi (faol video tayyor bo'lganda
  /// `onActiveReady`).
  Future<void> resume() async {
    if (_disposed || !_released) return;
    _released = false;
    if (_items.isNotEmpty) await syncWindow(_items, _center);
  }

  bool _isDesired(String videoId) {
    for (var index = _center - 1; index <= _center + 1; index++) {
      if (index >= 0 && index < _items.length && _items[index].id == videoId) {
        return true;
      }
    }
    return false;
  }

  /// Initialize bo'lgan bo'lsa o'ynatadi; aks holda tayyor bo'lganda
  /// `onActiveReady` chaqiriladi.
  void play(String id) {
    final controller = _controllers[id];
    if (controller?.value.isInitialized ?? false) unawaited(controller!.play());
  }

  void pauseAll({String? exceptId}) {
    for (final entry in _controllers.entries) {
      if (entry.key != exceptId && entry.value.value.isPlaying) {
        unawaited(entry.value.pause());
      }
    }
  }

  Future<void> setVolume(bool on) async {
    for (final controller in _controllers.values) {
      await controller.setVolume(on ? 1 : 0);
    }
  }

  /// Xato bo'lgan videoni qayta yuklaydi (oyna o'zgarmaydi).
  Future<void> retry(String id) async {
    _errors.remove(id);
    final old = _controllers.remove(id);
    _urls.remove(id);
    if (old != null) await old.dispose();
    if (_disposed) return;
    onChanged();
    await syncWindow(_items, _center);
  }

  void dispose() {
    _disposed = true;
    _cacheTimer?.cancel();
    for (final controller in _controllers.values) {
      unawaited(controller.dispose());
    }
    _controllers.clear();
    _urls.clear();
    _initializing.clear();
  }
}
