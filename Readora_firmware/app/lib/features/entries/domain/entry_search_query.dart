import '../../../core/utils/vi_normalizer.dart';

/// Vietnamese search with term intersection and quoted phrases.
class EntrySearchQuery {
  EntrySearchQuery(String value) : source = value.trim() {
    _terms = [
      for (final match in RegExp(
        r'"([^"]+)"|[^\s"]+',
      ).allMatches(_normalize(source)))
        if ((match.group(1) ?? match.group(0)!).trim() case final term
            when term.isNotEmpty)
          term,
    ];
    _phrase = _terms.join(' ');
    final ordered = {if (_phrase.isNotEmpty) _phrase, ..._terms}.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    _highlight = ordered.isEmpty
        ? null
        : RegExp(ordered.map(RegExp.escape).join('|'));
  }

  final String source;
  late final List<String> _terms;
  late final String _phrase;
  late final RegExp? _highlight;

  bool get isEmpty => _terms.isEmpty;

  /// Returns null for no match and ranks a contiguous phrase first.
  int? score(String text) {
    final normalized = _normalize(text);
    if (isEmpty || !_terms.every(normalized.contains)) return null;
    return normalized.contains(_phrase) ? 1 : 0;
  }

  /// Offsets refer to the NFC display text and preserve accented characters.
  Iterable<Match> highlights(String displayText) {
    final normalized = normalizeVi(displayText);
    if (normalized.length != displayText.length) return const [];
    return _highlight?.allMatches(normalized) ?? const [];
  }
}

String _normalize(String value) =>
    normalizeVi(toNfc(value)).replaceAll(RegExp(r'\s+'), ' ').trim();
