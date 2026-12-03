import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../audio/domain/audio_book_data.dart';
import '../../audio/data/audio_repository.dart';
import '../../sessions/data/sessions_repository.dart';
import '../domain/book.dart';

abstract class BooksRepository {
  Stream<List<Book>> watchAll();
  Future<Book?> getById(String bookId);
  Future<Book?> findByIsbn(String isbn13);
  Future<String> create(BookDraft draft, {BookStatus status = BookStatus.want});
  Future<void> finish(
    String bookId,
    DateTime date, {
    int? rating,
    String? reflection,
  }) => Future.error(const AppException(AppStrings.finishBookError));
  Future<void> updatePage(String bookId, int page) =>
      Future.error(const AppException(AppStrings.sessionInvalidPage));
  Future<void> updateMetadata(String bookId, BookDraft draft) =>
      Future.error(const AppException(AppStrings.entriesInvalid));
  Future<void> updateReadingStatus(
    String bookId,
    BookStatus status,
    DateTime? startedAt,
    DateTime? endedAt,
  ) => Future.error(const AppException(AppStrings.bookStatusError));
  Future<void> delete(String bookId) =>
      Future.error(const AppException(AppStrings.bookDeleteError));
  Future<void> dispose() async {}
}

class FirestoreBooksRepository extends BooksRepository {
  FirestoreBooksRepository(FirebaseFirestore db, this._uid)
    : _books = db.collection(FirestorePaths.books(_uid)),
      _entries = db.collection(FirestorePaths.entries(_uid));
  final String _uid;
  DocumentReference<Map<String, dynamic>> get _account =>
      _books.firestore.doc(FirestorePaths.user(_uid));

  Future<int> _currentFinished(Transaction tx) async {
    final stats =
        (await tx.get(_account)).data()?['stats'] as Map<String, dynamic>?;
    return stats?['finishedBooks'] as int? ?? 0;
  }

  void _recordCompletion(Transaction tx, String id, int delta, int previous) {
    if (delta == 0) return;
    tx.update(_account, {
      'lastCountedBookId': id,
      'stats.finishedBooks': delta > 0
          ? FieldValue.increment(1)
          : _subtractOne(previous),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static Map<String, Object?> _dateFields(
    BookStatus status,
    DateTime? start,
    DateTime? end,
  ) {
    final dates = _resolveReadingDates(status, start, end);
    return {
      'status': status.name,
      'startedAt': dates.$1 == null ? null : Timestamp.fromDate(dates.$1!),
      'finishedAt': status == BookStatus.finished
          ? Timestamp.fromDate(dates.$2!)
          : null,
      'abandonedAt': status == BookStatus.abandoned
          ? Timestamp.fromDate(dates.$2!)
          : null,
    };
  }

  final CollectionReference<Map<String, dynamic>> _books;
  final CollectionReference<Map<String, dynamic>> _entries;

  @override
  Future<void> updateMetadata(String bookId, BookDraft draft) async {
    final title = toNfc(draft.title.trim());
    if (title.isEmpty ||
        title.length > 256 ||
        draft.authors.length > 20 ||
        (draft.pageCount != null && draft.pageCount! < 1)) {
      throw const AppException(AppStrings.entriesInvalid);
    }
    final duplicate = draft.isbn13 == null
        ? null
        : await findByIsbn(draft.isbn13!);
    if (duplicate != null && duplicate.id != bookId) {
      throw const AppException(AppStrings.duplicateBook);
    }
    final reference = _books.doc(bookId);
    await reference.firestore.runTransaction((tx) async {
      final stored = (await tx.get(reference)).data();
      if (stored == null ||
          (draft.pageCount != null &&
              (stored['currentPage'] as int? ?? 0) > draft.pageCount!)) {
        throw const AppException(AppStrings.sessionInvalidPage);
      }
      final dates = draft.readingDates;
      final delta = dates == null
          ? 0
          : _finishedDelta(stored['status'], dates.status);
      final finished = delta < 0 ? await _currentFinished(tx) : 0;
      final tagId = stored['tagId'] as String?;
      final tag = tagId == null
          ? null
          : reference.firestore.collection(FirestorePaths.tags).doc(tagId);
      final tagData = tag == null ? null : (await tx.get(tag)).data();
      final authors = draft.authors
          .map((author) => toNfc(author.trim()))
          .toList();
      tx.update(reference, {
        'title': title,
        'titleNorm': normalizeVi(title),
        'originalTitle': _optionalText(draft.originalTitle),
        'authors': authors,
        'authorsNorm': authors.map(normalizeVi).toList(),
        'isbn13': draft.isbn13,
        'pageCount': draft.pageCount,
        'publisher': _optionalText(draft.publisher),
        'publishedYear': draft.publishedYear,
        'description': _optionalText(draft.description),
        'genreIds': draft.genreIds,
        if (dates != null) ..._dateFields(dates.status, dates.start, dates.end),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _recordCompletion(tx, bookId, delta, finished);
      if (tag != null &&
          tagData?['bookId'] == bookId &&
          tagData?['status'] == 'active') {
        tx.update(tag, {
          'bookTitle': title,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
    // Re-read metadata per chunk so retries and overlapping edits converge.
    final entries =
        (await _entries.where('bookId', isEqualTo: bookId).get()).docs;
    for (var start = 0; start < entries.length; start += 100) {
      await reference.firestore.runTransaction((tx) async {
        final latest = (await tx.get(reference)).data();
        if (latest == null) return;
        final chunk = entries.skip(start).take(100).toList();
        final snapshots = await Future.wait(
          chunk.map((entry) => tx.get(entry.reference)),
        );
        for (final entry in snapshots) {
          if (!entry.exists || entry.data()?['bookId'] != bookId) continue;
          tx.update(entry.reference, {
            'bookTitle': latest['title'],
            'bookAuthors': latest['authors'],
            'bookFormat': latest['format'],
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });
    }
  }

  @override
  Future<void> updatePage(String bookId, int page) async {
    final reference = _books.doc(bookId);
    await reference.firestore.runTransaction((tx) async {
      final data = (await tx.get(reference)).data();
      final total = data?['pageCount'] as int?;
      if (data == null ||
          data['format'] == 'audio' ||
          page < 0 ||
          (total != null && page > total)) {
        throw const AppException(AppStrings.sessionInvalidPage);
      }
      tx.update(reference, {
        'currentPage': page,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> finish(
    String bookId,
    DateTime date, {
    int? rating,
    String? reflection,
  }) async {
    final book = _books.doc(bookId);
    final note = _optionalText(reflection);
    final canonical = _entries.doc('final_$bookId');
    final legacy = note == null
        ? <QueryDocumentSnapshot<Map<String, dynamic>>>[]
        : (await _entries
                  .where('bookId', isEqualTo: bookId)
                  .get(const GetOptions(source: Source.server)))
              .docs
              .where(
                (entry) =>
                    entry.id != canonical.id &&
                    entry.data()['noteKind'] == 'final',
              )
              .toList();
    legacy.sort((left, right) {
      final a = left.data()['updatedAt'] as Timestamp?;
      final b = right.data()['updatedAt'] as Timestamp?;
      return (b?.millisecondsSinceEpoch ?? 0).compareTo(
        a?.millisecondsSinceEpoch ?? 0,
      );
    });
    await book.firestore.runTransaction((tx) async {
      final stored = (await tx.get(book)).data();
      if (stored == null ||
          stored['deleting'] == true ||
          (rating != null && (rating < 1 || rating > 5))) {
        throw const AppException(AppStrings.finishBookError);
      }
      final existing = note == null ? null : await tx.get(canonical);
      final candidates = note == null
          ? <DocumentSnapshot<Map<String, dynamic>>>[]
          : await Future.wait(legacy.map((entry) => tx.get(entry.reference)));
      final previous = candidates
          .where((entry) => entry.data()?['noteKind'] == 'final')
          .toList();
      final entry = existing?.exists == true ? existing : previous.firstOrNull;
      final newNote = note != null && entry == null;
      final now = FieldValue.serverTimestamp();
      final dates = _resolveReadingDates(
        BookStatus.finished,
        (stored['startedAt'] as Timestamp?)?.toDate(),
        date,
      );
      final completed = Timestamp.fromDate(dates.$2!);
      tx.update(book, {
        'status': BookStatus.finished.name,
        'rating': rating,
        'finishedAt': completed,
        'startedAt': Timestamp.fromDate(dates.$1!),
        'abandonedAt': null,
        'updatedAt': now,
      });
      final becameFinished = stored['status'] != 'finished';
      if (becameFinished || newNote) {
        tx.update(_account, {
          if (becameFinished) ...{
            'lastCountedBookId': bookId,
            'stats.finishedBooks': FieldValue.increment(1),
          },
          if (newNote) ...{
            'lastCountedEntryId': canonical.id,
            'stats.entryCount': FieldValue.increment(1),
          },
          'updatedAt': now,
        });
      }
      if (note != null) {
        for (final duplicate in previous) {
          if (duplicate.id == entry?.id) continue;
          tx.update(duplicate.reference, {
            'noteKind': 'during',
            'updatedAt': now,
          });
        }
        if (entry != null) {
          tx.update(entry.reference, {
            'noteKind': 'final',
            'content': note,
            'contentNorm': normalizeVi(note),
            'updatedAt': now,
          });
          return;
        }
        tx.set(canonical, {
          'type': 'note',
          'noteKind': 'final',
          'content': note,
          'contentNorm': normalizeVi(note),
          'bookId': bookId,
          'bookTitle': stored['title'],
          'bookAuthors': stored['authors'],
          'bookFormat': stored['format'],
          'page': null,
          'sessionId': null,
          'reflection': null,
          'reflectionNorm': null,
          'audioRef': null,
          'source': 'manual',
          'favorite': false,
          'tags': [],
          'createdAt': now,
          'updatedAt': now,
        });
      }
    });
  }

  @override
  Future<void> updateReadingStatus(
    String bookId,
    BookStatus status,
    DateTime? startedAt,
    DateTime? endedAt,
  ) async {
    final book = _books.doc(bookId);
    await book.firestore.runTransaction((tx) async {
      final current = (await tx.get(book)).data();
      if (current == null || current['deleting'] == true) {
        throw const AppException(AppStrings.bookStatusError);
      }
      final delta = _finishedDelta(current['status'], status);
      final finished = delta < 0 ? await _currentFinished(tx) : 0;
      tx.update(book, {
        ..._dateFields(status, startedAt, endedAt),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _recordCompletion(tx, bookId, delta, finished);
    });
  }

  @override
  Future<void> delete(
    String bookId, {
    Future<void> Function()? onMarkedForDeletion,
  }) async {
    final book = _books.doc(bookId);
    final db = book.firestore;
    final profile = db.doc(FirestorePaths.user(_uid));
    final sessions = db.collection(FirestorePaths.sessions(_uid));
    final locked = await db.runTransaction((tx) async {
      final record = await tx.get(book);
      final data = record.data();
      if (data == null) return null;
      final activeId = (await tx.get(sessions.doc('_active')))
          .data()?['sessionId'];
      if (activeId is String &&
          (await tx.get(sessions.doc(activeId))).data()?['bookId'] == bookId) {
        throw const AppException(AppStrings.sessionAlreadyActive);
      }
      if (data['deleting'] != true) {
        tx.update(book, {
          'deleting': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return _decode(record);
    });
    await onMarkedForDeletion?.call();
    if (locked == null) return;

    const server = GetOptions(source: Source.server);
    final sessionRepo = SessionsRepository(db, _uid);
    final relatedSessions = await sessions
        .where('bookId', isEqualTo: bookId)
        .get(server);
    for (final session in relatedSessions.docs) {
      await sessionRepo.delete(session.id);
    }
    final relatedEntries = await _entries
        .where('bookId', isEqualTo: bookId)
        .get(server);
    for (final entry in relatedEntries.docs) {
      await db.runTransaction((tx) async {
        final item = (await tx.get(entry.reference)).data();
        if (item == null) return;
        final stats =
            (await tx.get(profile)).data()?['stats'] as Map<String, dynamic>? ??
            {};
        tx.delete(entry.reference);
        tx.update(profile, {
          'lastDeletedBookEntryId': entry.id,
          'stats.entryCount': _subtractOne(stats['entryCount']),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    }

    if (locked.draft.audio case final audio? when audio.source == 'local') {
      final importer = LocalAudioImporter();
      if (audio.localDeviceId == await importer.deviceId()) {
        await importer.discard(audio, strict: true);
      }
    }
    await db.runTransaction((tx) async {
      final item = (await tx.get(book)).data();
      if (item == null) return;
      final stats =
          (await tx.get(profile)).data()?['stats'] as Map<String, dynamic>? ??
          {};
      final tagId = item['tagId'];
      final tag = tagId is String
          ? db.collection(FirestorePaths.tags).doc(tagId)
          : null;
      final tagData = tag == null ? null : (await tx.get(tag)).data();
      if (tagData?['bookId'] == bookId && tagData?['ownerUid'] == _uid) {
        tx.update(tag!, {
          'bookId': null,
          'bookTitle': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      tx.delete(book);
      tx.update(profile, {
        'lastDeletedBookId': bookId,
        'stats.totalBooks': _subtractOne(stats['totalBooks']),
        if (item['status'] == 'finished')
          'stats.finishedBooks': _subtractOne(stats['finishedBooks']),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static int _subtractOne(Object? value) =>
      ((value as int? ?? 0) - 1).clamp(0, 1 << 53);

  @override
  Stream<List<Book>> watchAll() => _books
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(_decode).toList());

  @override
  Future<Book?> getById(String bookId) async {
    final snapshot = await _books.doc(bookId).get();
    return snapshot.exists ? _decode(snapshot) : null;
  }

  @override
  Future<Book?> findByIsbn(String isbn13) async {
    final result = await _books
        .where('isbn13', isEqualTo: isbn13)
        .limit(1)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 5));
    return result.docs.isEmpty ? null : _decode(result.docs.first);
  }

  @override
  Future<String> create(
    BookDraft draft, {
    BookStatus status = BookStatus.want,
  }) async {
    return syncCreation(
      reserveId(draft.isbn13),
      creationFields(draft, status),
      allowExisting: false,
    );
  }

  String reserveId(String? isbn) =>
      isbn == null ? _books.doc().id : 'isbn_$isbn';

  static Map<String, dynamic> creationFields(
    BookDraft draft,
    BookStatus status,
  ) {
    final now = Timestamp.now();
    final title = toNfc(draft.title.trim());
    final authors = draft.authors.map((value) => toNfc(value.trim())).toList();
    final dates = draft.readingDates;
    if (title.isEmpty || title.length > 256 || authors.length > 20) {
      throw const AppException(AppStrings.entriesInvalid);
    }
    return {
      'title': title,
      'titleNorm': normalizeVi(title),
      'originalTitle': _optionalText(draft.originalTitle),
      'authors': authors,
      'authorsNorm': authors.map(normalizeVi).toList(),
      'isbn13': draft.isbn13,
      'coverUrl': draft.coverUrl,
      'pageCount': draft.pageCount,
      'publisher': _optionalText(draft.publisher),
      'publishedYear': draft.publishedYear,
      'description': _optionalText(draft.description),
      'language': _optionalText(draft.language),
      'format': draft.format.name,
      'genreIds': draft.genreIds,
      'status': status.name,
      ..._dateFields(status, dates?.start, dates?.end),
      'currentPage': 0,
      'rating': null,
      'totalReadingSec': 0,
      'sessionCount': 0,
      'lastSessionAt': null,
      'tagId': null,
      'catalogId': draft.source == BookSource.catalog ? draft.isbn13 : null,
      'source': _sourceName(draft.source),
      'audio': draft.audio?.toMap(),
      'createdAt': now,
      'updatedAt': now,
    };
  }

  Future<String> syncCreation(
    String id,
    Map<String, dynamic> fields, {
    bool allowExisting = true,
  }) async {
    final reference = _books.doc(id);
    if (fields['isbn13'] case final String isbn) {
      final prior = await _books
          .where('isbn13', isEqualTo: isbn)
          .limit(1)
          .get(const GetOptions(source: Source.server));
      if (prior.docs.isNotEmpty) {
        return _acceptExistingBook(prior.docs.first, allowExisting);
      }
    }
    return _books.firestore.runTransaction((tx) async {
      final current = await tx.get(reference);
      if (current.exists) return _acceptExistingBook(current, allowExisting);
      final now = FieldValue.serverTimestamp();
      tx.set(reference, {...fields, 'createdAt': now, 'updatedAt': now});
      tx.update(_account, {
        'lastCountedBookId': id,
        'stats.totalBooks': FieldValue.increment(1),
        if (fields['status'] == 'finished')
          'stats.finishedBooks': FieldValue.increment(1),
        'updatedAt': now,
      });
      return id;
    });
  }

  static String _acceptExistingBook(
    DocumentSnapshot<Map<String, dynamic>> book,
    bool allowExisting,
  ) {
    if (book.data()?['deleting'] == true) {
      throw const AppException(AppStrings.bookDeletePending);
    }
    if (!allowExisting) throw const AppException(AppStrings.duplicateBook);
    return book.id;
  }

  static String? _optionalText(String? value) =>
      value?.trim().isNotEmpty == true ? toNfc(value!.trim()) : null;

  static String _sourceName(BookSource source) => switch (source) {
    BookSource.googleBooks => 'google_books',
    BookSource.openLibrary => 'open_library',
    BookSource.localAudio => 'local_audio',
    _ => source.name,
  };

  static Book _decode(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    return fromFields(snapshot.id, snapshot.data()!);
  }

  static Book fromFields(
    String id,
    Map<String, dynamic> data, {
    bool pendingSync = false,
    bool syncFailed = false,
  }) {
    return Book(
      id,
      BookDraft(
        title: data['title'] as String,
        originalTitle: data['originalTitle'] as String?,
        authors: List<String>.from(data['authors'] as List),
        isbn13: data['isbn13'] as String?,
        coverUrl: data['coverUrl'] as String?,
        publisher: data['publisher'] as String?,
        description: data['description'] as String?,
        language: data['language'] as String?,
        pageCount: data['pageCount'] as int?,
        publishedYear: data['publishedYear'] as int?,
        genreIds: List<String>.from(data['genreIds'] as List),
        format: BookFormat.values.byName(data['format'] as String),
        audio: data['audio'] is Map<String, dynamic>
            ? AudioBookData.fromMap(data['audio'] as Map<String, dynamic>)
            : null,
        source: BookSource.values.firstWhere(
          (source) => _sourceName(source) == data['source'],
          orElse: () => BookSource.manual,
        ),
      ),
      BookStatus.values.byName(data['status'] as String),
      rating: data['rating'] as int?,
      currentPage: data['currentPage'] as int,
      finishedAt: (data['finishedAt'] as Timestamp?)?.toDate(),
      startedAt: (data['startedAt'] as Timestamp?)?.toDate(),
      abandonedAt: (data['abandonedAt'] as Timestamp?)?.toDate(),
      deleting: data['deleting'] == true,
      pendingSync: pendingSync,
      syncFailed: syncFailed,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      lastSessionAt: (data['lastSessionAt'] as Timestamp?)?.toDate(),
      tagId: data['tagId'] as String?,
    );
  }
}

class PreviewBooksRepository extends BooksRepository {
  final List<Book> _books = [];
  final _changes = StreamController<List<Book>>.broadcast();
  int _id = 0;

  @override
  Stream<List<Book>> watchAll() async* {
    yield List.unmodifiable(_books);
    yield* _changes.stream;
  }

  @override
  Future<Book?> getById(String bookId) async =>
      _books.where((book) => book.id == bookId).firstOrNull;

  @override
  Future<Book?> findByIsbn(String isbn13) async =>
      _books.where((book) => book.isbn13 == isbn13).firstOrNull;

  @override
  Future<String> create(
    BookDraft draft, {
    BookStatus status = BookStatus.want,
  }) async {
    if (draft.isbn13 case final isbn?) {
      if (await findByIsbn(isbn) != null) {
        throw const AppException(AppStrings.duplicateBook);
      }
    }
    final id = 'demo-${++_id}';
    final now = DateTime.now();
    final selected = draft.readingDates;
    final dates = _resolveReadingDates(status, selected?.start, selected?.end);
    _books.insert(
      0,
      Book(
        id,
        draft,
        status,
        createdAt: now,
        updatedAt: now,
        startedAt: dates.$1,
        finishedAt: status == BookStatus.finished ? dates.$2 : null,
        abandonedAt: status == BookStatus.abandoned ? dates.$2 : null,
      ),
    );
    _changes.add(List.unmodifiable(_books));
    return id;
  }

  @override
  Future<void> updateMetadata(String bookId, BookDraft draft) async {
    final index = _books.indexWhere((book) => book.id == bookId);
    if (index < 0 || draft.title.trim().isEmpty) {
      throw const AppException(AppStrings.entriesInvalid);
    }
    final old = _books[index];
    final duplicate = draft.isbn13 == null
        ? null
        : await findByIsbn(draft.isbn13!);
    if (duplicate != null && duplicate.id != bookId) {
      throw const AppException(AppStrings.duplicateBook);
    }
    if (draft.pageCount != null && old.currentPage > draft.pageCount!) {
      throw const AppException(AppStrings.sessionInvalidPage);
    }
    final selected = draft.readingDates;
    final status = selected?.status ?? old.status;
    final dates = selected == null
        ? null
        : _resolveReadingDates(status, selected.start, selected.end);
    _books[index] = Book(
      old.id,
      draft,
      status,
      currentPage: old.currentPage,
      rating: old.rating,
      startedAt: dates == null ? old.startedAt : dates.$1,
      finishedAt: dates == null
          ? old.finishedAt
          : (status == BookStatus.finished ? dates.$2 : null),
      abandonedAt: dates == null
          ? old.abandonedAt
          : (status == BookStatus.abandoned ? dates.$2 : null),
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
      lastSessionAt: old.lastSessionAt,
      tagId: old.tagId,
    );
    _changes.add(List.unmodifiable(_books));
  }

  @override
  Future<void> updatePage(String bookId, int page) async {
    final index = _books.indexWhere((book) => book.id == bookId);
    if (index < 0) throw const AppException(AppStrings.sessionInvalidPage);
    final old = _books[index];
    if (old.format == BookFormat.audio ||
        page < 0 ||
        (old.draft.pageCount != null && page > old.draft.pageCount!)) {
      throw const AppException(AppStrings.sessionInvalidPage);
    }
    _books[index] = Book(
      old.id,
      old.draft,
      old.status,
      currentPage: page,
      rating: old.rating,
      finishedAt: old.finishedAt,
      startedAt: old.startedAt,
      abandonedAt: old.abandonedAt,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
      lastSessionAt: old.lastSessionAt,
      tagId: old.tagId,
    );
    _changes.add(List.unmodifiable(_books));
  }

  @override
  Future<void> finish(
    String bookId,
    DateTime date, {
    int? rating,
    String? reflection,
  }) async {
    final index = _books.indexWhere((book) => book.id == bookId);
    if (index < 0) throw const AppException(AppStrings.finishBookError);
    final old = _books[index];
    final dates = _resolveReadingDates(
      BookStatus.finished,
      old.startedAt,
      date,
    );
    _books[index] = Book(
      old.id,
      old.draft,
      BookStatus.finished,
      rating: rating,
      currentPage: old.currentPage,
      startedAt: dates.$1,
      finishedAt: dates.$2,
      tagId: old.tagId,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
      lastSessionAt: old.lastSessionAt,
    );
    _changes.add(List.unmodifiable(_books));
  }

  @override
  Future<void> updateReadingStatus(
    String bookId,
    BookStatus status,
    DateTime? startedAt,
    DateTime? endedAt,
  ) async {
    final index = _books.indexWhere((book) => book.id == bookId);
    if (index < 0) throw const AppException(AppStrings.bookStatusError);
    final old = _books[index];
    final dates = _resolveReadingDates(status, startedAt, endedAt);
    _books[index] = Book(
      old.id,
      old.draft,
      status,
      rating: old.rating,
      currentPage: old.currentPage,
      startedAt: dates.$1,
      finishedAt: status == BookStatus.finished ? dates.$2 : null,
      abandonedAt: status == BookStatus.abandoned ? dates.$2 : null,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
      lastSessionAt: old.lastSessionAt,
      tagId: old.tagId,
    );
    _changes.add(List.unmodifiable(_books));
  }

  @override
  Future<void> delete(String bookId) async {
    _books.removeWhere((book) => book.id == bookId);
    _changes.add(List.unmodifiable(_books));
  }

  @override
  Future<void> dispose() => _changes.close();
}

(DateTime?, DateTime?) _resolveReadingDates(
  BookStatus status,
  DateTime? start,
  DateTime? end,
) {
  final now = DateTime.now();
  final terminal =
      status == BookStatus.finished || status == BookStatus.abandoned;
  final selectedEnd = terminal ? end ?? now : null;
  final first =
      start ?? (status == BookStatus.want ? null : selectedEnd ?? now);
  final last =
      first != null &&
          selectedEnd != null &&
          first.isAfter(selectedEnd) &&
          first.year == selectedEnd.year &&
          first.month == selectedEnd.month &&
          first.day == selectedEnd.day
      ? first
      : selectedEnd;
  if ((first?.isAfter(now) ?? false) ||
      (last?.isAfter(now) ?? false) ||
      (first != null && last != null && first.isAfter(last))) {
    throw const AppException(AppStrings.bookStatusError);
  }
  return (first, last);
}

int _finishedDelta(Object? previous, BookStatus next) =>
    (next == BookStatus.finished ? 1 : 0) - (previous == 'finished' ? 1 : 0);
