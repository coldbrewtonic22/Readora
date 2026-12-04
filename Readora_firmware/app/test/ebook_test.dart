import 'package:flutter_test/flutter_test.dart';
import 'package:readora/features/ebook/domain/ebook.dart';

void main() {
  test('keeps Vietnamese text and drops empty lines', () {
    expect(ebookParagraphs(' Đêm trắng \r\n\r\n  Tiếng Việt '), [
      'Đêm trắng',
      'Tiếng Việt',
    ]);
    expect(ebookParagraphs(' \n\t '), isEmpty);
  });

  test('splits overlong paragraphs without breaking surrogate pairs', () {
    final source = '${'a' * 1499}🪶đoạn';
    final segments = ebookParagraphs(source);
    expect(segments.length, 2);
    expect(segments.first.length, 1499);
    expect(segments.last, '🪶đoạn');
    expect(segments.join(), source);
  });
}
