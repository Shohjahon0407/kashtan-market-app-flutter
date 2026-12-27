import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/platform/external_app_launcher.dart';
import 'package:beshkashtan_customer/core/platform/sms_autofill_service.dart';
import 'package:beshkashtan_customer/core/routing/routes.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_api.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/presentation/screens/phone_screen.dart';
import 'package:beshkashtan_customer/features/auth/presentation/widgets/otp_code_field.dart';
import 'package:beshkashtan_customer/features/auth/presentation/widgets/phone_field.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthApi extends Mock implements AuthApi {}

class _FakeSmsAutofill implements SmsAutofillService {
  final _controller = StreamController<String>.broadcast();
  final started = <SmsAutofillMode>[];
  int stopCount = 0;

  @override
  Stream<String> get codes => _controller.stream;

  @override
  Future<void> start({required SmsAutofillMode mode}) async =>
      started.add(mode);

  @override
  Future<void> stop() async => stopCount++;

  Future<void> close() => _controller.close();
}

const _user = AuthUser(
  id: 'u-1',
  phoneNumber: '+998901234567',
  firstName: '',
  lastName: '',
  role: UserRole.customer,
  isPhoneVerified: true,
  requiresOnboarding: false,
  missingFields: [],
);

final _telegramUrl = Uri.parse(
  'https://t.me/beshkashtan_bot?start=login_0123456789abcdef0123456789abcdef',
);

void main() {
  late _MockAuthApi api;
  late _FakeSmsAutofill autofill;
  late List<Uri> launched;
  late bool launchResult;
  String? clipboardText;

  Future<void> pumpLogin(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PrefsStore.load();
    api = _MockAuthApi();
    autofill = _FakeSmsAutofill();
    addTearDown(autofill.close);
    launched = [];
    launchResult = true;
    clipboardText = null;
    when(
      () => api.sendOtp(any()),
    ).thenAnswer((_) async => const SendOtpResult(smsAppHash: false));
    when(
      () => api.requestTelegramOtp(any()),
    ).thenAnswer((_) async => TelegramOtpResult(telegramUrl: _telegramUrl));
    when(
      () => api.verifyOtp(
        normalizedPhone: any(named: 'normalizedPhone'),
        code: any(named: 'code'),
      ),
    ).thenAnswer(
      (_) async => const VerifyOtpResult(
        access: 'a',
        refresh: 'r',
        user: _user,
        isNewUser: false,
      ),
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') {
          return clipboardText == null ? null : {'text': clipboardText};
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        prefsStoreProvider.overrideWithValue(prefs),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
        authApiProvider.overrideWithValue(api),
        smsAutofillServiceProvider.overrideWithValue(autofill),
        externalAppLauncherProvider.overrideWithValue((uri) async {
          launched.add(uri);
          return launchResult;
        }),
      ],
    );
    addTearDown(container.dispose);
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

  Future<void> enterPhone(WidgetTester tester, {bool bot = true}) async {
    expect(find.byType(PhoneField), findsNothing);
    await tester.tap(
      find.byKey(ValueKey(bot ? 'auth-telegram-login' : 'auth-by-phone')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(PhoneField),
        matching: find.byType(TextField),
      ),
      '90 123 45 67',
    );
    await tester.pump();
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

  testWidgets('telefon ekranidan Telegram: havola ochiladi, SMS tinglanmaydi', (
    tester,
  ) async {
    await pumpLogin(tester);
    await enterPhone(tester);

    await tapKey(tester, 'auth-telegram-continue');

    verify(() => api.requestTelegramOtp('+998901234567')).called(1);
    verifyNever(() => api.sendOtp(any()));
    expect(launched, [_telegramUrl]);
    expect(find.byType(OtpCodeField), findsOneWidget);
    expect(
      find.text(l10n(tester).authOtpSubtitleTelegram('+998 90 123 45 67')),
      findsOneWidget,
    );
    expect(autofill.started, isEmpty, reason: 'Telegram kanalida SMS yo‘q');
    expect(find.byKey(const ValueKey('auth-otp-sms')), findsOneWidget);

    await tapKey(tester, 'auth-telegram-open');
    expect(launched, [_telegramUrl, _telegramUrl]);
  });

  testWidgets('«Kodni qo‘yish» buferdagi koddan kiradi', (tester) async {
    await pumpLogin(tester);
    await enterPhone(tester);
    await tapKey(tester, 'auth-telegram-continue');
    clipboardText =
        'Besh Kashtan ilovasiga kirish kodi: 654321\n\nKodni hech kimga aytmang';

    await tapKey(tester, 'auth-otp-paste');

    verify(
      () => api.verifyOtp(normalizedPhone: '+998901234567', code: '654321'),
    ).called(1);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('buferda kod yo‘q yoki Telegram ochilmadi — xabar', (
    tester,
  ) async {
    await pumpLogin(tester);
    await enterPhone(tester);
    launchResult = false;
    await tapKey(tester, 'auth-telegram-continue');
    expect(find.text(l10n(tester).authTelegramOpenFailed), findsOneWidget);

    clipboardText = 'salom';
    await tapKey(tester, 'auth-otp-paste');
    expect(find.text(l10n(tester).authOtpPasteEmpty), findsOneWidget);
    verifyNever(
      () => api.verifyOtp(
        normalizedPhone: any(named: 'normalizedPhone'),
        code: any(named: 'code'),
      ),
    );
  });

  testWidgets('SMS kod ekranidan «SMS kelmadimi?» → Telegram, qaytish SMS', (
    tester,
  ) async {
    await pumpLogin(tester);
    await enterPhone(tester, bot: false);
    await tapKey(tester, 'auth-prompt-continue');
    expect(autofill.started, hasLength(1));

    await tapKey(tester, 'auth-otp-telegram');

    expect(launched, [_telegramUrl]);
    expect(autofill.stopCount, greaterThanOrEqualTo(1));
    expect(find.byKey(const ValueKey('auth-otp-paste')), findsOneWidget);

    await tapKey(tester, 'auth-otp-sms');
    verify(() => api.sendOtp('+998901234567')).called(2);
    expect(find.byKey(const ValueKey('auth-otp-telegram')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-otp-paste')), findsNothing);
  });

  testWidgets('bot o‘chiq: telefon ekranida tushunarli xato', (tester) async {
    await pumpLogin(tester);
    when(
      () => api.requestTelegramOtp(any()),
    ).thenThrow(const AuthCodeFailure('', AuthErrorCode.telegramUnavailable));
    await enterPhone(tester);

    await tapKey(tester, 'auth-telegram-continue');

    expect(launched, isEmpty);
    expect(find.byType(OtpCodeField), findsNothing);
    expect(
      find.text(l10n(tester).authErrorTelegramUnavailable),
      findsOneWidget,
    );
  });

  group('extractOtpCode', () {
    test('toza kod, bo‘shliqli kod va butun xabar', () {
      expect(extractOtpCode('123456'), '123456');
      expect(extractOtpCode(' 123 456 '), '123456');
      expect(
        extractOtpCode('Besh Kashtan ilovasiga kirish kodi: 987654\nKodni'),
        '987654',
      );
    });

    test('6 xonali kod bo‘lmasa null', () {
      expect(extractOtpCode(null), isNull);
      expect(extractOtpCode(''), isNull);
      expect(extractOtpCode('12345'), isNull);
      expect(extractOtpCode('+998901234567'), isNull);
    });
  });
}
