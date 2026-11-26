import 'dart:convert';

/// JWT `exp` (soniyalarda) ni o'qiydi. Imzo tekshirilmaydi — faqat
/// "token yangilashga arziydimi" qarori uchun. O'qib bo'lmasa `null`.
DateTime? jwtExpiry(String? token) {
  if (token == null) return null;
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[1])),
    );
    final json = jsonDecode(payload);
    if (json is! Map) return null;
    final exp = json['exp'];
    final seconds = exp is num ? exp.toInt() : int.tryParse('$exp');
    if (seconds == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
  } on Object {
    return null;
  }
}

/// Token kamida [margin] davomida amal qiladimi (o'qib bo'lmasa — yo'q).
bool jwtValidFor(String? token, Duration margin, {DateTime? now}) {
  final expiry = jwtExpiry(token);
  if (expiry == null) return false;
  return expiry.isAfter((now ?? DateTime.now()).toUtc().add(margin));
}
