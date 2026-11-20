import 'package:unorm_dart/unorm_dart.dart' as unorm;

const _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final _letters = {
  for (final group in _groups.entries)
    for (final letter in group.value.split('')) letter: group.key,
};

String toNfc(String input) => unorm.nfc(input);

String normalizeVi(String input) => input
    .toLowerCase()
    .split('')
    .map((letter) => _letters[letter] ?? letter)
    .join();
