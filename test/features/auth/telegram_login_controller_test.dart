import 'dart:async';
import 'dart:convert';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/platform/external_app_launcher.dart';
import 'package:beshkashtan_customer/core/platform/telegram_login_bridge.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_api.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/data/telegram_oauth_client.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/telegram_login_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _FakeBridge implements TelegramLoginBridge {
  _FakeBridge({this.isSupported = true});

  final _controller = StreamController<Uri>.broadcast();

  @override
  final bool isSupported;

  @override
  String get platform => 'android';

  @override
  Stream<Uri> get redirects => _controller.stream;

  @override
  Future<List<String>> signingCerts() async => const [
    'FB8F7AF2566110302266727B71731F65E1AA6E10E9621183784A73EAF609BC05',
  ];

  /// Ilova ichidagi kirish oynasi (iOS); standartda yo‘q (Android).
  TelegramWebLoginResult webResult = const TelegramWebLoginUnavailable();
  final webCalls = <(Uri, Uri)>[];

  @override
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  }) async {
    webCalls.add((authUrl, redirectUri));
    return webResult;
  }

  void emit(String url) => _controller.add(Uri.parse(url));

  Future<void> close() => _controller.close();
}

const _state = '0123456789abcdef0123456789abcdef';
const _redirect = 'https://app3811465245-login.tg.dev/tglogin';
final _tgLink = Uri.parse('tg://resolve?domain=oauth&startapp=abc');

final _start = TelegramLoginStart(
  state: _state,
  crossappUrl: Uri.parse(
    'https://oauth.telegram.org/crossapp?client_id=1&android_sdk=1',
  ),
  authUrl: Uri.parse('https://oauth.telegram.org/auth?client_id=1'),
  redirectUri: Uri.parse(_redirect),
);

const _user = AuthUser(
  id: 'u-1',
  phoneNumber: '+998901234567',
  firstName: 'Ali',
  lastName: 'Valiyev',
  role: UserRole.customer,
  isPhoneVerified: true,
  requiresOnboarding: false,
  missingFields: [],
);

const _result = VerifyOtpResult(
  access: 'acc',
  refresh: 'ref',
  user: _user,
  isNewUser: true,
);

const _pendingKey = 'auth.telegram_login.pending';

void main() {
  late _MockAuthApi api;
  late _FakeBridge bridge;
  late InMemoryTokenStore tokens;
  late PrefsStore prefs;
  late ProviderContainer container;
  late List<Uri> launched;
  late bool launchResult;
  late Uri? resolvedLink;

  Future<void> setUpContainer({
    bool supported = true,
    Map<String, Object> initialPrefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    prefs = await PrefsStore.load();
    api = _MockAuthApi();
    bridge = _FakeBridge(isSupported: supported);
    addTearDown(bridge.close);
    tokens = InMemoryTokenStore();
    launched = [];
    launchResult = true;
    resolvedLink = _tgLink;
    when(
      () => api.startTelegramLogin(
        platform: any(named: 'platform'),
        signingCerts: any(named: 'signingCerts'),
      ),
    ).thenAnswer((_) async => _start);
    when(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) async => _result);
    container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(tokens),
        authApiProvider.overrideWithValue(api),
        telegramLoginBridgeProvider.overrideWithValue(bridge),
        telegramAppLinkResolverProvider.overrideWithValue(
          (_) async => resolvedLink,
        ),
        externalAppLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return launchResult;
        }),
      ],
    );
    addTearDown(container.dispose);
  }

  TelegramLoginController controller() =>
      container.read(telegramLoginControllerProvider.notifier);
  TelegramLoginState login() => container.read(telegramLoginControllerProvider);

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('start: Telegram ilovasidagi tasdiq oynasi ochiladi', () async {
    await setUpContainer();

    await controller().start();

    verify(
      () => api.startTelegramLogin(
        platform: 'android',
        signingCerts: const [
          'FB8F7AF2566110302266727B71731F65E1AA6E10E9621183784A73EAF609BC05',
        ],
      ),
    ).called(1);
    expect(launched, [_tgLink]);
    expect(login().phase, TelegramLoginPhase.waiting);
    final pending = jsonDecode(prefs.getString(_pendingKey)!) as Map;
    expect(pending['state'], _state);
    expect(pending['redirect_uri'], _redirect);
  });

  test('crossapp olinmasa brauzerdagi sahifa ochiladi', () async {
    await setUpContainer();
    resolvedLink = null;

    await controller().start();

    expect(launched, [_start.authUrl]);
    expect(login().phase, TelegramLoginPhase.waiting);
  });

  group('Telegram o‘rnatilmagan, ilova ichidagi kirish oynasi (iOS)', () {
    Future<void> startWith(TelegramWebLoginResult result) async {
      await setUpContainer();
      launchResult = false;
      bridge.webResult = result;
      await controller().start();
    }

    test('Telegram ochilsa oyna ochilmaydi', () async {
      await setUpContainer();

      await controller().start();

      expect(bridge.webCalls, isEmpty);
    });

    test('tasdiqlansa kiradi, brauzer ochilmaydi', () async {
      await startWith(
        TelegramWebLoginRedirected(
          Uri.parse('$_redirect?code=web-code&state=$_state'),
        ),
      );

      expect(bridge.webCalls, [(_start.authUrl, _start.redirectUri)]);
      expect(launched, [_tgLink]);
      verify(
        () => api.completeTelegramLogin(loginState: _state, code: 'web-code'),
      ).called(1);
      expect(container.read(authControllerProvider).isAuthenticated, isTrue);
      expect(login().phase, TelegramLoginPhase.idle);
    });

    test('mijoz yopsa: bekor qilindi, urinish o‘chiriladi', () async {
      await startWith(const TelegramWebLoginCancelled());

      expect(login().notice, TelegramLoginNotice.cancelled);
      expect(login().isBusy, isFalse);
      expect(launched, [_tgLink]);
      expect(prefs.getString(_pendingKey), isNull);
    });

    test('boshqa urinish havolasi: xato, tugma qulflanib qolmaydi', () async {
      await startWith(
        TelegramWebLoginRedirected(
          Uri.parse('$_redirect?code=x&state=ffffffffffffffffffffffffffffffff'),
        ),
      );

      expect(login().isBusy, isFalse);
      expect(
        (login().failure! as AuthCodeFailure).code,
        AuthErrorCode.telegramLoginFailed,
      );
    });
  });

  test(
    'yo‘li bo‘sh qaytish manzili `/` bilan kelsa ham qabul qilinadi',
    () async {
      const root = 'https://app1234567890-login.tg.dev';
      await setUpContainer(
        initialPrefs: {
          _pendingKey: jsonEncode({'state': _state, 'redirect_uri': root}),
        },
      );

      await controller().handleRedirect(Uri.parse('$root/?code=ios-code'));

      verify(
        () => api.completeTelegramLogin(loginState: _state, code: 'ios-code'),
      ).called(1);
    },
  );

  test('Telegram ochilmadi: xabar, urinish o‘chiriladi', () async {
    await setUpContainer();
    launchResult = false;

    await controller().start();

    expect(login().notice, TelegramLoginNotice.openFailed);
    expect(login().phase, TelegramLoginPhase.idle);
    expect(prefs.getString(_pendingKey), isNull);
  });

  test('server o‘chiq (503): xato ko‘rsatiladi, Telegram ochilmaydi', () async {
    await setUpContainer();
    when(
      () => api.startTelegramLogin(
        platform: any(named: 'platform'),
        signingCerts: any(named: 'signingCerts'),
      ),
    ).thenThrow(const AuthCodeFailure('', AuthErrorCode.telegramUnavailable));

    await controller().start();

    expect(launched, isEmpty);
    expect(
      (login().failure! as AuthCodeFailure).code,
      AuthErrorCode.telegramUnavailable,
    );
  });

  test('platforma qo‘llamasa hech narsa qilmaydi', () async {
    await setUpContainer(supported: false);

    await controller().start();

    verifyNever(
      () => api.startTelegramLogin(
        platform: any(named: 'platform'),
        signingCerts: any(named: 'signingCerts'),
      ),
    );
    expect(login().phase, TelegramLoginPhase.idle);
  });

  test('qaytish havolasi: saqlangan state bilan kiradi', () async {
    await setUpContainer();
    await controller().start();

    bridge.emit('$_redirect?code=tg-code');
    await settle();
    await settle();

    verify(
      () => api.completeTelegramLogin(loginState: _state, code: 'tg-code'),
    ).called(1);
    final auth = container.read(authControllerProvider);
    expect(auth.isAuthenticated, isTrue);
    expect(auth.user!.phoneNumber, '+998901234567');
    expect(await tokens.readAccess(), 'acc');
    expect(login().phase, TelegramLoginPhase.idle);
    expect(prefs.getString(_pendingKey), isNull);
  });

  test('takror havola ikkinchi marta yuborilmaydi', () async {
    await setUpContainer();
    await controller().start();
    final gate = Completer<VerifyOtpResult>();
    when(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) => gate.future);

    bridge
      ..emit('$_redirect?code=tg-code')
      ..emit('$_redirect?code=tg-code');
    await settle();
    expect(login().phase, TelegramLoginPhase.completing);
    gate.complete(_result);
    await settle();
    await settle();

    verify(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    ).called(1);
  });

  test('begona, eski yoki boshqa urinish havolasi e’tiborsiz', () async {
    await setUpContainer();
    // Urinish yo‘q.
    await controller().handleRedirect(Uri.parse('$_redirect?code=x'));
    await controller().start();
    // Boshqa domen yoki yo‘l.
    await controller().handleRedirect(
      Uri.parse('https://evil.example/tglogin?code=x'),
    );
    await controller().handleRedirect(
      Uri.parse('https://app3811465245-login.tg.dev/other?code=x'),
    );
    // Boshqa urinishning state'i.
    await controller().handleRedirect(
      Uri.parse('$_redirect?code=x&state=ffffffffffffffffffffffffffffffff'),
    );

    verifyNever(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    );
    expect(login().phase, TelegramLoginPhase.waiting);
    expect(prefs.getString(_pendingKey), isNotNull);
  });

  test('mos state bilan kelgan havola qabul qilinadi', () async {
    await setUpContainer();
    await controller().start();

    await controller().handleRedirect(
      Uri.parse('$_redirect?code=tg-code&state=$_state'),
    );

    verify(
      () => api.completeTelegramLogin(loginState: _state, code: 'tg-code'),
    ).called(1);
  });

  test('Telegram’da rad etildi — xabar, server chaqirilmaydi', () async {
    await setUpContainer();
    await controller().start();

    await controller().handleRedirect(
      Uri.parse('$_redirect?error=access_denied'),
    );

    expect(login().notice, TelegramLoginNotice.cancelled);
    expect(prefs.getString(_pendingKey), isNull);
    verifyNever(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    );
  });

  test('server rad etsa xato ko‘rinadi, sessiya ochilmaydi', () async {
    await setUpContainer();
    await controller().start();
    when(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    ).thenThrow(const AuthCodeFailure('', AuthErrorCode.telegramPhoneNotUz));

    await controller().handleRedirect(Uri.parse('$_redirect?code=tg-code'));

    expect(
      (login().failure! as AuthCodeFailure).code,
      AuthErrorCode.telegramPhoneNotUz,
    );
    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    expect(await tokens.readAccess(), isNull);
  });

  test('cold start: diskdagi urinish bilan birinchi havola kiradi', () async {
    await setUpContainer(
      initialPrefs: {
        _pendingKey: jsonEncode({'state': _state, 'redirect_uri': _redirect}),
      },
    );

    controller().attach();
    bridge.emit('$_redirect?code=late-code');
    await settle();
    await settle();

    verify(
      () => api.completeTelegramLogin(loginState: _state, code: 'late-code'),
    ).called(1);
    expect(container.read(authControllerProvider).isAuthenticated, isTrue);
  });

  test('cold start: parallel restoreSession kirishni bekor qilmaydi', () async {
    await setUpContainer(
      initialPrefs: {
        _pendingKey: jsonEncode({'state': _state, 'redirect_uri': _redirect}),
      },
    );
    final gate = Completer<VerifyOtpResult>();
    when(
      () => api.completeTelegramLogin(
        loginState: any(named: 'loginState'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) => gate.future);

    final completing = controller().handleRedirect(
      Uri.parse('$_redirect?code=tg-code'),
    );
    await container.read(authControllerProvider.notifier).restoreSession();
    expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    gate.complete(_result);
    await completing;

    expect(container.read(authControllerProvider).isAuthenticated, isTrue);
  });

  test('dismiss xabarni tozalaydi, urinishni emas', () async {
    await setUpContainer();
    await controller().start();
    await controller().handleRedirect(
      Uri.parse('$_redirect?error=server_error'),
    );
    expect(
      (login().failure! as AuthCodeFailure).code,
      AuthErrorCode.telegramLoginFailed,
    );

    controller().dismiss();

    expect(login().failure, isNull);
    expect(login().phase, TelegramLoginPhase.idle);
  });

  group('parseTelegramAppLink', () {
    test('tg:// va t.me havolalari', () {
      expect(
        parseTelegramAppLink({
          'url': 'tg://resolve?domain=oauth&startapp=QXJ2',
        }),
        Uri.parse('tg://resolve?domain=oauth&startapp=QXJ2'),
      );
      expect(
        parseTelegramAppLink({
          'result': {'url': 'https://t.me/oauth?startapp=x'},
        }),
        Uri.parse('https://t.me/oauth?startapp=x'),
      );
    });

    test('xato yoki begona manzil — null', () {
      expect(parseTelegramAppLink({'error': 'Invalid redirect_uri'}), isNull);
      expect(parseTelegramAppLink({'url': 'https://evil.example/x'}), isNull);
      expect(parseTelegramAppLink({'url': 'intent://x'}), isNull);
      expect(parseTelegramAppLink('<html>'), isNull);
      expect(parseTelegramAppLink(null), isNull);
    });
  });

  group('TelegramLoginStart.fromJson', () {
    Map<String, dynamic> body() => {
      'success': true,
      'state': _state,
      'crossapp_url':
          'https://oauth.telegram.org/crossapp?client_id=1&android_sdk=1',
      'auth_url': 'https://oauth.telegram.org/auth?client_id=1&state=$_state',
      'redirect_uri': _redirect,
      'expires_in_seconds': 600,
    };

    test('to‘g‘ri javob', () {
      final start = TelegramLoginStart.fromJson(body());
      expect(start.state, _state);
      expect(start.crossappUrl.path, '/crossapp');
      expect(start.authUrl.path, '/auth');
      expect(start.redirectUri, Uri.parse(_redirect));
    });

    test('begona manzil yoki yaroqsiz state rad etiladi', () {
      for (final broken in <Map<String, dynamic>>[
        {...body(), 'crossapp_url': 'https://evil.example/crossapp'},
        {...body(), 'auth_url': 'http://oauth.telegram.org/auth'},
        {...body(), 'state': 'short'},
        {...body(), 'redirect_uri': 'http://app.tg.dev/tglogin'},
        {...body()}..remove('redirect_uri'),
      ]) {
        expect(
          () => TelegramLoginStart.fromJson(broken),
          throwsA(isA<UnknownFailure>()),
          reason: '$broken',
        );
      }
    });
  });
}
