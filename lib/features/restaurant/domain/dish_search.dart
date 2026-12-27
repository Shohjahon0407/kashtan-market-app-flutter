import '../../../core/localization/uzbek_transliterator.dart';

final _apostrophes = RegExp('[‘’`ʻʼ´]');

/// Lotin, kichik harf, apostroflar bitta `'` ga — kirill va lotin, turli
/// apostrofli yozuvlar bir xil solishtiriladi.
String normalizeDishText(String value) => UzbekTransliterator.toLatin(
  value,
).toLowerCase().replaceAll(_apostrophes, "'");

/// Menyu ichidagi qidiruv: so'rovdagi HAR bir so'z taom nomidagi biror
/// so'zning boshi bo'lishi kerak ("osh" → "Go‘shtli osh" ha, "Qo‘y go‘shti"
/// yo'q). Apostrofsiz yozilgan so'rov ham topadi ("gosht" → "Go‘sht").
bool dishMatches(String name, String query) {
  return DishSearchEntry(name).score(dishWords(query)) != null;
}

final _tokens = RegExp(r'[\p{L}]+|\d+(?:\.\d+)?', unicode: true);

List<String> dishWords(String value) => _tokens
    .allMatches(
      normalizeDishText(value).replaceAll("'", '').replaceAll(',', '.'),
    )
    .map((m) => m[0]!)
    .toList();

const _aliases = [
  {'plov', 'palov', 'osh'},
  {'halim', 'xalim', 'xalm'},
  {'shashlik', 'kabob', 'kebab', 'kabab'},
  {'shorva', 'shurva', 'shurpa'},
  {'kg', 'kilogramm', 'kilogram'},
];

class DishSearchEntry {
  DishSearchEntry(String name, [String category = ''])
    : words = dishWords(name),
      categories = dishWords(category);
  final List<String> words, categories;

  int? score(List<String> query) {
    if (query.isEmpty) return 0;
    final text = words.join(' ');
    final typed = query.join(' ');
    if (text == typed) return 0;
    if (text.startsWith(typed)) return 1;
    var rank = 2;
    for (final token in query) {
      if (words.any((w) => w.startsWith(token))) continue;
      if (categories.any((w) => w.startsWith(token))) {
        if (rank < 3) rank = 3;
        continue;
      }
      final aliases = _aliases.where((set) => set.contains(token)).firstOrNull;
      if (aliases == null ||
          ![
            ...words,
            ...categories,
          ].any((word) => aliases.any((a) => word == a || word == '${a}lar'))) {
        return null;
      }
      rank = 4;
    }
    return rank;
  }
}
