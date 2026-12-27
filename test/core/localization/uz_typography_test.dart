import 'package:beshkashtan_customer/core/localization/uz_typography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o\'/g\' va tutuq belgisi tipografik belgiga almashadi', () {
    expect(
      uzTypographicApostrophes("Go'sht mahsulotlari"),
      'Go‘sht mahsulotlari',
    );
    expect(uzTypographicApostrophes("O'g'il"), 'O‘g‘il');
    expect(uzTypographicApostrophes("Ma'lumot"), 'Ma’lumot');
    // So'z chegarasidagi qo'shtirnoq va kirill matni tegilmaydi.
    expect(uzTypographicApostrophes("'Ofiyat'"), "'Ofiyat'");
    expect(uzTypographicApostrophes('Гўшт маҳсулотлари'), 'Гўшт маҳсулотлари');
  });
}
