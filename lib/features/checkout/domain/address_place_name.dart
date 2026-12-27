import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/localization/locale_controller.dart';
import '../../../core/localization/uzbek_transliterator.dart';

/// Xaritadan tanlangan nuqtaning joy nomi (masalan "Karakalpak, Parkent").
///
/// Manzil faqat koordinata bilan saqlanganda foydalanuvchiga
/// "41.314037, 69.516768" o'rniga tushunarli nom ko'rsatish uchun. O'zbekiston
/// bo'yicha ko'cha darajasidagi ma'lumot yo'q — mahalla/aholi punkti
/// darajasida keladi. Mapbox tokeni yo'q (test, debug) yoki xato bo'lsa `null`
/// — UI umumiy yozuvga tushadi. Natija sessiya davomida saqlanadi: har bir
/// nuqta uchun bitta so'rov.
typedef PlacePoint = ({double lat, double lng});

/// Kalit koordinatalari ~1 m aniqlikkacha yaxlitlanadi (kesh to'g'ri ishlasin).
PlacePoint placePoint(double lat, double lng) => (
  lat: double.parse(lat.toStringAsFixed(5)),
  lng: double.parse(lng.toStringAsFixed(5)),
);

/// Testlarda almashtiriladi.
final placeNameLookupProvider =
    Provider<Future<String?> Function(PlacePoint point, String lang)>(
      (ref) => _mapboxPlaceName,
    );

final addressPlaceNameProvider = FutureProvider.family<String?, PlacePoint>((
  ref,
  point,
) async {
  final locale = ref.watch(localeControllerProvider);
  final lang = locale.apiLang == 'ru' ? 'ru' : 'uz';
  final name = await ref.watch(placeNameLookupProvider)(point, lang);
  if (name == null || name.trim().isEmpty) return null;
  return locale.script == UzScript.cyrillic
      ? UzbekTransliterator.toCyrillic(name)
      : name;
}, retry: (_, _) => null);

final _dio = Dio(
  BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
  ),
);

Future<String?> _mapboxPlaceName(PlacePoint point, String lang) async {
  final token = AppConfig.mapboxAccessToken.trim();
  if (token.isEmpty) return null;
  try {
    final response = await _dio.get<Map<String, dynamic>>(
      'https://api.mapbox.com/search/geocode/v6/reverse',
      queryParameters: {
        'longitude': point.lng,
        'latitude': point.lat,
        'language': lang,
        'types': 'address,street,neighborhood,locality,place',
        'access_token': token,
      },
    );
    return placeNameFromFeatures(response.data?['features']);
  } on Object {
    return null;
  }
}

/// Mapbox javobidan eng aniq qisqa nom: ko'cha/mahalla + aholi punkti.
/// Masalan `[locality: Karakalpak, place: Parkent]` → "Karakalpak, Parkent".
String? placeNameFromFeatures(Object? features) {
  if (features is! List) return null;
  final byType = <String, String>{};
  for (final feature in features) {
    if (feature is! Map) continue;
    final props = feature['properties'];
    if (props is! Map) continue;
    final type = props['feature_type']?.toString();
    final name = props['name']?.toString().trim();
    if (type == null || name == null || name.isEmpty) continue;
    byType.putIfAbsent(type, () => name);
  }
  final detail =
      byType['address'] ??
      byType['street'] ??
      byType['neighborhood'] ??
      byType['locality'];
  final place = byType['place'];
  final parts = [?detail, if (place != null && place != detail) place];
  return parts.isEmpty ? null : parts.join(', ');
}
