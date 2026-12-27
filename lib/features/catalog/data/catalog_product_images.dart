import '../../../core/localization/uzbek_transliterator.dart';
import 'product_models.dart';

enum MeatProductKind { beef, lamb, horse, qazi, beefLiver, lambLiver, other }

final _meatApostrophes = RegExp("['‘’`ʻʼ´]");
final _meatSeparators = RegExp(r'[^a-zа-яё0-9]+');

/// Mahsulot obyekti bo'yicha kesh: saralash va rasm tekshiruvi har
/// qurilishda nomni qayta transliteratsiya qilib, regex yurgizmasin.
final _meatKindCache = Expando<MeatProductKind>('meatProductKind');

MeatProductKind meatProductKind(ProductSummary product) =>
    _meatKindCache[product] ??= _meatProductKind(product);

String normalizeMeatText(String value) => UzbekTransliterator.toLatin(value)
    .toLowerCase()
    .replaceAll('ö', 'o')
    .replaceAll('ó', 'o')
    .replaceAll('ı', 'i')
    .replaceAll(_meatApostrophes, '')
    .replaceAll(_meatSeparators, ' ')
    .trim();
MeatProductKind _meatProductKind(ProductSummary product) {
  final name = normalizeMeatText(product.name);
  final liver =
      name.contains('jigar') ||
      name.contains('pechen') ||
      name.contains('pechyon');
  final lamb = name.contains('qoy') || name.contains('baran');
  final beef =
      name.split(' ').contains('mol') ||
      name.contains('govyad') ||
      name.contains('korov');
  final horse = name.split(' ').contains('ot') || name.contains('konin');
  if (liver && lamb) return MeatProductKind.lambLiver;
  if (liver && beef) return MeatProductKind.beefLiver;
  if (name.contains('qazi') || name.contains('kazi') || name.contains('kazy')) {
    return MeatProductKind.qazi;
  }
  if (lamb) return MeatProductKind.lamb;
  if (beef) return MeatProductKind.beef;
  if (horse) return MeatProductKind.horse;
  return MeatProductKind.other;
}

/// Image existence, not download state: a timeout must not reorder cards.
bool catalogProductHasImage(ProductSummary product) =>
    (product.imageUrl?.trim().isNotEmpty ?? false) ||
    (product.storeTypeWire == 'meat' &&
        meatProductKind(product) != MeatProductKind.other);
