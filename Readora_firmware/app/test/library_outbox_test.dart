import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/offline/application/library_outbox.dart';

const _isbn = '9780141036144';
const _isbnId = 'isbn_$_isbn';
const _legacyBook = Book(
  'legacy-book',
  BookDraft(title: 'A book', isbn13: _isbn),
  BookStatus.want,
);

void main() {
  test(
    'book saves directly online, and only transient failures queue',
    () async {
      final directory = await Directory.systemTemp.createTemp('readora-save-');
      addTearDown(() => directory.delete(recursive: true));
      final target = File('${directory.path}/queue.json');
      var online = true;
      final attempts = <String>[];
      final queue = LibraryOutbox(
        owner: 'reader-online-save',
        file: Future.value(target),
        authorize: () async => online,
        writeBook: (id, fields) async {
          attempts.add(id);
          if (id == 'denied') {
            throw FirebaseException(
              plugin: 'firestore',
              code: 'permission-denied',
            );
          }
          if (!online) {
            throw FirebaseException(plugin: 'firestore', code: 'unavailable');
          }
          return id;
        },
        writeEntry: (_, _) async {},
        retryInterval: const Duration(hours: 1),
      );
      addTearDown(queue.close);

      expect(await queue.saveBook('online', {'title': 'Online'}), isTrue);
      await expectLater(
        queue.saveBook('denied', {'title': 'Denied'}),
        throwsA(isA<FirebaseException>()),
      );
      expect(await target.exists(), isFalse);

      online = false;
      expect(await queue.saveBook('offline', {'title': 'Offline'}), isFalse);
      expect((await queue.watch().first).single.id, 'offline');
      expect(attempts, ['online', 'denied', 'offline']);
      expect(await target.exists(), isTrue);
    },
  );

  test(
    'pending book and quote survive restart and merge onto a legacy ISBN',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'readora-outbox-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final target = File('${directory.path}/queue.json');
      LibraryOutbox open({
        required bool Function() online,
        required Future<String> Function(String, Map<String, dynamic>) book,
        required Future<void> Function(String, Map<String, dynamic>) quote,
      }) => LibraryOutbox(
        owner: 'reader-alpha',
        file: Future.value(target),
        authorize: () async => online(),
        writeBook: book,
        writeEntry: quote,
        retryInterval: const Duration(hours: 1),
      );

      final created = <String>{};
      final entries = <String, String>{};
      Future<String> book(String id, Map<String, dynamic> fields) async {
        expect(fields['date'], Timestamp.fromMillisecondsSinceEpoch(50));
        created.add(id);
        return 'legacy-book';
      }

      Future<void> quote(String id, Map<String, dynamic> fields) async =>
          entries[id] = fields['bookId'] as String;

      final offline = open(online: () => false, book: book, quote: quote);
      final original = LibraryWrite('isbn_stable', true, {
        'title': 'Book',
        'date': Timestamp.fromMillisecondsSinceEpoch(50),
      });
      await offline.add(original);
      await expectLater(offline.add(original), throwsException);
      await offline.add(
        const LibraryWrite('quote-stable', false, {
          'bookId': 'isbn_stable',
          'content': 'Offline quote',
        }),
      );
      expect(await offline.watch().first, hasLength(2));
      expect(created, isEmpty);
      offline.close();

      final synced = open(online: () => true, book: book, quote: quote);
      addTearDown(synced.close);
      await synced
          .watch()
          .firstWhere((rows) => rows.isEmpty)
          .timeout(const Duration(seconds: 3));
      expect(created, {'isbn_stable'});
      expect(entries, {'quote-stable': 'legacy-book'});
      await synced.flush();
      expect(entries, hasLength(1));
    },
  );

  test(
    'a document acknowledged before local cleanup can be replayed by stable ID',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'readora-replay-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final ref = File('${directory.path}/queue.json');
      final written = <String>{};
      final queue = LibraryOutbox(
        owner: 'reader-beta',
        file: Future.value(ref),
        authorize: () async => true,
        writeBook: (id, _) async => id,
        writeEntry: (id, data) async {
          written.add(id);
        },
        retryInterval: const Duration(hours: 1),
      );
      addTearDown(queue.close);
      written.add('existing');
      await queue.add(
        const LibraryWrite('existing', false, {'bookId': 'book'}),
      );
      await queue
          .watch()
          .firstWhere((rows) => rows.isEmpty)
          .timeout(const Duration(seconds: 3));
      expect(written, {'existing'});
    },
  );

  test(
    'deleting a synced book clears queued ISBN and related entry writes',
    () async {
      final folder = await Directory.systemTemp.createTemp('readora-delete-');
      addTearDown(() => folder.delete(recursive: true));
      final sent = <String>[];
      var online = false;
      final queue = LibraryOutbox(
        owner: 'reader-delete',
        file: Future.value(File('${folder.path}/queue.json')),
        authorize: () async => online,
        writeBook: (id, _) async {
          sent.add(id);
          return id;
        },
        writeEntry: (id, _) async => sent.add(id),
        retryInterval: const Duration(hours: 1),
      );
      addTearDown(queue.close);
      await queue.add(const LibraryWrite(_isbnId, true, {'isbn13': _isbn}));
      await queue.add(
        const LibraryWrite('old-entry', false, {'bookId': _isbnId}),
      );
      await queue.add(
        const LibraryWrite('legacy-entry', false, {'bookId': 'legacy-book'}),
      );
      await queue.add(
        const LibraryWrite('other-entry', false, {'bookId': 'other-book'}),
      );
      await queue.deleteBook(_legacyBook, (clearPending) async {
        await clearPending();
        expect((await queue.watch().first).map((row) => row.id), [
          'other-entry',
        ]);
      });
      online = true;
      await queue.flush();
      await queue.watch().firstWhere((rows) => rows.isEmpty);
      expect(sent, ['other-entry']);

      expect(await queue.saveBook(_isbnId, {'isbn13': _isbn}), isTrue);
      expect(sent, ['other-entry', _isbnId]);
    },
  );

  test('a rejected book lock leaves unsent entries available', () async {
    final folder = await Directory.systemTemp.createTemp('readora-rejected-');
    addTearDown(() => folder.delete(recursive: true));
    final queue = LibraryOutbox(
      owner: 'reader-delete-rejected',
      file: Future.value(File('${folder.path}/queue.json')),
      authorize: () async => false,
      writeBook: (id, _) async => id,
      writeEntry: (_, _) async {},
      retryInterval: const Duration(hours: 1),
    );
    addTearDown(queue.close);
    const entry = LibraryWrite('retained-entry', false, {
      'bookId': 'legacy-book',
    });
    await queue.add(entry);

    await expectLater(
      queue.deleteBook(_legacyBook, (_) async {
        throw const AppException(AppStrings.sessionAlreadyActive);
      }),
      throwsA(isA<AppException>()),
    );
    expect(await queue.watch().first, [entry]);
  });

  test(
    'a running ISBN write must finish before the book can be deleted',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'readora-active-write-',
      );
      addTearDown(() => folder.delete(recursive: true));
      final started = Completer<void>();
      final finish = Completer<String>();
      final queue = LibraryOutbox(
        owner: 'reader-delete-active-write',
        file: Future.value(File('${folder.path}/queue.json')),
        authorize: () async => true,
        writeBook: (id, _) {
          started.complete();
          return finish.future;
        },
        writeEntry: (_, _) async {},
        retryInterval: const Duration(hours: 1),
      );
      addTearDown(queue.close);
      addTearDown(() {
        if (!finish.isCompleted) finish.complete(_isbnId);
      });
      await queue.add(const LibraryWrite(_isbnId, true, {'isbn13': _isbn}));
      await started.future;

      await expectLater(
        queue.deleteBook(
          _legacyBook,
          (_) async => fail('Delete started during sync'),
        ),
        throwsA(
          isA<AppException>().having(
            (error) => error.message,
            'message',
            AppStrings.librarySyncBusy,
          ),
        ),
      );
      finish.complete('legacy-book');
      await queue.watch().firstWhere((rows) => rows.isEmpty);
    },
  );
}
