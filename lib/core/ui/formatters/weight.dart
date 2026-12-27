/// Og'irlik (kg) ortiqcha nollarsiz: `10.0` → `10`, `2.50` → `2.5`.
///
/// Server `format_kg` bilan bir xil ko'rinish: chegara xabari "10 kg"
/// bo'lib chiqadi, "10.00 kg" emas.
String formatWeightKg(num kg) {
  var text = kg.toStringAsFixed(3);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  }
  return text;
}
