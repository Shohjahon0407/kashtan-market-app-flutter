import 'dart:convert';

import 'package:beshkashtan_customer/core/network/jwt_expiry.dart';
import 'package:flutter_test/flutter_test.dart';

String _jwt(Map<String, dynamic> payload) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(payload)}.signature';
}

void main() {
  final now = DateTime.utc(2026, 11, 19, 12);

  test('exp o‘qiladi va qolgan muddat solishtiriladi', () {
    final exp = now.add(const Duration(minutes: 30));
    final token = _jwt({'exp': exp.millisecondsSinceEpoch ~/ 1000});
    expect(jwtExpiry(token), exp);
    expect(jwtValidFor(token, const Duration(minutes: 1), now: now), isTrue);
    expect(jwtValidFor(token, const Duration(hours: 1), now: now), isFalse);
  });

  test('o‘qib bo‘lmaydigan token — yaroqsiz deb hisoblanadi', () {
    for (final token in [
      null,
      '',
      'abc',
      'a.b.c',
      _jwt({'sub': 'u'}),
    ]) {
      expect(jwtValidFor(token, Duration.zero, now: now), isFalse);
    }
  });
}
