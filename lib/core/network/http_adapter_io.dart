import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Bo'sh keep-alive ulanish shuncha vaqt ochiq turadi.
///
/// Dio default'i 3 s: foydalanuvchi checkout'da bir oz o'ylab qolsa, keyingi
/// so'rov yangi TCP+TLS bilan ketardi (prod'da ~1 s). nginx keepalive
/// (65 s) dan ancha kichik — server ulanishni bizdan oldin yopmaydi.
const sharedHttpIdleTimeout = Duration(seconds: 20);

/// Asosiy, qayta yuborish ("bare") va token refresh mijozlari BITTA pool'ni
/// ishlatadi: 401 → refresh → replay zanjiri ham iliq ulanishda ketadi.
HttpClientAdapter? createSharedHttpAdapter() => IOHttpClientAdapter(
  createHttpClient: () => HttpClient()..idleTimeout = sharedHttpIdleTimeout,
);
