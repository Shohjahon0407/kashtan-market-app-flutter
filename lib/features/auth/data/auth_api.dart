import '../../../core/config/api_endpoints.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_failure.dart';
import 'auth_models.dart';

/// Auth endpointlari — 1 metod = 1 endpoint, ichida shart yo'q.
///
/// Barcha metodlar [ApiFailure] tashlaydi (ApiClient kafolati).
/// `client_type: customer` MAJBURIY yuboriladi — busiz backend header'dan
/// taxmin qiladi.
class AuthApi {
  const AuthApi(this._client);

  final ApiClient _client;

  static const String _clientType = 'customer';

  /// SMS kod yuborish.
  ///
  /// Javobda `{success, message, phone_number, client_type, sms_app_hash,
  /// resend_after_seconds, expires_in_seconds}` bor; `otp_length` YO'Q
  /// ([OtpPolicy.codeLength]). `sms_app_hash` SMS autofill rejimini,
  /// `resend_after_seconds`/`expires_in_seconds` esa OTP taymerlarini
  /// belgilaydi. Javob kutilmagan shaklda kelsa autofill 1-tap rejimida,
  /// taymerlar [OtpPolicy] qiymatlarida qoladi, login esa baribir ishlayveradi.
  Future<SendOtpResult> sendOtp(String normalizedPhone) async {
    final data = await _client.post(
      Api.sendOtp,
      body: {'phone_number': normalizedPhone, 'client_type': _clientType},
    );
    if (data is! Map<String, dynamic>) {
      return const SendOtpResult(smsAppHash: false);
    }
    return SendOtpResult.fromJson(data);
  }

  /// Kodni Telegram'dagi @beshkashtan_bot orqali olish havolasi.
  ///
  /// Bot o'chiq bo'lsa server `503 telegram_unavailable` qaytaradi —
  /// mijoz SMS bilan kiraveradi.
  Future<TelegramOtpResult> requestTelegramOtp(String normalizedPhone) async {
    final data = await _client.post(
      Api.telegramOtp,
      body: {'phone_number': normalizedPhone, 'client_type': _clientType},
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('telegram-otp javobi obyekt emas');
    }
    return TelegramOtpResult.fromJson(data);
  }

  /// «Telegram orqali kirish» (OpenID Connect) — 1-qadam. [platform]:
  /// `android` (BotFather’da ro‘yxatdan o‘tgan ilova). [signingCerts] —
  /// ilova imzosi: server shu bo‘yicha qaytish domenini tanlaydi. Usul o‘chiq
  /// bo‘lsa server `503 telegram_unavailable` qaytaradi.
  Future<TelegramLoginStart> startTelegramLogin({
    required String platform,
    List<String> signingCerts = const [],
  }) async {
    final data = await _client.post(
      Api.telegramLoginStart,
      body: {'platform': platform, 'signing_certs': signingCerts},
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed(
        'telegram-login/start javobi obyekt emas',
      );
    }
    return TelegramLoginStart.fromJson(data);
  }

  /// 2-qadam: Telegram qaytargan `code` → `verify-otp` bilan bir xil javob
  /// (raqamni Telegram tasdiqlagan, SMS kodi yo‘q).
  Future<VerifyOtpResult> completeTelegramLogin({
    required String loginState,
    required String code,
  }) async {
    final data = await _client.post(
      Api.telegramLoginComplete,
      body: {'state': loginState, 'code': code},
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed(
        'telegram-login/complete javobi obyekt emas',
      );
    }
    return VerifyOtpResult.fromJson(data);
  }

  /// Kodni tekshirish. Yangi foydalanuvchini backend o'zi yaratadi.
  Future<VerifyOtpResult> verifyOtp({
    required String normalizedPhone,
    required String code,
  }) async {
    final data = await _client.post(
      Api.verifyOtp,
      body: {
        'phone_number': normalizedPhone,
        'otp_code': code,
        'client_type': _clientType,
      },
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('verify-otp javobi obyekt emas');
    }
    return VerifyOtpResult.fromJson(data);
  }

  /// Joriy foydalanuvchi (auth shakli — TEKIS, verify'dagi nested emas).
  Future<AuthUser> me() async {
    final data = await _client.get(Api.authMe);
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('auth/me javobi obyekt emas');
    }
    return AuthUser.fromMeFlat(data);
  }

  Future<AuthUser> updateName({
    required String firstName,
    required String lastName,
  }) async {
    final data = await _client.patch(
      Api.profile,
      body: {'first_name': firstName, 'last_name': lastName},
    );
    if (data is! Map<String, dynamic>) {
      throw const UnknownFailure.malformed('profile javobi obyekt emas');
    }
    return AuthUser.fromMeFlat(data);
  }

  /// Hisobni o'chirishni tasdiqlash uchun SMS kod so'raydi.
  /// Server qorovullari (faol buyurtma, kuryer hisobi) shu yerda ishlaydi.
  Future<void> requestDeleteAccountOtp() async {
    await _client.post(Api.deleteAccountRequestOtp);
  }

  /// Kodni tasdiqlab hisobni butunlay yopadi. Xato bo'lsa ApiFailure —
  /// logoutdan farqli: bu yerda xato YUTILMAYDI, hisob o'chmagan bo'lishi mumkin.
  Future<void> deleteAccount(String otpCode) async {
    await _client.post(Api.deleteAccount, body: {'otp_code': otpCode});
  }

  /// Refresh tokenni blacklist'ga qo'shadi. Xato tashlamaydi —
  /// logout har doim lokal darajada muvaffaqiyatli yakunlanishi kerak.
  Future<void> logout(String? refreshToken) async {
    try {
      await _client.post(
        Api.logout,
        body: refreshToken == null || refreshToken.isEmpty
            ? const <String, dynamic>{}
            : {'refresh': refreshToken},
      );
    } on ApiFailure {
      // Server sessiyani bekor qila olmasa ham lokal chiqish davom etadi.
    }
  }
}
