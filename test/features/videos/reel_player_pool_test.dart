import 'dart:async';
import 'dart:io';

import 'package:beshkashtan_customer/features/videos/data/video_cache.dart';
import 'package:beshkashtan_customer/features/videos/data/video_models.dart';
import 'package:beshkashtan_customer/features/videos/presentation/reel_player_pool.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Player yaratish/bo'shatishni sanaydigan soxta platforma.
class _FakePlatform extends VideoPlayerPlatform {
  int _nextId = 0;
  final Set<int> alive = {};
  final Map<int, StreamController<VideoEvent>> _events = {};

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _nextId++;
    alive.add(id);
    return id;
  }

  @override
  Future<int?> create(DataSource dataSource) async => createWithOptions(
    VideoCreationOptions(
      dataSource: dataSource,
      viewType: VideoViewType.textureView,
    ),
  );

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    // Yopilishi [dispose] da.
    // ignore: close_sinks
    final controller = _events[playerId] = StreamController<VideoEvent>();
    scheduleMicrotask(
      () => controller.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(seconds: 10),
          size: const Size(1080, 1920),
        ),
      ),
    );
    return controller.stream;
  }

  @override
  Future<void> dispose(int playerId) async {
    alive.remove(playerId);
    await _events.remove(playerId)?.close();
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

class _NoCache extends VideoCache {
  @override
  Future<File?> cachedFile(String url) async => null;

  @override
  void storeInBackground(String url) {}
}

StoreVideo _video(int i) => StoreVideo.fromJson({
  'id': 'v-$i',
  'video_url': 'https://cdn.example/v-$i.mp4',
  'title': 'Video $i',
  'store': {'id': 's', 'name': 'Xozmak', 'store_type': 'household'},
  'likes_count': 0,
  'comments_count': 0,
  'is_liked': false,
  'published_at': '2026-11-27T10:00:00Z',
});

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakePlatform platform;
  setUp(() {
    platform = _FakePlatform();
    VideoPlayerPlatform.instance = platform;
  });

  test(
    'release barcha player\'larni bo\'shatadi, resume qayta quradi',
    () async {
      var ready = 0;
      final pool = ReelPlayerPool(
        cache: _NoCache(),
        soundOn: () => false,
        onChanged: () {},
        onActiveReady: () => ready++,
      );
      addTearDown(pool.dispose);
      final items = [for (var i = 0; i < 5; i++) _video(i)];

      await pool.syncWindow(items, 2);
      await _settle();
      expect(platform.alive, hasLength(3));
      expect(pool.controllerFor('v-2')?.value.isInitialized, isTrue);

      await pool.release();
      await _settle();
      expect(platform.alive, isEmpty);
      expect(pool.controllerFor('v-2'), isNull);
      expect(pool.hasError('v-2'), isFalse);

      // Yashirin paytda sahifa almashsa ham player yaratilmaydi.
      await pool.syncWindow(items, 3);
      await _settle();
      expect(platform.alive, isEmpty);

      final before = ready;
      await pool.resume();
      await _settle();
      expect(platform.alive, hasLength(3));
      expect(pool.controllerFor('v-3')?.value.isInitialized, isTrue);
      expect(pool.controllerFor('v-1'), isNull);
      expect(ready, greaterThan(before));
    },
  );
}
