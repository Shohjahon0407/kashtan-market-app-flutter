// Barcha API mijozlari uchun bitta HTTP ulanish pool'i.
//
// Mobil/desktop'da `IOHttpClientAdapter`, web'da `null` (brauzer
// ulanishlarni o'zi boshqaradi va Dio default adapteri qoladi).
export 'http_adapter_stub.dart' if (dart.library.io) 'http_adapter_io.dart';
