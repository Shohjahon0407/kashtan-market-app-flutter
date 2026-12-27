import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/platform/sms_autofill_service.dart';
import '../../../core/storage/account_scope.dart';
import '../../../core/storage/json_disk_cache.dart';
import '../../../core/storage/secure_token_store.dart';
import '../data/auth_api.dart';
import '../data/auth_models.dart';
import 'auth_state.dart';
import 'uzbek_phone.dart';

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider)),
);

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Push device kabi authenticated resurslarni token o'chirilishidan oldin
/// deaktivatsiya qilish hook'i. Root container concrete implementatsiya beradi.
/// Chiqish jarayoni ketyaptimi — profil tugmasi o'chiq turadi va spinner
/// ko'rsatadi (AuthState'da ataylab copyWith yo'q, shuning uchun alohida).
final logoutBusyProvider = NotifierProvider<LogoutBusyController, bool>(
  LogoutBusyController.new,
);

class LogoutBusyController extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final onBeforeLogoutProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// JWT saqlangandan keyin guest resurslarni userga bog‘lash hook'i.
final onAfterLoginProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// Auth holat mashinasi.
///
/// Navigatsiya QILMAYDI — router `authControllerProvider` ni kuzatib,
/// redirect orqali o'zi yo'naltiradi (faqat deklarativ navigatsiya).
class AuthController extends Notifier<AuthState> {
  static const String _kUserJson = 'auth.user_json';
  int _sessionRevision = 0;

  @override
  AuthState build() {
    // Eski appdagi xato takrorlanmaydi: build() ichida side-effect yo'q.
    // Sessiya tekshiruvi main.dart'dan `restoreSession()` bilan chaqiriladi.
    return const AuthState.unauthenticated();
  }

  TokenStore get _tokens => ref.read(tokenStoreProvider);
  AuthApi get _api => ref.read(authApiProvider);

  // ── Sessiya tiklash (boot) ─────────────────────────────────────────────────

  /// `runApp` dan keyin bir marta chaqiriladi.
  ///
  /// Siyosat (eski appning eng to'g'ri qarori): faqat 401 sessiyani o'chiradi.
  /// Tarmoq yo'qligi yoki 5xx — saqlangan sessiya bilan davom etamiz,
  /// foydalanuvchi ilovani offline ham ocha oladi.
  static const _checkingTimeout = Duration(seconds: 3);

  Future<void> restoreSession() async {
    final revision = ++_sessionRevision;
    // `main()` bu metodni runApp'dan oldin chaqiradi. Holatni birinchi awaitdan
    // OLDIN o'zgartirish router va startup intro guest Home'ga muddatidan oldin
    // o'tib ketmasligini kafolatlaydi.
    state = const AuthState.checking();
    final String? access;
    final String? refresh;
    try {
      access = await _tokens.readAccess();
      refresh = await _tokens.readRefresh();
    } on Object {
      // Xavfsiz ombor o'qilmadi (masalan Android keystore backup'dan keyin
      // buzilgan). Splash'da abadiy qolmaslik uchun mehmon sifatida ochamiz.
      if (ref.mounted && revision == _sessionRevision) {
        state = const AuthState.unauthenticated();
      }
      return;
    }
    if (!ref.mounted || revision != _sessionRevision) return;
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      state = const AuthState.unauthenticated();
      return;
    }

    // Kesh qilingan user bilan darhol authenticated — UI kutmaydi.
    final cached = _loadCachedUser();
    state = cached != null
        ? AuthState.authenticated(cached)
        : const AuthState.checking();

    // Keshlangan user bo'lmasa ekran `checking` da qoladi — shuning uchun
    // TAYMAUT: 3 soniyadan keyin ilova baribir ochiladi (mehmon ko'rinishi),
    // `me()` esa fonda davom etadi. Ilgari bu joy sekin tarmoqda splash'da
    // 60 soniyagacha ushlab turardi.
    Timer? checkingTimer;
    if (cached == null) {
      checkingTimer = Timer(_checkingTimeout, () {
        if (ref.mounted &&
            revision == _sessionRevision &&
            state.isCheckingSession) {
          state = const AuthState.unauthenticated();
        }
      });
    }

    try {
      final user = await _api.me();
      checkingTimer?.cancel();
      if (!ref.mounted || revision != _sessionRevision) return;
      try {
        await _saveCachedUser(user);
      } on Object {
        // Kesh ixtiyoriy: sessiya server tomonidan tasdiqlangan.
      }
      if (!ref.mounted || revision != _sessionRevision) return;
      state = AuthState.authenticated(user);
      try {
        await ref.read(onAfterLoginProvider)();
      } on Object {
        // Guest savat merge yordamchi amal: secure storage yoki tarmoqdagi
        // noodatiy xato valid JWT sessiyasini bekor qilmasligi kerak.
        // Token saqlanadi va startup/resume/checkout oldidan qayta uriniladi.
      }
      if (!ref.mounted || revision != _sessionRevision) return;
    } on UnauthorizedFailure {
      if (!ref.mounted || revision != _sessionRevision) return;
      // Transient refresh endi NetworkFailure/ServerFailure sifatida keladi.
      // Bu branch faqat refresh token yoki yangilangan access aniq rad
      // etilganda ishlaydi.
      await _clearLocal();
      if (ref.mounted && revision == _sessionRevision) {
        state = const AuthState.unauthenticated();
      }
    } on Object {
      // ApiFailure (offline / 5xx) yoki kutilmagan lokal xato — sessiya
      // saqlanadi. Ilgari ApiFailure bo'lmagan xato `checking` holatini
      // tashlab ketib, keshsiz qurilmada splash'da qotib qolardi.
      if (!ref.mounted || revision != _sessionRevision) return;
      if (cached != null) {
        state = AuthState.authenticated(cached);
      } else {
        // Token bor lekin user keshi yo'q va server ham javob bermadi —
        // ehtiyotkor yo'l: sessiyani saqlab, keshsiz authenticated bo'lmaymiz.
        state = const AuthState.unauthenticated();
      }
    } finally {
      checkingTimer?.cancel();
    }
  }

  // ── OTP oqimi ──────────────────────────────────────────────────────────────

  /// 9 lokal raqam qabul qiladi, normallashtiradi va kod yuboradi.
  Future<void> sendCode(String localDigits) async {
    final normalized = UzbekPhone.normalize(localDigits);
    if (normalized == null) {
      // UI ham validatsiya qiladi; bu backstop. `phone_number` maydoni
      // failure_l10n da authErrorInvalidPhone ga map qilinadi.
      state = const AuthState.unauthenticated(
        failure: ValidationFailure('', {'phone_number': []}),
      );
      return;
    }
    await _sendTo(normalized);
  }

  /// OTP ekranidagi "qayta yuborish".
  Future<void> resendCode() async {
    final phone = state.phone;
    if (!UzbekPhone.isNormalized(phone)) {
      state = const AuthState.unauthenticated();
      return;
    }
    await _sendTo(phone!);
  }

  Future<void> _sendTo(String normalizedPhone) async {
    final revision = ++_sessionRevision;
    // Oldingi codeSentAt va muddatlar saqlanadi: resend muvaffaqiyatsiz
    // chiqsa countdown noldan boshlanmasligi kerak (eski app xatosi).
    final samePhone = state.phone == normalizedPhone;
    state = AuthState(
      status: AuthStatus.sendingCode,
      phone: normalizedPhone,
      codeSentAt: samePhone ? state.codeSentAt : null,
      resendAvailableAt: samePhone ? state.resendAvailableAt : null,
      codeExpiresAt: samePhone ? state.codeExpiresAt : null,
    );
    try {
      final result = await _api.sendOtp(normalizedPhone);
      if (!ref.mounted || revision != _sessionRevision) return;
      // Autofill rejimini SERVER aytadi: SMS'da Retriever hash'i bo'lsa
      // 0-tap, aks holda tizim oynasi. Ilovani yangilash shart emas.
      ref
          .read(smsAutofillModeProvider.notifier)
          .applyServerHint(serverAppendsHash: result.smsAppHash);
      // Taymerlarni ham server aytadi; maydon kelmasa OtpPolicy.
      final sentAt = DateTime.now();
      state = AuthState(
        status: AuthStatus.codeSent,
        phone: normalizedPhone,
        codeSentAt: sentAt,
        resendAvailableAt: sentAt.add(
          result.resendAfter ?? OtpPolicy.resendCooldown,
        ),
        codeExpiresAt: sentAt.add(result.expiresIn ?? OtpPolicy.codeLifetime),
      );
    } on ApiFailure catch (failure) {
      if (!ref.mounted || revision != _sessionRevision) return;
      // Birinchi yuborishda telefon ekranida qolamiz; resend'da OTP
      // ekranida qolamiz — mavjud codeSentAt bo'yicha ajratamiz.
      final wasOnOtpScreen = state.codeSentAt != null;
      // Resend'dagi `429 otp_cooldown` yoki DRF throttle: taymer serverning
      // `retry_after` qiymatidan qayta boshlanadi, aks holda "qayta yuborish"
      // ochilib qolib, har bosish yana 429 olardi. `otp_hour_limit` ataylab
      // xato sifatida qoladi (taymer surilmaydi).
      final retryAfter = wasOnOtpScreen ? _cooldownRetryAfter(failure) : null;
      // Cooldown'ni taymerning o'zi tushuntiradi; throttle'da sababi ham
      // ko'rinib tursin.
      final timerExplains =
          failure is AuthCodeFailure &&
          failure.code == AuthErrorCode.otpCooldown;
      state = AuthState(
        status: wasOnOtpScreen
            ? AuthStatus.codeSent
            : AuthStatus.unauthenticated,
        phone: normalizedPhone,
        failure: retryAfter != null && timerExplains ? null : failure,
        codeSentAt: state.codeSentAt,
        resendAvailableAt: retryAfter == null
            ? state.resendAvailableAt
            : DateTime.now().add(retryAfter),
        codeExpiresAt: state.codeExpiresAt,
      );
    }
  }

  /// Kodni Telegram'dagi @beshkashtan_bot orqali olish.
  ///
  /// Server faqat bot havolasini beradi; kodni bot mijozning Telegram'dagi
  /// o'z raqamini tekshirgach chatga yuboradi va u oddiy [verifyCode] bilan
  /// tasdiqlanadi. [localDigits] — telefon ekranidan; `null` bo'lsa OTP
  /// ekranidagi joriy raqam. Muvaffaqiyatda `true` — ekran
  /// [AuthState.telegramUrl] ni ochadi.
  Future<bool> requestTelegramCode([String? localDigits]) async {
    final normalized = localDigits == null
        ? state.phone
        : UzbekPhone.normalize(localDigits);
    if (!UzbekPhone.isNormalized(normalized)) {
      state = const AuthState.unauthenticated(
        failure: ValidationFailure('', {'phone_number': []}),
      );
      return false;
    }
    final revision = ++_sessionRevision;
    final previous = state;
    // OTP ekranidan kelinsa uning taymerlari saqlanadi (xatoda qaytadi).
    final keep = previous.phone == normalized && previous.codeSentAt != null;
    state = AuthState(
      status: AuthStatus.sendingCode,
      phone: normalized,
      codeSentAt: keep ? previous.codeSentAt : null,
      resendAvailableAt: keep ? previous.resendAvailableAt : null,
      codeExpiresAt: keep ? previous.codeExpiresAt : null,
      channel: keep ? previous.channel : OtpChannel.sms,
      telegramUrl: keep ? previous.telegramUrl : null,
    );
    try {
      final result = await _api.requestTelegramOtp(normalized!);
      if (!ref.mounted || revision != _sessionRevision) return false;
      state = AuthState(
        status: AuthStatus.codeSent,
        phone: normalized,
        codeSentAt: DateTime.now(),
        // SMS'ga qaytish tugmasi uchun: server cooldown'i baribir umumiy.
        resendAvailableAt: keep ? previous.resendAvailableAt : null,
        channel: OtpChannel.telegram,
        telegramUrl: result.telegramUrl,
      );
      return true;
    } on ApiFailure catch (failure) {
      if (!ref.mounted || revision != _sessionRevision) return false;
      state = AuthState(
        status: keep ? AuthStatus.codeSent : AuthStatus.unauthenticated,
        phone: normalized,
        failure: failure,
        codeSentAt: keep ? previous.codeSentAt : null,
        resendAvailableAt: keep ? previous.resendAvailableAt : null,
        codeExpiresAt: keep ? previous.codeExpiresAt : null,
        channel: keep ? previous.channel : OtpChannel.sms,
        telegramUrl: keep ? previous.telegramUrl : null,
      );
      return false;
    }
  }

  /// Resend 429 javobidagi kutish vaqti (`otp_cooldown` yoki DRF throttle
  /// `Retry-After`), aks holda `null`.
  static Duration? _cooldownRetryAfter(ApiFailure failure) => switch (failure) {
    AuthCodeFailure(
      code: AuthErrorCode.otpCooldown,
      retryAfter: final Duration retryAfter,
    )
        when retryAfter > Duration.zero =>
      retryAfter,
    ThrottledFailure(retryAfter: final Duration retryAfter)
        when retryAfter > Duration.zero =>
      retryAfter,
    _ => null,
  };

  Future<void> verifyCode(String code) async {
    final phone = state.phone;
    if (!UzbekPhone.isNormalized(phone) ||
        code.length != OtpPolicy.codeLength) {
      return;
    }

    final revision = ++_sessionRevision;
    state = state.withStatus(AuthStatus.verifying);
    try {
      final result = await _api.verifyOtp(normalizedPhone: phone!, code: code);
      if (!ref.mounted || revision != _sessionRevision) return;
      await _openSession(result, revision);
    } on ApiFailure catch (failure) {
      if (!ref.mounted || revision != _sessionRevision) return;
      state = state.withStatus(AuthStatus.codeSent, failure: failure);
    } on Object {
      // Masalan token omboriga yozib bo'lmadi. `verifying` da qolsa yopish
      // tugmasi ham o'chiq bo'lib, ekran qotib qolardi.
      if (!ref.mounted || revision != _sessionRevision) return;
      state = state.withStatus(
        AuthStatus.codeSent,
        failure: const UnknownFailure(),
      );
    }
  }

  /// «Telegram orqali kirish» (OpenID Connect) yakuni: Telegram qaytargan
  /// [code] bilan sessiya ochadi — raqamni Telegram tasdiqlagan, SMS kodi yo‘q.
  ///
  /// Jarayon holatini `TelegramLoginController` ko‘rsatadi: xato shu yerdan
  /// [ApiFailure] bo‘lib chiqadi, auth holati esa o‘zgarmaydi.
  Future<void> completeTelegramLogin({
    required String loginState,
    required String code,
  }) async {
    if (state.isAuthenticated || state.isVerifying) return;
    final startedAt = _sessionRevision;
    final VerifyOtpResult result;
    try {
      result = await _api.completeTelegramLogin(
        loginState: loginState,
        code: code,
      );
    } on ApiFailure {
      rethrow;
    } on Object {
      // Javob shakli buzilgan (FormatException).
      throw const UnknownFailure.malformed('telegram-login/complete javobi');
    }
    if (!ref.mounted ||
        startedAt != _sessionRevision ||
        state.isAuthenticated ||
        state.isVerifying) {
      return;
    }
    // Revision tarmoq javobidan KEYIN oshiriladi: cold start'da parallel
    // `restoreSession` so‘rov davomida bekor qilinsa, kirish muvaffaqiyatsiz
    // chiqqanda ilova `checking` holatida qotib qolardi.
    final revision = ++_sessionRevision;
    try {
      await _openSession(result, revision);
    } on Object {
      // Masalan token omboriga yozib bo‘lmadi.
      if (ref.mounted &&
          revision == _sessionRevision &&
          state.isCheckingSession) {
        state = const AuthState.unauthenticated();
      }
      throw const UnknownFailure();
    }
  }

  /// Kirish tasdiqlandi (SMS kodi yoki Telegram): tokenlar, kesh va holat.
  Future<void> _openSession(VerifyOtpResult result, int revision) async {
    if (!ref.mounted || revision != _sessionRevision) return;
    await _tokens.save(access: result.access, refresh: result.refresh);
    if (!ref.mounted || revision != _sessionRevision) return;
    try {
      await ref.read(prefsStoreProvider).remove('auth.telegram_login.pending');
      await _saveCachedUser(result.user);
    } on Object {
      // Kesh ixtiyoriy: tokenlar saqlandi, sessiya haqiqiy.
    }
    if (!ref.mounted || revision != _sessionRevision) return;
    // Merge and queue ownership must see the authenticated account.
    state = AuthState.authenticated(result.user);
    try {
      // Sekin tarmoqda mehmon savatini birlashtirish 15–30 s olishi mumkin:
      // kirish oynasi shuncha aylanib turmasin. Birlashtirish fonda davom
      // etadi (checkout xuddi shu so'rovni kutadi), tugagach savatlar
      // yangilanadi.
      await ref
          .read(onAfterLoginProvider)()
          .timeout(const Duration(seconds: 3));
    } on Object {
      // Auth muvaffaqiyatli. Guest token saqlanadi va checkout/startupda
      // merge coordinator qayta urinadi.
    }
  }

  /// OTP ekranidan "raqamni o'zgartirish".
  void editPhone() {
    _sessionRevision++;
    state = const AuthState.unauthenticated();
  }

  // ── Chiqish ────────────────────────────────────────────────────────────────

  bool _loggingOut = false;

  Future<void> logout() async {
    // Qayta bosishlar parallel logout ochmasin.
    if (_loggingOut) return;
    _loggingOut = true;
    ref.read(logoutBusyProvider.notifier).set(true);
    _sessionRevision++;
    try {
      // Push tokenini bekor qilish access token'ni talab qiladi — shuning
      // uchun lokal tozalashdan OLDIN, lekin vaqt chegarasi bilan: server
      // sekin bo'lsa foydalanuvchi 45 s "hech narsa bo'lmayapti" deb
      // o'tirmasin. Ikkalasi ham best-effort.
      await _bestEffort(Future.sync(ref.read(onBeforeLogoutProvider)));
      await _bestEffort(() async {
        final refresh = await _tokens.readRefresh();
        if (ref.mounted) await _api.logout(refresh);
      }());
      if (!ref.mounted) return;
      await _clearLocal();
      if (ref.mounted) state = const AuthState.unauthenticated();
    } finally {
      _loggingOut = false;
      if (ref.mounted) ref.read(logoutBusyProvider.notifier).set(false);
    }
  }

  /// Har bir tarmoq qadami uchun chegara; testda qisqartiriladi.
  @visibleForTesting
  static Duration logoutStepTimeout = const Duration(seconds: 5);

  static Future<void> _bestEffort(Future<void> future) async {
    try {
      await future.timeout(logoutStepTimeout);
    } on Object {
      // Chiqish baribir lokal tozalash bilan yakunlanadi.
    }
  }

  // ── Hisobni o'chirish ──────────────────────────────────────────────────────

  /// Hisobni o'chirishni tasdiqlash uchun SMS kod so'raydi.
  ///
  /// Server qorovullari (faol buyurtma, kuryer hisobi) shu bosqichda ishlaydi,
  /// shuning uchun xato ATAYLAB yutilmaydi — chaqiruvchi uni ko'rsatadi.
  Future<void> requestDeleteAccountCode() => _api.requestDeleteAccountOtp();

  /// Kodni tasdiqlab hisobni o'chiradi va lokal ma'lumotlarni to'liq tozalaydi.
  ///
  /// Server muvaffaqiyat qaytarmasa hech narsa tozalanmaydi — foydalanuvchi
  /// hisobida qoladi va qayta urinishi mumkin.
  Future<void> deleteAccount(String otpCode) async {
    final owner = accountStorageKey(state.user?.id);
    await _api.deleteAccount(otpCode);
    _sessionRevision++;

    // Shu nuqtadan keyin hisob serverda o'chirilgan — lokal iz qolmasin.
    try {
      await ref.read(onBeforeLogoutProvider)();
    } on Object {
      // Push ro'yxatdan chiqishi bo'lmasa ham tozalash davom etadi.
    }
    // Har qadam alohida: bittasi (masalan, keystore) xato bersa ham qolganlari
    // bajariladi va ilova baribir "chiqilgan" holatga o'tadi — hisob
    // serverda allaqachon yo'q.
    Future<void> step(Future<void> Function() action) async {
      try {
        await action();
      } on Object {
        // Keyingi qadamga o'tiladi.
      }
    }

    await step(_clearLocal);
    await step(() => ref.read(prefsStoreProvider).clearAccountData(owner));
    await step(
      () => ref.read(guestCartTokenStoreProvider).clearGuestCartToken(),
    );
    await step(() => ref.read(prefsStoreProvider).clearSessionScoped());
    await step(() => ref.read(jsonDiskCacheProvider).clear());
    if (!ref.mounted) return;
    state = const AuthState.unauthenticated();
  }

  /// Murojaat yuborishda kontakt nomi bo'sh bo'lsa profilni yangilaydi.
  Future<AuthUser> updateName({
    required String firstName,
    required String lastName,
  }) async {
    final revision = _sessionRevision;
    final user = await _api.updateName(
      firstName: firstName.trim(),
      lastName: lastName.trim(),
    );
    if (!ref.mounted || _loggingOut || revision != _sessionRevision) {
      throw const CancelledFailure();
    }
    await _saveCachedUser(user);
    if (!ref.mounted || _loggingOut || revision != _sessionRevision) {
      throw const CancelledFailure();
    }
    state = AuthState.authenticated(user);
    return user;
  }

  /// Refresh ham o'lganda `AuthInterceptor` dan chaqiriladi.
  Future<void> expireSession() async {
    if (!state.isAuthenticated && !state.isCheckingSession) return;
    final revision = ++_sessionRevision;
    await _clearLocal();
    if (ref.mounted && revision == _sessionRevision) {
      state = const AuthState.unauthenticated();
    }
  }

  // ── Lokal kesh ─────────────────────────────────────────────────────────────

  AuthUser? _loadCachedUser() {
    final raw = ref.read(prefsStoreProvider).getString(_kUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return AuthUser.fromStorage(decoded);
    } on FormatException {
      return null;
    } on TypeError {
      // A stale profile from an older build may have the wrong field types.
      return null;
    }
  }

  Future<void> _saveCachedUser(AuthUser user) => ref
      .read(prefsStoreProvider)
      .setString(_kUserJson, jsonEncode(user.toJson()));

  Future<void> _clearLocal() async {
    // A keystore failure must not prevent independent profile cleanup.
    final prefs = ref.read(prefsStoreProvider);
    await Future.wait([
      _bestEffort(Future.sync(_tokens.clear)),
      _bestEffort(prefs.remove(_kUserJson)),
    ]);
  }
}
