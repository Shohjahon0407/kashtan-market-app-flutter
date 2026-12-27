import 'package:beshkashtan_customer/core/platform/telegram_login_bridge.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('uz.beshkashtan.customer/telegram_login');
  const bridge = IosTelegramLoginBridge();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final authUrl = Uri.parse('https://oauth.telegram.org/auth?client_id=1');
  final redirect = Uri.parse('https://app1234567890-login.tg.dev');

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<TelegramWebLoginResult> open() =>
      bridge.webLogin(authUrl: authUrl, redirectUri: redirect);

  test('oynaga kirish manzili va qaytish domeni beriladi', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return '$redirect/?code=abc';
    });

    final result = await open();

    expect(calls.single.method, 'webLogin');
    expect(calls.single.arguments, {
      'url': '$authUrl',
      'host': 'app1234567890-login.tg.dev',
      'path': '/',
    });
    expect(
      (result as TelegramWebLoginRedirected).uri.queryParameters['code'],
      'abc',
    );
  });

  test('yopilgan oyna — bekor, boshqa xato — oyna yo‘q', () async {
    for (final (code, matcher) in [
      ('cancelled', isA<TelegramWebLoginCancelled>()),
      ('unavailable', isA<TelegramWebLoginUnavailable>()),
      ('failed', isA<TelegramWebLoginUnavailable>()),
    ]) {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: code),
      );
      expect(await open(), matcher, reason: code);
    }
  });

  test('native qism yo‘q bo‘lsa yiqilmaydi', () async {
    expect(await open(), isA<TelegramWebLoginUnavailable>());
    expect(await bridge.signingCerts(), isEmpty);
  });
}
