import 'package:beshkashtan_customer/features/checkout/data/checkout_models.dart';
import 'package:beshkashtan_customer/features/checkout/presentation/delivery_estimate_message.dart';
import 'package:beshkashtan_customer/generated/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

DeliveryEstimate _outside({double? radius, String detail = ''}) =>
    DeliveryEstimate(
      available: false,
      detail: detail,
      reasonCode: 'outside_delivery_radius',
      coverageRadiusKm: radius,
    );

void main() {
  final uz = lookupAppLocalizations(const Locale('uz'));
  final ru = lookupAppLocalizations(const Locale('ru'));
  final cyrl = lookupAppLocalizations(
    const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl'),
  );

  test('outside radius names the serving branch radius in km', () {
    expect(
      deliveryEstimateMessage(_outside(radius: 8), uz, fallback: 'x'),
      uz.checkoutOutsideRadius('8'),
    );
    expect(
      deliveryEstimateMessage(_outside(radius: 7.5), ru, fallback: 'x'),
      contains('7.5 км'),
    );
    expect(
      deliveryEstimateMessage(_outside(radius: 12.25), cyrl, fallback: 'x'),
      contains('12.25 км'),
    );
    expect(uz.checkoutOutsideRadius('8'), contains('8 km'));
  });

  test('outside radius without a radius shows the server message', () {
    const server = 'Manzil yetkazib berish hududidan tashqarida.';
    expect(
      deliveryEstimateMessage(_outside(detail: server), uz, fallback: 'x'),
      server,
    );
    expect(
      deliveryEstimateMessage(
        _outside(radius: 0, detail: server),
        uz,
        fallback: 'x',
      ),
      server,
    );
    expect(
      deliveryEstimateMessage(_outside(), uz, fallback: 'x'),
      uz.cartDeliveryNotAvailable,
    );
  });

  test('other reasons keep tariff text or the screen fallback', () {
    expect(
      deliveryEstimateMessage(
        const DeliveryEstimate(
          available: false,
          detail: '',
          reasonCode: 'delivery_tariff_unavailable',
        ),
        uz,
        fallback: 'x',
      ),
      uz.checkoutTariffUnavailable,
    );
    expect(
      deliveryEstimateMessage(
        const DeliveryEstimate(available: false, detail: 'boshqa'),
        uz,
        fallback: 'fallback',
      ),
      'fallback',
    );
    expect(deliveryEstimateMessage(null, uz, fallback: 'fallback'), 'fallback');
  });
}
