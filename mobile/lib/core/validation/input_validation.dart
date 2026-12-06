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

String normalizeCommuneQuery(String value) {
  const accents = 'àáâäãåçèéêëìíîïñòóôöõùúûüýÿ';
  const letters = 'aaaaaaceeeeiiiinooooouuuuyy';
  return value
      .trim()
      .toLowerCase()
      .split('')
      .map((character) {
        final index = accents.indexOf(character);
        if (index >= 0) return letters[index];
        return character;
      })
      .join()
      .replaceAll(RegExp(r'[\u0300-\u036f%_\\]'), '');
}
