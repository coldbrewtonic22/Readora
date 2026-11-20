import 'package:flutter_test/flutter_test.dart';
import 'package:readora/core/utils/vi_normalizer.dart';
import 'package:readora/features/entries/domain/entry_search_query.dart';

void main() {
  test('finds Vietnamese without diacritics and ranks contiguous phrases', () {
    final query = EntrySearchQuery('HANH PHUC');
    expect(query.score('Một khoảnh khắc hạnh phúc!'), 1);
    expect(query.score('Hạnh và Phúc'), 0);
    expect(query.score('Chúc bạn nhiều hạnh'), isNull);
  });

  test('keeps a quoted phrase together and matches the other terms', () {
    final query = EntrySearchQuery('"hanh phuc" dem');
    expect(query.score('Đêm trắng: hạnh phúc'), 0);
    expect(query.score('Đêm nay Hạnh gọi Phúc'), isNull);
    expect(query.score('hạnh phúc'), isNull);
  });

  test('normalizes combining marks and highlights the displayed words', () {
    final query = EntrySearchQuery('duong "hanh phuc"');
    final display = toNfc('Đường đến ha\u0323nh phu\u0301c');
    final highlighted = query
        .highlights(display)
        .map((match) => display.substring(match.start, match.end));
    expect(query.score(display), 0);
    expect(highlighted, ['Đường', 'hạnh phúc']);
    expect(EntrySearchQuery(' "" ').score(display), isNull);
  });
}
