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
  static const _colors = [
    Color(0xFF2A5C4F),
    Color(0xFF79483F),
    Color(0xFF4C5977),
    Color(0xFF765578),
    Color(0xFF6C5837),
    Color(0xFF3E6564),
    Color(0xFF435237),
    Color(0xFF785437),
  ];

  @override
  Widget build(BuildContext context) {
    final hash = draft.title.runes.fold(
      0,
      (value, rune) => (value * 31 + rune) % 8,
    );
    final fallbackColor = !readingLayout && !audioLayout
        ? _colors[hash]
        : draft.format == BookFormat.audio
        ? AppTokens.readingCoverAudio
        : draft.genreIds.any((id) => id == 'history' || id == 'tech')
        ? AppTokens.readingCoverHistory
        : draft.genreIds.any((id) => id == 'world-lit' || id == 'vn-lit')
        ? AppTokens.readingCoverLiterature
        : _colors[hash];
    final fallback = ColoredBox(
      color: placeholderColor ?? fallbackColor,
      child: Stack(
        children: [
          Positioned.fill(
            left: 0,
            right: width * .94,
            child: const ColoredBox(color: Color(0x26000000)),
          ),
          if (audioLayout)
            Positioned(
              left: AppTokens.space16,
              right: AppTokens.space12,
              bottom: AppTokens.space12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    draft.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: bookTitleStyle().copyWith(
                      color: AppTokens.readingInk,
                    ),
                  ),
                  if (draft.authors.isNotEmpty)
                    Text(
                      draft.authors.first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.readingInk,
                      ),
                    ),
                ],
              ),
            )
          else
            Align(
              alignment: readingLayout || bottomMonogram || width >= 72
                  ? Alignment.bottomLeft
                  : Alignment.center,
              child: Padding(
                padding: readingLayout || bottomMonogram
                    ? const EdgeInsets.fromLTRB(9, 6, 6, 6)
                    : EdgeInsets.all(width >= 72 ? 8 : 0),
                child: Text(
                  width >= 72 && draft.title.trim().isNotEmpty
                      ? draft.title.trim()
                      : draft.title
                                .trim()
                                .characters
                                .firstOrNull
                                ?.toUpperCase() ??
                            '+',
                  maxLines: readingLayout && width >= 72 ? 3 : 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      bookTitleStyle(
                        size: width >= 72
                            ? (readingLayout ? 9.5 : 14)
                            : width * .4,
                      ).copyWith(
                        color: Colors.white,
                        height: readingLayout ? 1.25 : null,
                      ),
                ),
              ),
            ),
        ],
      ),
    );
    final url = draft.coverUrl;
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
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
}
