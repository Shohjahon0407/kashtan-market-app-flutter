import 'dart:async';

import 'package:beshkashtan_customer/core/localization/locale_controller.dart';
import 'package:beshkashtan_customer/core/network/api_failure.dart';
import 'package:beshkashtan_customer/core/network/network_providers.dart';
import 'package:beshkashtan_customer/core/storage/prefs_store.dart';
import 'package:beshkashtan_customer/core/storage/secure_token_store.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_api.dart';
import 'package:beshkashtan_customer/features/auth/data/auth_models.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_controller.dart';
import 'package:beshkashtan_customer/features/auth/domain/auth_state.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthApi extends Mock implements AuthApi {}

/// Android keystore buzilganda flutter_secure_storage shunday yiqiladi.
class _BrokenTokenStore implements TokenStore {
  _BrokenTokenStore({this.readsFail = false, this.writesFail = false});
  final bool readsFail;
  final bool writesFail;
  PlatformException get _error => PlatformException(code: 'keystore');

  @override
  Future<String?> readAccess() async => readsFail ? throw _error : 'acc';

  @override
  Future<String?> readRefresh() async => readsFail ? throw _error : 'ref';

  @override
  Future<void> save({required String access, required String refresh}) async {
    if (writesFail) throw _error;
  }

  @override
  Future<void> saveAccess(String access) async {
    if (writesFail) throw _error;
  }

  @override
  Future<void> clear() async {}
}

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

Future<(ProviderContainer, _MockAuthApi)> _setup(TokenStore tokens) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await PrefsStore.load();
  final api = _MockAuthApi();
  final container = ProviderContainer(
    overrides: [
      prefsStoreProvider.overrideWithValue(prefs),
      tokenStoreProvider.overrideWithValue(tokens),
      authApiProvider.overrideWithValue(api),
      onAfterLoginProvider.overrideWith((ref) => () async {}),
    ],
  );
  addTearDown(container.dispose);
  return (container, api);
}

void main() {
  test('editing the phone discards a late OTP response', () async {
    final (container, api) = await _setup(InMemoryTokenStore());
    final response = Completer<SendOtpResult>();
    when(() => api.sendOtp(any())).thenAnswer((_) => response.future);
    final auth = container.read(authControllerProvider.notifier);
    final sending = auth.sendCode('901234567');
    auth.editPhone();
    response.complete(const SendOtpResult(smsAppHash: false));
    await sending;
    expect(
      container.read(authControllerProvider).status,
      AuthStatus.unauthenticated,
    );
  });

  test('failed Telegram token write unblocks cold start', () async {
    final (container, api) = await _setup(_BrokenTokenStore(writesFail: true));
    final me = Completer<AuthUser>();
    when(api.me).thenAnswer((_) => me.future);
    when(
      () => api.completeTelegramLogin(loginState: 'state', code: 'code'),
    ).thenAnswer(
      (_) async => const VerifyOtpResult(
        access: 'a',
        refresh: 'r',
        user: _user,
        isNewUser: false,
      ),
    );
    final auth = container.read(authControllerProvider.notifier);
    final restoring = auth.restoreSession();
    await Future<void>.delayed(Duration.zero);
    await expectLater(
      auth.completeTelegramLogin(loginState: 'state', code: 'code'),
      throwsA(isA<UnknownFailure>()),
    );
    me.complete(_user);
    await restoring;
    expect(
      container.read(authControllerProvider).status,
      AuthStatus.unauthenticated,
    );
  });

  test(
    'logout clears the cached profile even when token deletion fails',
    () async {
      final (container, api) = await _setup(_FailingClearStore());
      when(api.me).thenAnswer((_) async => _user);
      when(() => api.logout(any())).thenAnswer((_) async {});
      final auth = container.read(authControllerProvider.notifier);
      await auth.restoreSession();
      final prefs = container.read(prefsStoreProvider);
      expect(prefs.getString('auth.user_json'), isNotNull);
      await auth.logout();
      expect(prefs.getString('auth.user_json'), isNull);
      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
    },
  );

  test(
    'unreadable token storage opens the app as a guest, not a stuck splash',
    () async {
      final (container, _) = await _setup(_BrokenTokenStore(readsFail: true));
      await container.read(authControllerProvider.notifier).restoreSession();
      expect(
        container.read(authControllerProvider).status,
        AuthStatus.unauthenticated,
      );
    },
  );

  test('token write failure after verify returns to the OTP step', () async {
    final (container, api) = await _setup(_BrokenTokenStore(writesFail: true));
    when(
      () => api.sendOtp(any()),
    ).thenAnswer((_) async => const SendOtpResult(smsAppHash: false));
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
    final auth = container.read(authControllerProvider.notifier);
    await auth.sendCode('901234567');
    await auth.verifyCode('482913');
    final state = container.read(authControllerProvider);
    expect(state.status, AuthStatus.codeSent);
    expect(state.failure, isA<UnknownFailure>());
  });

  test(
    'resend DRF throttle moves the resend timer and keeps the reason',
    () async {
      final (container, api) = await _setup(InMemoryTokenStore());
      when(
        () => api.sendOtp(any()),
      ).thenAnswer((_) async => const SendOtpResult(smsAppHash: false));
      final auth = container.read(authControllerProvider.notifier);
      await auth.sendCode('901234567');
      when(() => api.sendOtp(any())).thenThrow(
        const ThrottledFailure('slow down', retryAfter: Duration(seconds: 45)),
      );
      final before = DateTime.now();
      await auth.resendCode();
      final state = container.read(authControllerProvider);
      expect(state.failure, isA<ThrottledFailure>());
      expect(
        state.resendAvailableAt!.isBefore(
          before.add(const Duration(seconds: 44)),
        ),
        isFalse,
      );
    },
  );
}

class _FailingClearStore extends _BrokenTokenStore {
  @override
  Future<void> clear() async => throw _error;
}
