import '../../audio/domain/audio_book_data.dart';

enum BookFormat { paper, ebook, audio }

enum BookStatus { want, reading, finished, abandoned }

enum BookSource {
  catalog,
  googleBooks,
  openLibrary,
  librivox,
  localAudio,
  manual,
}

class BookDraft {
  const BookDraft({
    required this.title,
    this.originalTitle,
    this.authors = const [],
    this.isbn13,
    this.coverUrl,
    this.publisher,
    this.description,
    this.language,
    this.pageCount,
    this.publishedYear,
    this.genreIds = const [],
    this.format = BookFormat.paper,
    this.source = BookSource.manual,
    this.audio,
    this.readingDates,
  });
  final String title;
  final String? originalTitle,
      isbn13,
      coverUrl,
      publisher,
      description,
      language;
  final List<String> authors, genreIds;
  final int? pageCount, publishedYear;
  final BookFormat format;
  final BookSource source;
  final AudioBookData? audio;
  final ({BookStatus status, DateTime? start, DateTime? end})? readingDates;
}

class Book {
  const Book(
    this.id,
    this.draft,
    this.status, {
    this.rating,
    this.currentPage = 0,
    this.finishedAt,
    this.startedAt,
    this.abandonedAt,
    this.deleting = false,
    this.pendingSync = false,
    this.syncFailed = false,
    this.createdAt,
    this.updatedAt,
    this.lastSessionAt,
    this.tagId,
  });
  final String id;
  final BookDraft draft;
  final BookStatus status;
  final int? rating;
  final int currentPage;
  final String? tagId;
  final DateTime? createdAt,
      updatedAt,
      lastSessionAt,
      finishedAt,
      startedAt,
      abandonedAt;
  final bool deleting, pendingSync, syncFailed;
  String get title => draft.title;
  List<String> get authors => draft.authors;
  BookFormat get format => draft.format;
  String? get isbn13 => draft.isbn13;
}
