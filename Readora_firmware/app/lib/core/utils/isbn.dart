String? normalizeIsbn(String input) {
  final compact = input.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
  if (compact.length == 13) return isValidIsbn13(compact) ? compact : null;
  if (!RegExp(r'^\d{9}[\dX]$').hasMatch(compact)) return null;
  var sum = 0;
  for (var i = 0; i < 10; i++) {
    sum += (10 - i) * (compact[i] == 'X' ? 10 : int.parse(compact[i]));
  }
  if (sum % 11 != 0) return null;
  final isbn = '978${compact.substring(0, 9)}';
  return '$isbn${_checkDigit(isbn)}';
}

bool isValidIsbn13(String isbn) =>
    RegExp(r'^97[89]\d{10}$').hasMatch(isbn) &&
    int.parse(isbn[12]) == _checkDigit(isbn.substring(0, 12));

int _checkDigit(String input) {
  var sum = 0;
  for (var i = 0; i < input.length; i++) {
    sum += int.parse(input[i]) * (i.isEven ? 1 : 3);
  }
  return (10 - sum % 10) % 10;
}
