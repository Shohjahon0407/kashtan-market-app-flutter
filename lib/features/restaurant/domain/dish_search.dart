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
  final queryWords = _words(query);
  if (queryWords.isEmpty) return true;
  final nameWords = _words(name);
  for (final word in queryWords) {
    final bare = word.replaceAll("'", '');
    final found = nameWords.any(
      (candidate) =>
          candidate.startsWith(word) ||
          candidate.replaceAll("'", '').startsWith(bare),
    );
    if (!found) return false;
  }
  return true;
}

final _separators = RegExp(r"[^\p{L}\p{N}']+", unicode: true);

List<String> _words(String value) => normalizeDishText(value)
    .split(_separators)
    .where((word) => word.replaceAll("'", '').isNotEmpty)
    .toList();
