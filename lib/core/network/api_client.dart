import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/services.dart';

import '../config/api_endpoints.dart';
import '../config/app_config.dart';
import '../localization/uzbek_transliterator.dart';
import '../storage/secure_token_store.dart';
import 'api_failure.dart';
import 'interceptors/auth_interceptor.dart';
import 'interceptors/connectivity_interceptor.dart';
import 'interceptors/curl_log_interceptor.dart';
import 'interceptors/error_interceptor.dart';
import 'interceptors/lang_interceptor.dart';
import 'interceptors/retry_interceptor.dart';
import 'interceptors/uz_script_interceptor.dart';
import 'localized_json_transformer.dart';

/// User API bilan ishlaydigan yagona HTTP klient.
///
/// Interceptor tartibi (so'rov yuqoridan pastga, javob pastdan yuqoriga):
/// ```
/// 0 CurlLog          faqat debug
/// 1 Lang             GET ga ?lang= (putIfAbsent)
/// 2 UzScriptRequest  chiquvchi matn kirill → lotin
/// 3 Auth             Bearer + 401 → single-flight refresh → 1 marta retry
/// 4 Retry            faqat network/timeout
/// 5 Error            DioException → ApiFailure (OXIRGI bo'lishi shart)
/// ```
class ApiClient {
  ApiClient._(
    this._dio,
    this.transformer,
    this._onNetworkSuccess,
    this._onNetworkFailure,
    this._onHttpResponse,
    this._networkEvidenceRevision,
    this._sessionOwner,
  );

  /// To'liq interceptor to'plami bilan klient yig'adi.
  factory ApiClient.create({
    required TokenStore tokenStore,
    required String Function() apiLang,
    required UzScript Function() script,
    required RefreshAccessToken refresh,
    required OnSessionExpired onSessionExpired,
    HttpClientAdapter? adapter,
    bool Function()? isOffline,
    void Function()? onNetworkSuccess,
    void Function()? onNetworkFailure,
    void Function(int statusCode)? onHttpResponse,
    int Function()? networkEvidenceRevision,
    void Function()? onOfflineRequest,
    String Function()? sessionOwner,
    String? Function()? deviceId,
  }) {
    final transformer = LocalizedJsonTransformer()..script = script();

    BaseOptions baseOptions() => BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      followRedirects: false,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.sendTimeout,
      responseType: ResponseType.json,
      headers: apiDefaultHeaders(),
      // 4xx/5xx ni o'zimiz ErrorInterceptor'da ushlaymiz.
      validateStatus: (status) =>
          status != null && status >= 200 && status < 300,
    );

    // Qayta yuborish uchun "yalang'och" Dio: unda Auth/Retry YO'Q,
    // aks holda rekursiya bo'ladi. Lang va script kerak, chunki qayta
    // yuborilgan so'rov ham to'g'ri bo'lishi shart.
    final bareDio = Dio(baseOptions())
      ..transformer = transformer
      ..interceptors.add(LangInterceptor(apiLang))
      ..interceptors.add(UzScriptRequestInterceptor(script));
    if (adapter != null) bareDio.httpClientAdapter = adapter;

    final dio = Dio(baseOptions())..transformer = transformer;
    if (adapter != null) dio.httpClientAdapter = adapter;

    dio.interceptors.addAll([
      if (kDebugMode && AppConfig.verboseNetworkLog) const CurlLogInterceptor(),
      // Eng oldinda: offline bo'lsa so'rov shu yerda to'xtaydi va foydalanuvchi
      // taymaut tugashini kutmaydi.
      if (isOffline != null)
        ConnectivityInterceptor(
          isOffline: isOffline,
          onBlocked: onOfflineRequest,
        ),
      LangInterceptor(apiLang),
      UzScriptRequestInterceptor(script),
      if (deviceId != null) DeviceIdInterceptor(deviceId),
      AuthInterceptor(
        tokenStore: tokenStore,
        bareDio: bareDio,
        refresh: refresh,
        onSessionExpired: onSessionExpired,
        sessionOwner: sessionOwner,
      ),
      RetryInterceptor(bareDio: bareDio),
      const ErrorInterceptor(),
    ]);

    return ApiClient._(
      dio,
      transformer,
      onNetworkSuccess,
      onNetworkFailure,
      onHttpResponse,
      networkEvidenceRevision,
      sessionOwner,
    );
  }

  final Dio _dio;
  final void Function()? _onNetworkSuccess;
  final void Function()? _onNetworkFailure;
  final void Function(int)? _onHttpResponse;
  final int Function()? _networkEvidenceRevision;
  final String Function()? _sessionOwner;

  bool _currentOwner(RequestOptions options) =>
      _sessionOwner == null ||
      options.extra[authOwnerKey] == null ||
      options.extra[authOwnerKey] == _sessionOwner();
  Options _ownedOptions({
    Map<String, dynamic>? headers,
    String? contentType,
    Duration? receiveTimeout,
    bool retrySafe = false,
  }) => Options(
    headers: headers,
    contentType: contentType,
    receiveTimeout: receiveTimeout,
    extra: {
      if (_sessionOwner != null) authOwnerKey: _sessionOwner(),
      if (retrySafe) RetryInterceptor.retrySafeKey: true,
    },
  );
  int _localEvidenceRevision = 0;

  /// Til o'zgarganda [LocalizedJsonTransformer.script] shu orqali yangilanadi.
  final LocalizedJsonTransformer transformer;

  Dio get raw => _dio;

  // ── So'rov metodlari ───────────────────────────────────────────────────────
  // Hammasi `ApiFailure` tashlaydi, hech qachon `DioException` emas.

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.get<dynamic>(
      path,
      queryParameters: query,
      options: _ownedOptions(headers: headers),
      cancelToken: cancelToken,
    ),
  );

  /// Validate server-provided cursors before adding any account/device headers.
  Future<dynamic> getUrl(String absoluteUrl, {CancelToken? cancelToken}) async {
    final base = Uri.parse('${AppConfig.apiBaseUrl}/');
    final cursor = Uri.tryParse(absoluteUrl);
    if (cursor == null ||
        cursor.userInfo.isNotEmpty ||
        absoluteUrl.trim().isEmpty ||
        cursor.hasFragment) {
      throw const UnknownFailure.malformed('Invalid pagination URL');
    }
    final uri = base.resolveUri(cursor);
    if (uri.scheme != base.scheme ||
        uri.host != base.host ||
        uri.port != base.port ||
        !uri.path.startsWith(base.path)) {
      throw const UnknownFailure.malformed('Invalid pagination URL');
    }
    return get(uri.toString(), cancelToken: cancelToken);
  }

  /// [receiveTimeout] — og'ir, lekin kalit bilan himoyalangan mutatsiyalar
  /// (buyurtma yaratish) uchun umumiy taymautdan uzunroq kutish.
  ///
  /// [retrySafe] — POST faqat hisoblaydi, hech narsa o'zgartirmaydi
  /// (masalan yetkazish narxi): tarmoq uzilsa GET kabi qayta yuboriladi.
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
    Duration? receiveTimeout,
    bool retrySafe = false,
  }) => _send(
    () => _dio.post<dynamic>(
      path,
      data: body,
      queryParameters: query,
      options: _ownedOptions(
        headers: headers,
        receiveTimeout: receiveTimeout,
        retrySafe: retrySafe,
      ),
      cancelToken: cancelToken,
    ),
  );

  Future<dynamic> put(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.put<dynamic>(
      path,
      data: body,
      queryParameters: query,
      options: _ownedOptions(headers: headers),
      cancelToken: cancelToken,
    ),
  );

  /// Multipart upload. [FormData] boundary'sini Dio o'zi qo'yadi; ayniqsa
  /// Flutter Web'da uni qo'lda yozish browser uploadini buzadi.
  Future<dynamic> postMultipart(
    String path, {
    required FormData body,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.post<dynamic>(
      path,
      data: body,
      options: _ownedOptions(contentType: Headers.multipartFormDataContentType),
      onSendProgress: onSendProgress,
      cancelToken: cancelToken,
    ),
  );

  Future<dynamic> patch(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.patch<dynamic>(
      path,
      data: body,
      queryParameters: query,
      options: _ownedOptions(headers: headers),
      cancelToken: cancelToken,
    ),
  );

  Future<dynamic> delete(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    CancelToken? cancelToken,
  }) => _send(
    () => _dio.delete<dynamic>(
      path,
      data: body,
      queryParameters: query,
      options: _ownedOptions(headers: headers),
      cancelToken: cancelToken,
    ),
  );

  Future<dynamic> _send(Future<Response<dynamic>> Function() call) async {
    final revision = _networkEvidenceRevision?.call() ?? _localEvidenceRevision;
    try {
      final response = await call();
      if (!_currentOwner(response.requestOptions)) {
        throw const CancelledFailure();
      }
      _localEvidenceRevision++;
      _onNetworkSuccess?.call();
      return response.data;
    } on DioException catch (e) {
      if (!_currentOwner(e.requestOptions)) throw const CancelledFailure();
      // This observes the FINAL outcome, including responses resolved by the
      // bare retry/auth client. Synthetic errors and cancellation are not
      // evidence of a transport failure. Ignore failures older than a success.
      if (e.type != DioExceptionType.cancel &&
          e.requestOptions.extra[kOfflineShortCircuited] != true &&
          revision ==
              (_networkEvidenceRevision?.call() ?? _localEvidenceRevision)) {
        final status = e.response?.statusCode;
        if (status != null) {
          _localEvidenceRevision++;
          _onHttpResponse?.call(status);
        } else if (e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.error is NetworkFailure) {
          _onNetworkFailure?.call();
        }
      }
      // ErrorInterceptor `error` ni allaqachon ApiFailure ga aylantirgan.
      final failure = e.error;
      if (failure is ApiFailure) throw failure;
      throw ErrorInterceptor.mapToFailure(e);
    }
  }
}

/// Refresh so'rovini bajaradigan minimal klient.
///
/// Ataylab [ApiClient] dan MUSTAQIL: uning o'z Dio nusxasi bor, shuning uchun
/// refresh hech qachon AuthInterceptor'ga qaytib tushmaydi.
class TokenRefreshClient {
  TokenRefreshClient({HttpClientAdapter? adapter})
    : _dio = Dio(
        BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          followRedirects: false,
          connectTimeout: AppConfig.connectTimeout,
          receiveTimeout: AppConfig.receiveTimeout,
          headers: apiDefaultHeaders(),
        ),
      ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  final Dio _dio;

  /// Yangi access token yoki `null` (refresh token aniq 401/403 bilan rad
  /// etilgan). Offline/timeout/5xx sessiyani o'chirmaslik uchun alohida
  /// [TokenRefreshTransientException] tashlaydi.
  Future<String?> refresh(String refreshToken) async {
    try {
      final response = await _dio.post<dynamic>(
        Api.tokenRefresh,
        data: {'refresh': refreshToken},
      );
      final data = response.data;
      if (data is Map && data['access'] is String) {
        final access = data['access'] as String;
        if (access.isNotEmpty) return access;
      }
      throw const TokenRefreshTransientException(
        ServerFailure('refresh javobi access token bermadi', 502),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) return null;
      final networkTypes = {
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.badCertificate,
      };
      throw TokenRefreshTransientException(
        networkTypes.contains(error.type) || status == null
            ? NetworkFailure(error.message ?? '')
            : ServerFailure('', status),
      );
    }
  }
}

/// User API uchun umumiy headerlar.
///
/// Brauzerda `X-App-Client` yuborilmaydi: production CORS preflight allow-listi
/// bu custom headerni qabul qilmaydi. Auth endpointlari `client_type` ni bodyda
/// oladi, qolgan customer endpointlari esa JWT va URL namespace bilan ajraladi.
/// Native ilovalarda eski header backward compatibility uchun saqlanadi.
Map<String, String> apiDefaultHeaders({bool isWeb = kIsWeb}) => {
  'Accept': 'application/json',
  'Content-Type': 'application/json',
  if (!isWeb) 'X-App-Client': 'customer',
};

/// Anonim qurilma ID'si (`X-Device-Id`) — mehmonning ko'rgan mahsulotlari
/// tavsiyaga ta'sir qilishi uchun. Qiymat bo'lmasa sarlavha qo'shilmaydi.
class DeviceIdInterceptor extends Interceptor {
  const DeviceIdInterceptor(this._deviceId);

  static const header = 'X-Device-Id';

  final String? Function() _deviceId;

  static const _channel = MethodChannel('uz.beshkashtan.customer/promotion');
  static Future<String?> promotionDevice() async {
    try {
      return await _channel.invokeMethod<String>('device');
    } on Object {
      return null;
    }
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.method == 'POST' &&
        const {
          Api.verifyOtp,
          Api.telegramLoginComplete,
          Api.deliveryEstimate,
          Api.promotion,
          Api.orders,
        }.contains(options.path)) {
      final key = await promotionDevice();
      if (key != null) options.headers['X-Promo-Device'] = key;
    }
    final value = _deviceId();
    if (value != null && value.isNotEmpty) options.headers[header] = value;
    handler.next(options);
  }
}
