import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../domain/book.dart';

const emptyLibrary = 'Chưa có cuốn nào ở đây';
const scanIsbn = 'Quét mã ISBN';
const addBook = 'Thêm sách';

double bookToolbarHeight(BuildContext context) =>
    64 + (28 - MediaQuery.viewPaddingOf(context).top).clamp(0, 28).toDouble();

TextStyle bookTitleStyle({double size = 16}) => TextStyle(
  fontFamily: 'Literata',
  fontSize: size,
  height: 1.35,
  fontVariations: const [FontVariation('wght', 600)],
);

String formatLabel(BookFormat format) => switch (format) {
  BookFormat.paper => 'Sách giấy',
  BookFormat.ebook => 'Ebook',
  BookFormat.audio => 'Sách nói',
};

String statusLabel(BookStatus status) => switch (status) {
  BookStatus.reading => 'Đang đọc',
  BookStatus.want => 'Muốn đọc',
  BookStatus.finished => 'Đã đọc',
  BookStatus.abandoned => 'Bỏ dở',
};

String? sourceLabel(BookSource source) => switch (source) {
  BookSource.googleBooks => 'Google Books',
  BookSource.openLibrary => 'OpenLibrary',
  BookSource.catalog => 'Danh mục Readora',
  _ => null,
};

class BookCover extends StatelessWidget {
  const BookCover(
    this.draft, {
    super.key,
    required this.width,
    required this.height,
    this.readingLayout = false,
    this.audioLayout = false,
    this.bottomMonogram = false,
    this.placeholderColor,
  });
  final BookDraft draft;
  final double width;
  final double height;
  final bool readingLayout, audioLayout, bottomMonogram;
  final Color? placeholderColor;

  @override
  Widget build(BuildContext context) {
    final hash = draft.title.runes.fold(
      0,
      (value, rune) => (value * 31 + rune) % AppTokens.bookCoverPalette.length,
    );
    final fallbackColor = !readingLayout && !audioLayout
        ? AppTokens.bookCoverPalette[hash]
        : draft.format == BookFormat.audio
        ? AppTokens.readingCoverAudio
        : draft.genreIds.any((id) => id == 'history' || id == 'tech')
        ? AppTokens.readingCoverHistory
        : draft.genreIds.any((id) => id == 'world-lit' || id == 'vn-lit')
        ? AppTokens.readingCoverLiterature
        : AppTokens.bookCoverPalette[hash];
    late final fallback = ColoredBox(
      color: placeholderColor ?? fallbackColor,
      child: Stack(
        children: [
          Positioned.fill(
            left: 0,
            right: width * .94,
            child: const ColoredBox(color: AppTokens.bookCoverSpine),
          ),
          _fallbackLabel(context),
        ],
      ),
    );
    final url = draft.coverUrl;
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTokens.readingCoverRadius),
        child: url != null
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
                frameBuilder: (_, image, frame, sync) =>
                    sync || frame != null ? image : fallback,
              )
            : fallback,
      ),
    );
  }

  Widget _fallbackLabel(BuildContext context) {
    final padding = audioLayout
        ? const EdgeInsets.fromLTRB(
            AppTokens.space16,
            AppTokens.space8,
            AppTokens.space12,
            AppTokens.space12,
          )
        : readingLayout || bottomMonogram
        ? const EdgeInsets.fromLTRB(
            AppTokens.space8,
            AppTokens.space4,
            AppTokens.space4,
            AppTokens.space4,
          )
        : const EdgeInsets.all(AppTokens.space8);
    final title = draft.title.trim();
    final author = draft.authors
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .firstOrNull;
    final label = width >= 72
        ? _fitTitle(context, title, padding, hasAuthor: author != null)
        : null;

    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: padding,
        child: label == null
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text(
                  title.characters.firstOrNull?.toUpperCase() ?? '+',
                  style: bookTitleStyle(size: width * .4)
                      .copyWith(color: AppTokens.onPrimary),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.text, style: label.style, softWrap: false),
                  if (author != null) ...[
                    const SizedBox(height: AppTokens.space4),
                    Text(
                      author,
                      style: const TextStyle(
                        inherit: false,
                        fontFamily: AppTokens.uiFont,
                        color: AppTokens.onPrimary,
                        fontSize: 12,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  ({String text, TextStyle style})? _fitTitle(
    BuildContext context,
    String title,
    EdgeInsets padding, {
    required bool hasAuthor,
  }) {
    if (title.isEmpty) return null;
    final words = title.split(RegExp(r'\s+'));
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler,
    );
    final availableWidth = width - padding.horizontal;
    final authorHeight = hasAuthor
        ? scaler.scale(12) * 1.25 + AppTokens.space4
        : 0.0;
    final availableHeight = height - padding.vertical - authorHeight;
    final maxLines = width >= 120 ? 4 : 3;

    try {
      for (var size = width >= 120 ? 16.0 : 14.0; size >= 10; size--) {
        final style = bookTitleStyle(size: size)
            .copyWith(inherit: false, color: AppTokens.onPrimary, height: 1.2);
        final lines = _wrapTitle(words, painter, style, availableWidth);
        if (lines == null || lines.length > maxLines) continue;
        final text = lines.join('\n');
        painter.text = TextSpan(text: text, style: style);
        painter.layout();
        if (painter.height <= availableHeight) {
          return (text: text, style: style);
        }
      }
      return null;
    } finally {
      painter.dispose();
    }
  }

  static List<String>? _wrapTitle(
    List<String> words,
    TextPainter painter,
    TextStyle style,
    double maxWidth,
  ) {
    final lines = <String>[];
    var line = '';
    for (final word in words) {
      final candidate = line.isEmpty ? word : '$line $word';
      painter.text = TextSpan(text: candidate, style: style);
      painter.layout();
      if (painter.width <= maxWidth) {
        line = candidate;
        continue;
      }
      if (line.isEmpty) return null;
      lines.add(line);
      painter.text = TextSpan(text: word, style: style);
      painter.layout();
      if (painter.width > maxWidth) return null;
      line = word;
    }
    return [...lines, line];
  }
}
