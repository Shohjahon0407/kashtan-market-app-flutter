import 'dart:developer' as developer;

import 'package:dio/dio.dart';

/// Debug only. Even paths, query strings and error responses may contain
/// personal data or login codes; do not serialize any of them.
class CurlLogInterceptor extends Interceptor {
  const CurlLogInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    developer.log('→ ${options.method}', name: 'api');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    developer.log(
      '← ${response.requestOptions.method} ${response.statusCode}',
      name: 'api',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    developer.log(
      '✖ ${err.requestOptions.method} ${err.response?.statusCode ?? err.type.name}',
      name: 'api',
    );
    handler.next(err);
  }
}
