import 'package:beshkashtan_customer/core/network/interceptors/retry_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Har so'rovda [type] xatosini beradigan adapter.
class _FailingAdapter implements HttpClientAdapter {
  _FailingAdapter(this.type);

  final DioExceptionType type;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    throw DioException(requestOptions: options, type: type);
  }

  @override
  void close({bool force = false}) {}
}

({Dio dio, _FailingAdapter adapter}) _client(DioExceptionType type) {
  final adapter = _FailingAdapter(type);
  final bare = Dio()..httpClientAdapter = adapter;
  final dio = Dio()
    ..httpClientAdapter = adapter
    ..interceptors.add(
      RetryInterceptor(bareDio: bare, delays: const [Duration.zero]),
    );
  return (dio: dio, adapter: adapter);
}

void main() {
  // Qayta yuborish interceptor'siz `bareDio` orqali — rekursiya yo'q, ya'ni
  // bitta so'rov eng ko'pi 2 marta yuboriladi.
  test('GET ulanish xatosida 1 marta qayta urinadi', () async {
    final c = _client(DioExceptionType.connectionError);
    await expectLater(c.dio.get<dynamic>('https://x/a'), throwsA(anything));
    expect(c.adapter.calls, 2);
  });

  test('javob kutish taymautida ham 1 marta qayta urinadi', () async {
    final c = _client(DioExceptionType.receiveTimeout);
    await expectLater(c.dio.get<dynamic>('https://x/a'), throwsA(anything));
    expect(c.adapter.calls, 2);
  });

  test('oddiy POST qayta yuborilmaydi', () async {
    final c = _client(DioExceptionType.connectionError);
    await expectLater(c.dio.post<dynamic>('https://x/a'), throwsA(anything));
    expect(c.adapter.calls, 1);
  });

  test('retrySafe POST (narx hisoblash) GET kabi qayta yuboriladi', () async {
    final c = _client(DioExceptionType.connectionError);
    await expectLater(
      c.dio.post<dynamic>(
        'https://x/a',
        options: Options(extra: {RetryInterceptor.retrySafeKey: true}),
      ),
      throwsA(anything),
    );
    expect(c.adapter.calls, 2);
  });
}
