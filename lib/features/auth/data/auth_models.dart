/// Auth wire modellari.
///
/// Parsing QAT'IY — eski appdagi 3-4 kalitli alias fallback'lar YO'Q.
/// Backend ikkita farqli shakl qaytaradi va bu farq ATAYLAB ikkita nomli
/// konstruktor bilan kodlangan:
///   - `verify-otp`: user `"user"` ichida, onboarding bayroqlari ILDIZDA
///   - `auth/me`  : user maydonlari ildizda TEKIS
library;

import '../../../core/network/api_failure.dart';
import '../../../core/network/json_read.dart';

/// Backenddagi `UserRoleChoices`.
enum UserRole {
  customer('customer'),
  admin('admin'),
  manager('manager'),
  courier('courier'),
  unknown('');

  const UserRole(this.wire);

  final String wire;

  static UserRole fromWire(String? value) {
    for (final role in UserRole.values) {
      if (role.wire == value) return role;
    }
    return UserRole.unknown;
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.phoneNumber,
    required this.firstName,
    required this.lastName,
    required this.role,
    required this.isPhoneVerified,
    required this.requiresOnboarding,
    required this.missingFields,
  });

  /// `verify-otp` konverti: `{..., "user": {...}, "requires_onboarding": ...}`.
  factory AuthUser.fromVerifyEnvelope(Map<String, dynamic> envelope) {
    final user = envelope['user'];
    if (user is! Map<String, dynamic>) {
      throw const FormatException('verify-otp javobida "user" obyekti yo‘q');
    }
    return AuthUser._fromParts(user, envelope);
  }

  /// `GET /auth/me/` konverti: user maydonlari ildizda tekis.
  factory AuthUser.fromMeFlat(Map<String, dynamic> json) =>
      AuthUser._fromParts(json, json);

  /// Lokal saqlangan JSON (o'zimiz yozgan shakl — `toJson`).
  factory AuthUser.fromStorage(Map<String, dynamic> json) =>
      AuthUser._fromParts(json, json);

  factory AuthUser._fromParts(
    Map<String, dynamic> user,
    Map<String, dynamic> flags,
  ) {
    final id = user['id'];
    final phone = user['phone_number'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('user.id yo‘q yoki bo‘sh');
    }
    if (phone is! String || phone.isEmpty) {
      throw const FormatException('user.phone_number yo‘q yoki bo‘sh');
    }
    return AuthUser(
      id: id,
      phoneNumber: phone,
      firstName: (user['first_name'] as String?) ?? '',
      lastName: (user['last_name'] as String?) ?? '',
      role: UserRole.fromWire(user['role'] as String?),
      isPhoneVerified: user['is_phone_verified'] == true,
      requiresOnboarding: flags['requires_onboarding'] == true,
      missingFields: switch (flags['missing_fields']) {
        final List<dynamic> list => List.unmodifiable(list.map((e) => '$e')),
        _ => const [],
      },
    );
  }

  final String id;
  final String phoneNumber;
  final String firstName;
  final String lastName;
  final UserRole role;
  final bool isPhoneVerified;

  /// Router BUNI ISHLATMAYDI (flow qarori: onboarding yo'q, login → home).
  /// Checkout bosqichida ism/manzil so'rashda kerak bo'ladi.
  final bool requiresOnboarding;

  /// `full_name` va/yoki `location`.
  final List<String> missingFields;

  String get fullName => '$firstName $lastName'.trim();

  Map<String, dynamic> toJson() => {
    'id': id,
    'phone_number': phoneNumber,
    'first_name': firstName,
    'last_name': lastName,
    'role': role.wire,
    'is_phone_verified': isPhoneVerified,
    'requires_onboarding': requiresOnboarding,
    'missing_fields': missingFields,
  };

  AuthUser copyWith({
    String? firstName,
    String? lastName,
    bool? requiresOnboarding,
    List<String>? missingFields,
  }) => AuthUser(
    id: id,
    phoneNumber: phoneNumber,
    firstName: firstName ?? this.firstName,
    lastName: lastName ?? this.lastName,
    role: role,
    isPhoneVerified: isPhoneVerified,
    requiresOnboarding: requiresOnboarding ?? this.requiresOnboarding,
    missingFields: missingFields ?? this.missingFields,
  );
}

/// `verify-otp` muvaffaqiyatli natijasi.
class VerifyOtpResult {
  const VerifyOtpResult({
    required this.access,
    required this.refresh,
    required this.user,
    required this.isNewUser,
  });

  factory VerifyOtpResult.fromJson(Map<String, dynamic> json) {
    final access = json['access'];
    final refresh = json['refresh'];
    if (access is! String || access.isEmpty) {
      throw const FormatException('verify-otp javobida "access" yo‘q');
    }
    if (refresh is! String || refresh.isEmpty) {
      throw const FormatException('verify-otp javobida "refresh" yo‘q');
    }
    return VerifyOtpResult(
      access: access,
      refresh: refresh,
      user: AuthUser.fromVerifyEnvelope(json),
      isNewUser: json['is_new_user'] == true,
    );
  }

  final String access;
  final String refresh;
  final AuthUser user;
  final bool isNewUser;
}

/// `send-otp` javobi.
///
/// Autofill bayrog'i va OTP taymerlari. Kodning o'zi javobda YO'Q
/// (faqat DEBUG serverda `otp_code` qaytadi, u ishlatilmaydi).
class SendOtpResult {
  const SendOtpResult({
    required this.smsAppHash,
    this.resendAfter,
    this.expiresIn,
  });

  factory SendOtpResult.fromJson(Map<String, dynamic> json) => SendOtpResult(
    smsAppHash: JsonRead.boolean(json['sms_app_hash']),
    resendAfter: _seconds(json['resend_after_seconds']),
    expiresIn: _seconds(json['expires_in_seconds'], min: 1),
  );

  /// Server SMS oxiriga Android SMS Retriever hash'ini qo'shadimi.
  /// `true` bo'lsa ilova 0-tap rejimini yoqadi, aks holda tizim oynasi.
  final bool smsAppHash;

  /// `resend_after_seconds` — qayta yuborishgacha kutish. `null`: maydon
  /// kelmadi (eski server), [OtpPolicy.resendCooldown] ishlatiladi.
  final Duration? resendAfter;

  /// `expires_in_seconds` — kodning amal qilish muddati. `null`: maydon
  /// kelmadi, [OtpPolicy.codeLifetime] ishlatiladi.
  final Duration? expiresIn;

  /// Butun soniya → [Duration]. Yo'q, yaroqsiz yoki [min] dan kichik
  /// bo'lsa `null` — chaqiruvchi zaxira qiymatni oladi.
  static Duration? _seconds(Object? value, {int min = 0}) {
    final seconds = JsonRead.integer(value, -1);
    return seconds < min ? null : Duration(seconds: seconds);
  }
}

/// `telegram-otp` javobi: @beshkashtan_bot havolasi.
///
/// Kod bu so'rovda YARATILMAYDI — bot mijozning Telegram'dagi o'z raqamini
/// tekshirgach yuboradi, mijoz uni oddiy `verify-otp` ga kiritadi.
class TelegramOtpResult {
  const TelegramOtpResult({required this.telegramUrl, this.linkExpiresIn});

  /// Faqat `https://t.me/<bot>?start=...` qabul qilinadi; boshqa shakl
  /// (buzilgan javob) [UnknownFailure] — ilova begona manzilni ochmaydi.
  factory TelegramOtpResult.fromJson(Map<String, dynamic> json) {
    final raw = json['telegram_url'];
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 't.me' ||
        uri.pathSegments.length != 1 ||
        !(uri.queryParameters['start'] ?? '').startsWith('login_')) {
      throw const UnknownFailure.malformed('telegram-otp havolasi yaroqsiz');
    }
    return TelegramOtpResult(
      telegramUrl: uri,
      linkExpiresIn: SendOtpResult._seconds(
        json['link_expires_in_seconds'],
        min: 1,
      ),
    );
  }

  final Uri telegramUrl;

  /// `link_expires_in_seconds` — havola (Telegram'da «Start») amal qiladigan
  /// muddat. Kodning o'z muddati bot yuborgan paytdan boshlanadi.
  final Duration? linkExpiresIn;
}

/// `telegram-login/start` javobi — «Telegram orqali kirish» (OpenID Connect).
///
/// PKCE kaliti serverda qoladi; ilova faqat Telegram manzillarini va
/// [state] ni oladi.
class TelegramLoginStart {
  const TelegramLoginStart({
    required this.state,
    required this.crossappUrl,
    required this.authUrl,
    required this.redirectUri,
  });

  /// Manzillar faqat `https://oauth.telegram.org/...` bo‘lishi mumkin —
  /// buzilgan javob [UnknownFailure]: ilova begona manzilni ochmaydi.
  factory TelegramLoginStart.fromJson(Map<String, dynamic> json) {
    final state = json['state'];
    final crossappUrl = _telegramOAuthUri(json['crossapp_url'], '/crossapp');
    final authUrl = _telegramOAuthUri(json['auth_url'], '/auth');
    final rawRedirect = json['redirect_uri'];
    final redirectUri = rawRedirect is String
        ? Uri.tryParse(rawRedirect)
        : null;
    if (state is! String ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(state) ||
        crossappUrl == null ||
        authUrl == null ||
        redirectUri == null ||
        redirectUri.scheme != 'https' ||
        redirectUri.host.isEmpty) {
      throw const UnknownFailure.malformed('telegram-login/start yaroqsiz');
    }
    return TelegramLoginStart(
      state: state,
      crossappUrl: crossappUrl,
      authUrl: authUrl,
      redirectUri: redirectUri,
    );
  }

  static Uri? _telegramOAuthUri(Object? raw, String path) {
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'oauth.telegram.org' ||
        uri.path != path) {
      return null;
    }
    return uri;
  }

  /// Kirish urinishining identifikatori. Ilova uni O‘ZI saqlaydi: Telegram’ning
  /// «Continue» sahifasi qaytish havolasiga `state` ni qo‘shmaydi.
  final String state;

  /// Telegram ilovasidagi tasdiq oynasi havolasini beradigan manzil.
  final Uri crossappUrl;

  /// Zaxira: brauzerdagi Telegram kirish sahifasi.
  final Uri authUrl;

  /// App Link (`https://app<id>-login.tg.dev/tglogin`) — kelgan havola
  /// shunga mos bo‘lishi shart.
  final Uri redirectUri;
}

/// OTP siyosati — client'dagi ZAXIRA qiymatlar.
///
/// `send-otp` javobi `resend_after_seconds` va `expires_in_seconds` ni
/// qaytaradi ([SendOtpResult]) — taymerlar avvalo shulardan olinadi. Bu
/// qiymatlar faqat maydon kelmasa (eski server) ishlatiladi va server
/// sozlamalari bilan mos turishi kerak. `otp_length` javobda YO'Q —
/// [codeLength] client'da qat'iy.
abstract final class OtpPolicy {
  /// `OTP_LENGTH=6`
  static const int codeLength = 6;

  /// `OTP_RESEND_COOLDOWN_SECONDS=10`
  static const Duration resendCooldown = Duration(seconds: 10);

  /// `OTP_EXPIRE_SECONDS=120`
  static const Duration codeLifetime = Duration(seconds: 120);
}
