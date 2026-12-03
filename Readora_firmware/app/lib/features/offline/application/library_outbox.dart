import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/data/books_repository.dart';
import '../../books/domain/book.dart';
import '../../entries/data/entries_repository.dart';

final libraryOutboxProvider = Provider<LibraryOutbox?>((ref) {
  final owner = ref.watch(activeAccountIdProvider);
  if (!ref.watch(firebaseEnabledProvider) || owner == null || owner.isEmpty) {
    return null;
  }
  final db = FirebaseFirestore.instance;
  final books = FirestoreBooksRepository(db, owner);
  final entries = EntriesRepository(db, owner);
  final outbox = LibraryOutbox(
    owner: owner,
    file: getApplicationSupportDirectory().then(
      (folder) => File(
        '${folder.path}/readora-outbox-${Uri.encodeComponent(owner)}.json',
      ),
    ),
    authorize: () async {
      if (FirebaseAuth.instance.currentUser?.uid != owner) return false;
      final profile = await db
          .doc(FirestorePaths.user(owner))
          .get(const GetOptions(source: Source.server));
      return FirebaseAuth.instance.currentUser?.uid == owner &&
          profile.data()?['status'] == 'active';
    },
    writeBook: books.syncCreation,
    writeNewBook: (id, fields) =>
        books.syncCreation(id, fields, allowExisting: false),
    writeEntry: entries.syncCreation,
  );
  ref.onDispose(outbox.close);
  return outbox;
});

final libraryPendingProvider =
    StreamProvider<({String owner, List<LibraryWrite> writes})?>((ref) {
      final queue = ref.watch(libraryOutboxProvider);
      return queue == null
          ? Stream.value(null)
          : queue.watch().map((writes) => (owner: queue.owner, writes: writes));
    });

List<LibraryWrite> pendingLibraryFor(Ref ref) {
  final owner = ref.watch(activeAccountIdProvider);
  final pending = ref.watch(libraryPendingProvider).asData?.value;
  return pending?.owner == owner ? pending?.writes ?? const [] : const [];
}

class LibraryWrite {
  const LibraryWrite(this.id, this.isBook, this.fields, {this.failed = false});
  final String id;
  final bool isBook, failed;
  final Map<String, dynamic> fields;

  factory LibraryWrite.fromMap(Map<String, dynamic> value) => LibraryWrite(
    value['id'] as String,
    value['book'] as bool,
    value['fields'] as Map<String, dynamic>,
    failed: value['failed'] == true,
  );

  Map<String, Object> toMap() => {
    'id': id,
    'book': isBook,
    'fields': fields,
    'failed': failed,
  };
}

class LibraryOutbox {
  LibraryOutbox({
    required this.owner,
    required this.file,
    required this.authorize,
    required this.writeBook,
    this.writeNewBook,
    required this.writeEntry,
    Duration retryInterval = const Duration(seconds: 6),
  }) {
    _ready = (_writesByOwner[owner] ?? Future<void>.value()).then(
      (_) => _load(),
    );
    // A storage error remains observable to the screen and later saves.
    unawaited(
      _ready.then((_) => flush(), onError: (Object _, StackTrace _) {}),
    );
    _timer = Timer.periodic(retryInterval, (_) => unawaited(flush()));
  }

  final String owner;
  final Future<File> file;
  final Future<bool> Function() authorize;
  final Future<String> Function(String, Map<String, dynamic>) writeBook;
  final Future<String> Function(String, Map<String, dynamic>)? writeNewBook;
  final Future<void> Function(String, Map<String, dynamic>) writeEntry;
  final _updates = StreamController<List<LibraryWrite>>.broadcast();
  List<LibraryWrite> _writes = const [];
  late final Future<void> _ready;
  late final Timer _timer;
  static final _writesByOwner = <String, Future<void>>{};
  bool _closed = false, _syncing = false;
  LibraryWrite? _inFlight;
  final _savingBooks = <String>{};
  final _deletingBooks = <String>{};

  Stream<List<LibraryWrite>> watch() async* {
    await _ready;
    if (_closed) return;
    // Subscribe before publishing the initial snapshot.
    final events = StreamController<List<LibraryWrite>>();
    final subscription = _updates.stream.listen(
      events.add,
      onDone: events.close,
    );
    try {
      yield _writes;
      yield* events.stream;
    } finally {
      await subscription.cancel();
      unawaited(events.close());
    }
  }

  Future<void> _load() async {
    final target = await file;
    if (!await target.exists()) return;
    final response = jsonDecode(
      await target.readAsString(),
      reviver: (_, value) {
        if (value is Map && value.length == 1 && value['@timestamp'] is int) {
          return Timestamp.fromMicrosecondsSinceEpoch(
            value['@timestamp'] as int,
          );
        }
        return value;
      },
    ) as List;
    _writes = List.unmodifiable(
      response.cast<Map<String, dynamic>>().map(LibraryWrite.fromMap),
    );
  }

  Future<void> _change(List<LibraryWrite> Function(List<LibraryWrite>) build) {
    final operation = (_writesByOwner[owner] ?? Future<void>.value()).then((
      _,
    ) async {
      await _ready;
      if (_closed) throw const AppException(AppStrings.setupPending);
      final rows = build(_writes);
      if (identical(rows, _writes)) return;
      final target = await file;
      final temp = File('${target.path}.tmp');
      await target.parent.create(recursive: true);
      final json = jsonEncode(
        rows.map((row) => row.toMap()).toList(),
        toEncodable: (Object? value) => value is Timestamp
            ? {'@timestamp': value.microsecondsSinceEpoch}
            : throw UnsupportedError('Unknown outbox data type'),
      );
      await temp.writeAsString(json, flush: true);
      await temp.rename(target.path);
      _writes = List.unmodifiable(rows);
      if (!_closed) _updates.add(_writes);
    });
    final pending = operation.then(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _writesByOwner[owner] = pending;
    unawaited(
      pending.then((_) {
        if (identical(_writesByOwner[owner], pending)) {
          _writesByOwner.remove(owner);
        }
      }),
    );
    return operation;
  }

  Future<bool> saveBook(String id, Map<String, dynamic> fields) async {
    await _ready;
    if (_closed) throw const AppException(AppStrings.setupPending);
    if (_deletingBooks.contains(id)) {
      throw const AppException(AppStrings.bookDeletePending);
    }
    if (_writes.any((row) => row.isBook && row.id == id) ||
        !_savingBooks.add(id)) {
      throw const AppException(AppStrings.duplicateBook);
    }

    final write = Future.sync(() => (writeNewBook ?? writeBook)(id, fields));
    try {
      try {
        final savedId = await write.timeout(const Duration(seconds: 5));
        if (savedId != id) throw const AppException(AppStrings.duplicateBook);
        return true;
      } on TimeoutException {
        // A late commit and a queued retry use the same document ID.
      } on FirebaseException catch (error) {
        if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
          rethrow;
        }
      }

      await add(LibraryWrite(id, true, fields));
      return false;
    } finally {
      // A timed-out request can still finish on the server.
      unawaited(
        write.then<void>((_) {}, onError: (Object _, StackTrace _) {}).then((
          _,
        ) {
          _savingBooks.remove(id);
          if (_writes.isNotEmpty) unawaited(flush());
        }),
      );
    }
  }

  Future<void> deleteBook(
    Book book,
    Future<void> Function(Future<void> Function() clearPending) deleteRemote,
  ) async {
    await _ready;
    if (_closed) throw const AppException(AppStrings.setupPending);
    final ids = {book.id, if (book.isbn13 case final isbn?) 'isbn_$isbn'};
    final inFlight = _inFlight;
    if (ids.any(_savingBooks.contains) ||
        ids.any(_deletingBooks.contains) ||
        (inFlight != null && ids.contains(_bookIdOf(inFlight)))) {
      throw const AppException(AppStrings.librarySyncBusy);
    }

    _deletingBooks.addAll(ids);
    try {
      await deleteRemote(
        () => _change((rows) {
          if (!rows.any((row) => ids.contains(_bookIdOf(row)))) return rows;
          return rows.where((row) => !ids.contains(_bookIdOf(row))).toList();
        }),
      );
    } finally {
      _deletingBooks.removeAll(ids);
      if (_writes.isNotEmpty) unawaited(flush());
    }
  }

  String? _bookIdOf(LibraryWrite row) =>
      row.isBook ? row.id : row.fields['bookId'] as String?;

  bool _canFlush(LibraryWrite row) =>
      !_deletingBooks.contains(_bookIdOf(row)) &&
      (!row.isBook || !_savingBooks.contains(row.id));

  Future<void> add(LibraryWrite write) async {
    if (_closed) throw const AppException(AppStrings.setupPending);
    await _change((rows) {
      if (_deletingBooks.contains(_bookIdOf(write))) {
        throw const AppException(AppStrings.bookDeletePending);
      }
      if (rows.any((row) => row.isBook == write.isBook && row.id == write.id)) {
        throw const AppException(AppStrings.duplicateBook);
      }
      return [...rows, write];
    });
    unawaited(flush());
  }

  Future<void> retry(String id) async {
    await _change(
      (rows) => [
        for (final row in rows)
          row.id == id ? LibraryWrite(row.id, row.isBook, row.fields) : row,
      ],
    );
    unawaited(flush());
  }

  Future<void> discard(String id) => _change((rows) {
    if (_inFlight?.id == id ||
        _savingBooks.contains(id) ||
        rows.any(
          (row) => row.id != id && !row.isBook && row.fields['bookId'] == id,
        )) {
      throw const AppException(AppStrings.librarySyncBusy);
    }
    return rows.where((row) => row.id != id).toList();
  });

  Future<void> flush() async {
    if (_closed || _syncing) return;
    _syncing = true;
    try {
      await _ready;
      if (_closed || _writes.isEmpty) return;
      while (!_closed) {
        final failureBooks = {
          for (final row in _writes)
            if (row.isBook && row.failed) row.id,
        };
        final next = _writes
            .where(
              (row) =>
                  !row.failed &&
                  _canFlush(row) &&
                  (row.isBook || !failureBooks.contains(row.fields['bookId'])),
            )
            .firstOrNull;
        if (next == null || !await authorize() || _closed) return;
        if (!_writes.contains(next) || !_canFlush(next)) continue;
        _inFlight = next;
        try {
          final actual = next.isBook
              ? await writeBook(next.id, next.fields)
              : null;
          if (!next.isBook) await writeEntry(next.id, next.fields);
          await _change(
            (rows) => [
              for (final row in rows)
                if (row.id != next.id)
                  if (actual != null &&
                      actual != next.id &&
                      !row.isBook &&
                      row.fields['bookId'] == next.id)
                    LibraryWrite(row.id, false, {
                      ...row.fields,
                      'bookId': actual,
                    })
                  else
                    row,
            ],
          );
        } on AppException {
          await _markFailed(next);
        } on FirebaseException catch (error) {
          if (!{
                'permission-denied',
                'invalid-argument',
                'not-found',
              }.contains(error.code) ||
              _closed ||
              !await authorize()) {
            return;
          }
          await _markFailed(next);
        } finally {
          _inFlight = null;
        }
      }
    } on Exception {
      // The durable file stays intact until a later attempt succeeds.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _markFailed(LibraryWrite write) => _change(
    (rows) => [
      for (final row in rows)
        row.id == write.id
            ? LibraryWrite(row.id, row.isBook, row.fields, failed: true)
            : row,
    ],
  );

  void close() {
    _closed = true;
    _timer.cancel();
    unawaited(_updates.close());
  }
}

Future<bool> saveBookWithOutbox(
  LibraryOutbox queue,
  FirestoreBooksRepository books,
  BookDraft draft,
  BookStatus status,
) => queue.saveBook(
  books.reserveId(draft.isbn13),
  FirestoreBooksRepository.creationFields(draft, status),
);

Future<void> queueEntry(
  LibraryOutbox queue,
  EntriesRepository entries,
  EntryDraft draft,
  Book book,
) async {
  final page = draft.page;
  if (page != null &&
      (page < 0 ||
          (book.draft.pageCount != null && page > book.draft.pageCount!))) {
    throw const AppException(AppStrings.sessionInvalidPage);
  }
  await queue.add(
    LibraryWrite(entries.reserveId(), false, {
      ...EntriesRepository.creationFields(draft),
      'bookTitle': book.title,
      'bookAuthors': book.authors,
      'bookFormat': book.format.name,
    }),
  );
}
