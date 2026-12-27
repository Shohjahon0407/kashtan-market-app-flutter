import 'dart:convert';
import 'dart:io';

import 'package:beshkashtan_customer/core/ui/maps/neutral_map_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

/// 2x2 shaffof bo'lmagan PNG — bekor qilingan plitka 1x1 shaffof bo'ladi.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAFklEQVR4nGM8ERDAwMDAxMDAwMDAAAARggFsX6UrowAAAABJRU5ErkJggg==',
);

/// Haqiqiy lokal server: javob 400 ms kechikadi (sekin internet).
class _Http extends HttpOverrides {}

void main() {
  late HttpServer server;

  setUp(() async {
    final temp = Directory.systemTemp.createTempSync('map_tiles');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => temp.path,
        );
    addTearDown(() => temp.deleteSync(recursive: true));
    HttpOverrides.global = _Http();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      request.response
        ..headers.contentType = ContentType('image', 'png')
        ..add(_png);
      await request.response.close();
    });
  });

  tearDown(() async => server.close(force: true));

  Widget map({Key? key, bool fit = false}) {
    final controller = MapController();
    return MaterialApp(
      home: FlutterMap(
        key: key,
        mapController: controller,
        options: MapOptions(
          initialCenter: const LatLng(41.30, 69.60),
          initialZoom: 13.5,
          onMapReady: () => afterMapReady(() {
            if (!fit) return;
            controller.fitCamera(
              const CameraFit.coordinates(
                coordinates: [LatLng(41.30, 69.50), LatLng(41.29, 69.68)],
                padding: EdgeInsets.all(100),
              ),
            );
          }),
        ),
        children: [
          NeutralMapTiles(
            urlTemplate: 'http://127.0.0.1:${server.port}/{z}/{x}/{y}.png',
            userAgentPackageName: 'test',
          ),
        ],
      ),
    );
  }

  Future<(int, int)> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    final images = tester.widgetList<RawImage>(find.byType(RawImage));
    return (
      images.where((image) => image.image?.width == 2).length,
      images.where((image) => image.image?.width != 2).length,
    );
  }

  testWidgets('kamera moslashganda plitkalar ko\'rinadi', (tester) async {
    await tester.runAsync(() => tester.pumpWidget(map(fit: true)));
    final (loaded, blank) = await settle(tester);
    expect(loaded, greaterThan(0));
    expect(blank, 0);
  });

  testWidgets('xarita qayta qurilganda plitkalar shaffof qolmaydi', (
    tester,
  ) async {
    await tester.runAsync(() => tester.pumpWidget(map(key: const ValueKey(1))));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(() => tester.pumpWidget(map(key: const ValueKey(2))));
    final (loaded, blank) = await settle(tester);
    expect(loaded, greaterThan(0));
    expect(blank, 0);
  });
}
