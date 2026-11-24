import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readora/features/offline/application/library_outbox.dart';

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
}
