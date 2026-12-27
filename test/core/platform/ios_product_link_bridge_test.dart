import 'dart:io';

import 'package:beshkashtan_customer/core/platform/product_link_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const events = EventChannel('uz.beshkashtan.customer/product_link_events');
  const id = '0b6d3c1e-52a4-4f0e-9d1b-7a2c5e8f9a10';

  test('iPhone havolasidan mahsulot id\u2019si keladi', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (_, sink) {
          sink
            ..success(null)
            ..success(id);
        },
      ),
    );
    addTearDown(() => messenger.setMockStreamHandler(events, null));

    const bridge = IosProductLinkBridge();
    expect(await bridge.productIds.first, id);
    expect(await bridge.takeInstallReferrer(), isNull);
  });

  test('iOS loyihasi shu kanal va domenni biladi', () {
    final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(swift, contains(events.name));
    expect(
      File('ios/Runner/Runner.entitlements').readAsStringSync(),
      contains('<string>applinks:api.beshkashtan.uz</string>'),
    );
  });
}
