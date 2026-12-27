/// O'zbek lotin matnidagi oddiy `'` belgisini tipografik belgiga almashtiradi:
/// `o'`/`g'` → `o‘`/`g‘`, tutuq belgisi (`ma'lumot`) → `’`.
///
/// Ilova matnlari shu uslubda. Admin kiritgan nomlar (do'kon kartasi va h.k.)
/// odatda oddiy `'` bilan keladi — bir ekranda ikki xil yozuv ko'rinmasin.
/// Kirill va rus matniga ta'sir qilmaydi (faqat ikki lotin harfi orasidagi
/// `'` almashtiriladi).
String uzTypographicApostrophes(String text) {
  if (!text.contains("'")) return text;
  return text.replaceAllMapped(_wordApostrophe, (match) {
    final previous = text[match.start - 1];
    return 'oOgG'.contains(previous) ? '‘' : '’';
  });
}

final _wordApostrophe = RegExp("(?<=[A-Za-z])'(?=[A-Za-z])");
