enum EbookFileType { pdf, epub }

class EbookSection {
  const EbookSection(this.title, this.paragraphs);

  final String title;
  final List<String> paragraphs;
}

class EbookDocument {
  const EbookDocument({
    required this.path,
    required this.type,
    required this.title,
    required this.authors,
    required this.pageCount,
    required this.sections,
  });

  final String path;
  final EbookFileType type;
  final String title;
  final List<String> authors;
  final int pageCount;
  final List<EbookSection> sections;

  bool get isPdf => type == EbookFileType.pdf;
  int get length => isPdf ? pageCount : sections.length;

  EbookDocument movedTo(String newPath) => EbookDocument(
    path: newPath,
    type: type,
    title: title,
    authors: authors,
    pageCount: pageCount,
    sections: sections,
  );
}

typedef EbookPosition = ({int section, int paragraph});

List<String> ebookParagraphs(String text) {
  final chunks = <String>[];
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    var remaining = line.trim();
    while (remaining.length > 1500) {
      final space = remaining.lastIndexOf(' ', 1500);
      var end = space > 0 ? space : 1500;
      final unit = remaining.codeUnitAt(end - 1);
      if (unit >= 0xD800 && unit <= 0xDBFF) end--;
      chunks.add(remaining.substring(0, end));
      remaining = remaining.substring(end).trimLeft();
    }
    if (remaining.isNotEmpty) chunks.add(remaining);
  }
  return chunks;
}
