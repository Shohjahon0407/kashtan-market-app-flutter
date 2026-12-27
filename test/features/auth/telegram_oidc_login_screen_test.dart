import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/platform/external_app_launcher.dart';
import 'package:beshkashtan_customer/core/platform/sms_autofill_service.dart';
import 'package:beshkashtan_customer/core/platform/telegram_login_bridge.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_api.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/data/telegram_oauth_client.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/presentation/screens/phone_screen.dart';
import 'package:beshkashtan_customer/features/auth/presentation/widgets/phone_field.dart';
import 'package:beshkashtan_customer/features/recommendations/domain/interaction_tracker.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_recommendations_api.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _NoopSmsAutofill implements SmsAutofillService {
  @override
  Stream<String> get codes => const Stream.empty();

  @override
  Future<void> start({required SmsAutofillMode mode}) async {}

  @override
  Future<void> stop() async {}
}

class _FakeBridge implements TelegramLoginBridge {
  final _controller = StreamController<Uri>.broadcast();

  @override
  bool get isSupported => true;

  @override
  String get platform => 'android';

  @override
  Stream<Uri> get redirects => _controller.stream;

  @override
  Future<List<String>> signingCerts() async => const [
    'FB8F7AF2566110302266727B71731F65E1AA6E10E9621183784A73EAF609BC05',
  ];

  @override
  Future<TelegramWebLoginResult> webLogin({
    required Uri authUrl,
    required Uri redirectUri,
  }) async => const TelegramWebLoginUnavailable();

  void emit(String url) => _controller.add(Uri.parse(url));

  Future<void> close() => _controller.close();
}

const _state = '0123456789abcdef0123456789abcdef';
const _redirect = 'https://app3811465245-login.tg.dev/tglogin';
final _tgLink = Uri.parse('tg://resolve?domain=oauth&startapp=abc');

final _start = TelegramLoginStart(
  state: _state,
  crossappUrl: Uri.parse('https://oauth.telegram.org/crossapp?client_id=1'),
  authUrl: Uri.parse('https://oauth.telegram.org/auth?client_id=1'),
  redirectUri: Uri.parse(_redirect),
);

const _user = AuthUser(
  id: 'u-1',
  phoneNumber: '+998901234567',
  firstName: 'Ali',
  lastName: '',
  role: UserRole.customer,
  isPhoneVerified: true,
  requiresOnboarding: false,
  missingFields: [],
);

void main() {
  late _MockAuthApi api;
  late _FakeBridge bridge;
  late List<Uri> launched;
  late InteractionTracker tracker;

  Future<void> pumpLogin(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    api = _MockAuthApi();
    bridge = _FakeBridge();
    addTearDown(bridge.close);
    launched = [];
    when(
      () => api.sendOtp(any()),
    ).thenAnswer((_) async => const SendOtpResult(smsAppHash: false));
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
    ).thenAnswer(
      (_) async => const VerifyOtpResult(
        access: 'a',
        refresh: 'r',
        user: _user,
        isNewUser: true,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
        authApiProvider.overrideWithValue(api),
        smsAutofillServiceProvider.overrideWithValue(_NoopSmsAutofill()),
        telegramLoginBridgeProvider.overrideWithValue(bridge),
        telegramAppLinkResolverProvider.overrideWithValue((_) async => _tgLink),
        externalAppLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return true;
        }),
        recommendationsApiProvider.overrideWithValue(FakeRecommendationsApi()),
      ],
    );
    addTearDown(container.dispose);
    tracker = container.read(interactionTrackerProvider);
    final router = GoRouter(
      initialLocation: Routes.authPhone,
      routes: [
        GoRoute(path: Routes.authPhone, builder: (_, _) => const PhoneScreen()),
        GoRoute(
          path: Routes.home,
          builder: (_, _) => const Scaffold(body: Text('home')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('uz'),
          supportedLocales: const [Locale('uz')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  AppLocalizations l10n(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(PhoneScreen)));

  testWidgets('raqamsiz «Telegram orqali kirish» → Telegram → ilovaga kiradi', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.byType(PhoneField), findsNothing);
    final telegram = find.byKey(const ValueKey('auth-telegram-login'));
    final phone = find.byKey(const ValueKey('auth-by-phone'));
    expect(
      tester.getBottomLeft(telegram).dy,
      lessThan(tester.getTopLeft(phone).dy),
    );
    expect(find.byKey(const ValueKey('auth-telegram-continue')), findsNothing);

    await tapKey(tester, 'auth-telegram-login');
    expect(tracker.pending.single['props'], {'button': 'login_telegram'});

    verify(
      () => api.startTelegramLogin(
        platform: 'android',
        signingCerts: const [
          'FB8F7AF2566110302266727B71731F65E1AA6E10E9621183784A73EAF609BC05',
        ],
      ),
    ).called(1);
    expect(launched, [_tgLink]);
    expect(find.text(l10n(tester).authTelegramLoginHint), findsOneWidget);

    bridge.emit('$_redirect?code=tg-code');
    await tester.pumpAndSettle();

    verify(
      () => api.completeTelegramLogin(loginState: _state, code: 'tg-code'),
    ).called(1);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('server xatosi tugma ostida ko‘rinadi', (tester) async {
    await pumpLogin(tester);
    when(
      () => api.startTelegramLogin(
        platform: any(named: 'platform'),
        signingCerts: any(named: 'signingCerts'),
      ),
    ).thenThrow(const AuthCodeFailure('', AuthErrorCode.telegramUnavailable));

    await tapKey(tester, 'auth-telegram-login');

    expect(launched, isEmpty);
    expect(
      find.text(l10n(tester).authErrorTelegramUnavailable),
      findsOneWidget,
    );
  });

  testWidgets('rad etilgan qaytish — tushunarli xabar, kirish yo‘q', (
    tester,
  ) async {
    await pumpLogin(tester);
    await tapKey(tester, 'auth-telegram-login');

    bridge.emit('$_redirect?error=access_denied');
    await tester.pumpAndSettle();

    expect(find.text(l10n(tester).authTelegramLoginCancelled), findsOneWidget);
    expect(find.text('home'), findsNothing);
  });

  testWidgets('SMS kod ekranidan ham Telegram orqali kirish mumkin', (
    tester,
  ) async {
    await pumpLogin(tester);
    expect(find.byType(PhoneField), findsNothing);
    await tester.tap(find.byKey(const ValueKey('auth-by-phone')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(PhoneField),
        matching: find.byType(TextField),
      ),
      '90 123 45 67',
    );
    await tester.pump();
    await tapKey(tester, 'auth-prompt-continue');
    expect(find.byKey(const ValueKey('auth-otp-telegram')), findsNothing);

    await tapKey(tester, 'auth-otp-telegram-login');
    bridge.emit('$_redirect?code=tg-code');
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });
}
