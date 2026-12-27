import 'package:beshkashtan_customer/features/checkout/domain/address_place_name.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/address_display.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations_uz.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> _feature(String type, String name) => {
  'properties': {'feature_type': type, 'name': name},
};

void main() {
  test('joy nomi: mahalla/aholi punkti + shahar, takrorlanmaydi', () {
    expect(
      placeNameFromFeatures([
        _feature('locality', 'Karakalpak'),
        _feature('place', 'Parkent'),
      ]),
      'Karakalpak, Parkent',
    );
    expect(
      placeNameFromFeatures([_feature('place', 'Yangibozor')]),
      'Yangibozor',
    );
    expect(placeNameFromFeatures(const []), isNull);
    expect(placeNameFromFeatures(null), isNull);
  });

  test('do\'kondan masofa: 10 km gacha bitta kasr, vergul bilan', () {
    final l10n = AppLocalizationsUz();
    expect(distanceFromStoreLabel(l10n, '4.214'), 'do‘kondan 4,2 km');
    expect(distanceFromStoreLabel(l10n, '12.6'), 'do‘kondan 13 km');
    // 1 km dan kam — "0,0 km" emas, metrda.
    expect(distanceFromStoreLabel(l10n, '0.01'), 'do‘kondan 10 m');
    expect(distanceFromStoreLabel(l10n, '0.236'), 'do‘kondan 240 m');
    expect(distanceFromStoreLabel(l10n, '1'), 'do‘kondan 1,0 km');
    expect(distanceFromStoreLabel(l10n, null), isNull);
    expect(distanceFromStoreLabel(l10n, 'x'), isNull);
  });
}
