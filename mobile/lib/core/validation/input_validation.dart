String normalizeDigits(String value) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  return value.split('').map((character) {
    final index = arabic.indexOf(character);
    if (index >= 0) return '$index';
    final alternate = persian.indexOf(character);
    return alternate >= 0 ? '$alternate' : character;
  }).join();
}
