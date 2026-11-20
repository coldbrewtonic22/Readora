import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../audio/data/audio_repository.dart';
import '../../audio/domain/audio_book_data.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../books/data/books_repository.dart';
import '../../books/domain/book.dart';
import '../../checkin/domain/streak.dart';
import '../../entries/data/entries_repository.dart';
import '../../offline/application/library_outbox.dart';
import '../../sessions/domain/reading_session.dart';
import 'progress_demo.dart';

final persistentDemoEligibleProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  final uid = ref.watch(activeAccountIdProvider);
  if (!kDebugMode ||
      !FirebaseSetup.emulator ||
      !ref.watch(firebaseEnabledProvider) ||
      uid == null ||
      uid.isEmpty) {
    return false;
  }
  try {
    await _sendDemoRequest(uid, 'eligible', const {});
    return true;
  } on Exception {
    return false;
  }
});

final persistentDemoProvider = Provider<PersistentDemo?>((ref) {
  final uid = ref.watch(activeAccountIdProvider);
  if (!kDebugMode ||
      !FirebaseSetup.emulator ||
      !ref.watch(firebaseEnabledProvider) ||
      uid == null ||
      uid.isEmpty) {
    return null;
  }
  return PersistentDemo(
    uid,
    ref.watch(librivoxProvider),
    ref.watch(libraryOutboxProvider),
  );
});

class PersistentDemo {
  PersistentDemo(this.uid, this.librivox, this.queue);
  final String uid;
  final LibrivoxClient librivox;
  final LibraryOutbox? queue;

  Future<void> seed(ProgressDemoData demo) async {
    await _sendDemoRequest(uid, 'eligible', const {});
    if (queue != null && (await queue!.watch().first).isNotEmpty) {
      throw const AppException(AppStrings.profileDemoHasPending);
    }
    final audio = await _audioMetadata(demo.books);
    await _sendDemoRequest(uid, 'seed', buildDemoPayload(demo, audio: audio));
  }

  Future<Map<String, AudioBookData>> _audioMetadata(List<Book> books) async {
    final result = <String, AudioBookData>{};
    await Future.wait([
      for (final book in books)
        if (book.title == 'Chiến tranh và hòa bình' ||
            book.title == 'Đồi gió hú')
          () async {
            try {
              final title = book.title == 'Đồi gió hú'
                  ? 'Wuthering Heights'
                  : 'War and Peace';
              final matches = await librivox
                  .search(title)
                  .timeout(const Duration(seconds: 6));
              final match = matches
                  .where((row) => row.audio?.tracks.isNotEmpty == true)
                  .firstOrNull;
              if (match?.audio != null) result[book.id] = match!.audio!;
            } on Exception {
              // The persistent sample remains usable when the public catalog is unavailable.
            }
          }(),
    ]);
    return result;
  }
}

Map<String, dynamic> buildDemoPayload(
  ProgressDemoData demo, {
  Map<String, AudioBookData> audio = const {},
}) {
  Timestamp? stamp(DateTime? date) =>
      date == null ? null : Timestamp.fromDate(date);
  final byBook = <String, List<ReadingSession>>{};
  final byDate = <String, Set<String>>{};
  var read = 0, listen = 0;
  for (final item in demo.sessions) {
    byBook.putIfAbsent(item.bookId, () => []).add(item);
    byDate.putIfAbsent(item.localDate, () => {}).add(item.bookId);
    if (item.kind == SessionKind.read) {
      read += item.activeSec;
    } else {
      listen += item.activeSec;
    }
  }
  final staged = <String, Map<String, dynamic>>{};
  DateTime? earliest(Book book) => byBook[book.id]?.firstOrNull?.startedAt;
  for (final book in demo.books) {
    final history = byBook[book.id] ?? const <ReadingSession>[];
    final draft = book.draft;
    final selectedAudio = audio[book.id];
    final metadata = draft.format != BookFormat.audio
        ? draft
        : BookDraft(
            title: draft.title,
            authors: draft.authors,
            genreIds: draft.genreIds,
            format: BookFormat.audio,
            source: selectedAudio != null
                ? BookSource.librivox
                : BookSource.localAudio,
            audio:
                selectedAudio ??
                const AudioBookData(source: 'local', tracks: []),
          );
    staged['books/${book.id}'] = {
      ...FirestoreBooksRepository.creationFields(metadata, book.status),
      'rating': book.rating,
      'currentPage': book.id == demo.active.bookId
          ? demo.active.startPage
          : book.currentPage,
      'createdAt': Timestamp.fromDate(DateTime(demo.now.year - 1, 3, 1)),
      'startedAt': stamp(
        book.status == BookStatus.want
            ? null
            : (earliest(book) ?? book.finishedAt ?? demo.now),
      ),
      'finishedAt': stamp(book.finishedAt),
      'abandonedAt': stamp(
        book.status == BookStatus.abandoned ? demo.now : null,
      ),
      'totalReadingSec': history.fold<int>(
        0,
        (total, item) => total + item.activeSec,
      ),
      'sessionCount': history.length,
      'lastSessionAt': stamp(history.lastOrNull?.endedAt),
    };
  }
  final bookById = {for (final b in demo.books) b.id: b};
  final now = DateTime.now();
  for (final session in [...demo.sessions, demo.active]) {
    final active = session.isActive;
    final started = active
        ? now.subtract(const Duration(minutes: 42, seconds: 18))
        : session.startedAt;
    staged['sessions/${session.id}'] = {
      'kind': session.kind.name,
      'trigger': session.trigger.name,
      'status': active ? 'active' : 'completed',
      'bookId': session.bookId,
      'bookTitle': session.bookTitle,
      'bookFormat': bookById[session.bookId]!.format.name,
      'startedAt': stamp(started),
      'endedAt': stamp(session.endedAt),
      'lastHeartbeatAt': stamp(active ? now : session.endedAt),
      'activeSec': session.activeSec,
      'pauses': <Map<String, Object>>[],
      'localDate': session.localDate,
      if (session.kind == SessionKind.read) ...{
        'startPage': session.startPage,
        'endPage': session.endPage,
        'pagesRead':
            (session.endPage ?? session.startPage ?? 0) -
            (session.startPage ?? 0),
        'tagId': null,
        'deviceId': null,
      } else ...{
        'startTrack': session.startTrack ?? 0,
        'endTrack': session.endTrack ?? 0,
        'startPositionSec': 0,
        'endPositionSec': session.activeSec,
        'playbackSpeed': 1.0,
        'bookTotalsApplied': true,
      },
    };
  }
  staged['sessions/_active'] = {'sessionId': demo.active.id};
  for (final row in demo.checkins) {
    staged['checkins/${row.date}'] = {
      'date': row.date,
      'autoReadSec': row.autoReadSec,
      'autoListenSec': row.autoListenSec,
      'manualMinutes': row.manualMinutes,
      'manualPages': row.manualPages,
      'note': row.note,
      'bookIds': byDate[row.date]?.toList() ?? <String>[],
      'qualified': row.qualified,
    };
  }
  for (final row in demo.entries) {
    staged['entries/${row.id}'] = {
      ...EntriesRepository.creationFields(row.draft),
      'bookTitle': row.bookTitle,
      'bookAuthors': row.bookAuthors,
      'bookFormat': row.bookFormat,
      'createdAt': stamp(row.createdAt),
      'updatedAt': stamp(row.updatedAt),
      'favorite': row.favorite,
    };
  }
  final qualified = {
    for (final row in demo.checkins)
      if (row.qualified) row.date,
  };
  final streak = computeStreak(qualified, demo.now);
  final stats = UserStats(
    totalBooks: demo.books.length,
    finishedBooks: demo.books
        .where((b) => b.status == BookStatus.finished)
        .length,
    totalReadingSec: read,
    totalListeningSec: listen,
    entryCount: demo.entries.length,
    currentStreak: streak.current,
    longestStreak: streak.longest,
  );
  return {'documents': staged, 'stats': stats.toMap()};
}

String encodeDemoPayload(Map<String, dynamic> payload) => jsonEncode(
  payload,
  toEncodable: (Object? value) => value is Timestamp
      ? {'@timestamp': value.toDate().toUtc().toIso8601String()}
      : throw UnsupportedError('Invalid demo field'),
);

Future<void> _sendDemoRequest(
  String owner,
  String route,
  Map<String, dynamic> value,
) async {
  if (!kDebugMode || !FirebaseSetup.emulator) {
    throw const AppException(AppStrings.profileDemoAccountRequired);
  }
  final user = FirebaseAuth.instance.currentUser;
  final token = user?.uid == owner ? await user?.getIdToken() : null;
  if (token == null || FirebaseAuth.instance.currentUser?.uid != owner) {
    throw const AppException(AppStrings.profileDemoAccountRequired);
  }
  final response = await http
      .post(
        FirebaseSetup.demoSeedUri(route),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: encodeDemoPayload(value),
      )
      .timeout(const Duration(seconds: 18));
  if (response.statusCode == 403) {
    throw const AppException(AppStrings.profileDemoAccountRequired);
  }
  if (response.statusCode == 409) {
    throw const AppException(AppStrings.profileDemoConflict);
  }
  if (response.statusCode == 413) {
    throw const AppException(AppStrings.profileDemoTooMany);
  }
  if (response.statusCode == 422) {
    throw const AppException(AppStrings.profileDemoLinkedBook);
  }
  if (response.statusCode != 200) {
    throw const AppException(AppStrings.profileDemoWriteFailed);
  }
}
