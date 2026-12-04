import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/domain/book.dart';
import '../../checkin/data/checkin_streak_repository.dart';
import '../domain/reading_session.dart';

final sessionsRepositoryProvider = Provider<SessionsRepository>((ref) {
  final uid = ref.watch(activeAccountIdProvider);
  if (uid == null || uid.isEmpty || !ref.watch(firebaseEnabledProvider)) {
    throw const AppException(AppStrings.setupPending);
  }
  return SessionsRepository(FirebaseFirestore.instance, uid);
});

final readingClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
final activeSessionProvider = StreamProvider<ReadingSession?>((ref) {
  if (!ref.watch(firebaseEnabledProvider) ||
      ref.watch(activeAccountIdProvider)?.isNotEmpty != true) {
    return Stream.value(null);
  }
  return ref.watch(sessionsRepositoryProvider).watchActive();
});

final sessionHistoryProvider = StreamProvider.autoDispose<List<ReadingSession>>(
  (ref) {
    if (!ref.watch(firebaseEnabledProvider) ||
        ref.watch(activeAccountIdProvider)?.isNotEmpty != true) {
      return Stream.value(const []);
    }
    return ref
        .watch(sessionsRepositoryProvider)
        .watchRange(DateTime(2000), DateTime(2200));
  },
);

typedef _Doc = DocumentReference<Map<String, dynamic>>;

class SessionsRepository {
  SessionsRepository(this._db, this._uid)
    : _streaks = CheckinStreakRepository(_db, _uid);
  final CheckinStreakRepository _streaks;
  final FirebaseFirestore _db;
  final String _uid;

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.collection(FirestorePaths.sessions(_uid));
  _Doc get _active => _sessions.doc('_active');

  Stream<ReadingSession?> watchActive() => _sessions
      .where('status', isEqualTo: 'active')
      .limit(1)
      .snapshots()
      .map((value) => value.docs.map(_decode).firstOrNull);

  Stream<List<ReadingSession>> watchRange(DateTime from, DateTime to) =>
      _sessions
          .where('startedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .where('startedAt', isLessThan: Timestamp.fromDate(to))
          .orderBy('startedAt', descending: true)
          .snapshots()
          .map((value) => value.docs.map(_decode).toList());

  Stream<List<ReadingSession>> watchByBook(String bookId) => _sessions
      .where('bookId', isEqualTo: bookId)
      .snapshots()
      .map(
        (value) => value.docs.map(_decode).toList()
          ..sort((left, right) => right.startedAt.compareTo(left.startedAt)),
      );

  Future<ReadingSession> startRead({
    required Book book,
    required int startPage,
    required SessionTrigger trigger,
    String? tagId,
    String? deviceId,
  }) => _start(book, SessionKind.read, trigger, {
    'startPage': startPage,
    'endPage': null,
    'pagesRead': 0,
    'tagId': tagId,
    'deviceId': deviceId,
  });

  Future<ReadingSession> startListen({
    required Book book,
    required int track,
    required int positionSec,
  }) => _start(book, SessionKind.listen, SessionTrigger.player, {
    'startTrack': track,
    'startPositionSec': positionSec,
    'endTrack': null,
    'endPositionSec': null,
    'playbackSpeed': null,
  });

  Future<ReadingSession> _start(
    Book book,
    SessionKind kind,
    SessionTrigger trigger,
    Map<String, Object?> details,
  ) async {
    final session = _sessions.doc();
    final bookDoc = _db.collection(FirestorePaths.books(_uid)).doc(book.id);
    await _db.runTransaction((tx) async {
      final lock = await tx.get(_active);
      final stored = (await tx.get(bookDoc)).data();
      if (lock.exists) {
        throw const AppException(AppStrings.sessionAlreadyActive);
      }
      final page = details['startPage'] as int? ?? 0;
      final maxPage = stored?['pageCount'] as int?;
      if (stored == null ||
          stored['deleting'] == true ||
          (kind == SessionKind.listen && stored['format'] == 'paper') ||
          (kind == SessionKind.read && stored['format'] == 'audio') ||
          page < 0 ||
          (maxPage != null && page > maxPage)) {
        throw const AppException(AppStrings.sessionUnavailable);
      }
      final now = DateTime.now();
      final time = Timestamp.fromDate(now);
      tx.set(_active, {'sessionId': session.id});
      tx.set(session, <String, Object?>{
        'kind': kind.name,
        'trigger': trigger.name,
        'status': 'active',
        'bookId': book.id,
        'bookTitle': stored['title'],
        'bookFormat': stored['format'],
        'startedAt': time,
        'endedAt': null,
        'lastHeartbeatAt': time,
        'activeSec': 0,
        'pauses': [],
        'localDate': sessionLocalDate(now),
        ...details,
      });
      if (stored['status'] == 'want' ||
          (stored['status'] == 'reading' && stored['startedAt'] == null)) {
        tx.update(bookDoc, {
          'status': 'reading',
          'startedAt': stored['startedAt'] ?? time,
          'abandonedAt': null,
          'finishedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
    return _decode(await session.get(const GetOptions(source: Source.server)));
  }

  Future<void> pause(String sessionId, PauseReason reason, {DateTime? at}) =>
      _change(sessionId, (session, data) {
        if (session.isPaused) return null;
        return {
          'pauses': [
            ...(data['pauses'] as List),
            {
              'start': Timestamp.fromDate(at ?? DateTime.now()),
              'end': null,
              'reason': reason.name,
            },
          ],
        };
      });

  Future<void> resume(String sessionId, {DateTime? at}) =>
      _change(sessionId, (session, data) {
        if (!session.isPaused) return null;
        final pauses = List<Map<String, dynamic>>.from(data['pauses'] as List);
        pauses[pauses.length - 1] = {
          ...pauses.last,
          'end': Timestamp.fromDate(at ?? DateTime.now()),
        };
        return {'pauses': pauses};
      });

  Future<void> heartbeat(String sessionId) =>
      _change(sessionId, (_, _) => {'lastHeartbeatAt': Timestamp.now()});

  Future<void> _change(
    String id,
    Map<String, Object?>? Function(ReadingSession, Map<String, dynamic>) change,
  ) => _db.runTransaction((tx) async {
    final ref = _sessions.doc(id);
    final snapshot = await tx.get(ref);
    final data = snapshot.data();
    if (data == null || data['status'] != 'active') return;
    final update = change(_decode(snapshot), data);
    if (update != null) tx.update(ref, update);
  });

  Future<ReadingSession?> end(
    String sessionId, {
    DateTime? at,
    int? endPage,
    int? endTrack,
    int? endPositionSec,
    double? playbackSpeed,
    String? reflection,
  }) async {
    final ref = _sessions.doc(sessionId);
    final journal = _db.collection(FirestorePaths.entries(_uid)).doc();
    final text = reflection == null ? null : toNfc(reflection.trim());
    final saved = await _streaks.commit((tx, streak) async {
      final lock = await tx.get(_active);
      final snap = await tx.get(ref);
      if (!snap.exists) return false;
      final value = _decode(snap);
      if (!value.isActive) return true;
      if (lock.data()?['sessionId'] != sessionId) {
        throw const AppException(AppStrings.sessionUnavailable);
      }
      final now = at ?? DateTime.now();
      final elapsed = value.elapsedAt(now);
      final reading = value.kind == SessionKind.read;
      if (!reading && elapsed < 60) {
        tx.delete(ref);
        tx.delete(_active);
        return false;
      }
      final profile = streak.profile;
      final book = _db.collection(FirestorePaths.books(_uid)).doc(value.bookId);
      final checkin = _db
          .collection(FirestorePaths.checkins(_uid))
          .doc(value.localDate);
      final savedBook = (await tx.get(book)).data();
      final savedCheckin = (await tx.get(checkin)).data();
      final savedAudio = savedBook?['audio'] as Map<String, dynamic>?;
      final initial = value.startPage ?? 0;
      final last = endPage ?? initial;
      final limit = savedBook?['pageCount'] as int?;
      if (reading && (last < initial || (limit != null && last > limit))) {
        throw const AppException(AppStrings.sessionInvalidPage);
      }
      final paused = (snap.data()!['pauses'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (pause) => <String, dynamic>{
              ...pause,
              'end': pause['end'] ?? Timestamp.fromDate(now),
            },
          )
          .toList();
      tx.update(ref, {
        'status': 'completed',
        'endedAt': Timestamp.fromDate(now),
        'activeSec': elapsed,
        'pauses': paused,
        if (reading) ...{
          'endPage': last,
          'pagesRead': last - initial,
        } else ...{
          'endTrack':
              endTrack ??
              savedAudio?['currentTrack'] ??
              snap.data()?['startTrack'],
          'endPositionSec':
              endPositionSec ??
              savedAudio?['positionSec'] ??
              snap.data()?['startPositionSec'],
          'playbackSpeed': playbackSpeed ?? savedAudio?['playbackSpeed'] ?? 1.0,
          if (savedBook != null) 'bookTotalsApplied': true,
        },
      });
      tx.delete(_active);
      final time = FieldValue.serverTimestamp();
      final saveNote =
          reading && savedBook != null && text != null && text.isNotEmpty;
      if (saveNote) {
        tx.set(journal, {
          'type': 'note',
          'noteKind': 'session_end',
          'content': text,
          'contentNorm': normalizeVi(text),
          'bookId': value.bookId,
          'bookTitle': savedBook['title'],
          'bookAuthors': savedBook['authors'],
          'bookFormat': savedBook['format'],
          'page': last,
          'sessionId': value.id,
          'reflection': null,
          'reflectionNorm': null,
          'audioRef': null,
          'source': 'manual',
          'favorite': false,
          'tags': [],
          'createdAt': time,
          'updatedAt': time,
        });
      }
      if (savedBook != null) {
        tx.update(book, {
          if (reading) 'currentPage': last,
          'totalReadingSec': FieldValue.increment(elapsed),
          'sessionCount': FieldValue.increment(1),
          'lastSessionAt': Timestamp.fromDate(now),
          'updatedAt': time,
        });
      }
      final autoRead =
          (savedCheckin?['autoReadSec'] as int? ?? 0) + (reading ? elapsed : 0);
      final autoListen =
          (savedCheckin?['autoListenSec'] as int? ?? 0) +
          (reading ? 0 : elapsed);
      final minutes = savedCheckin?['manualMinutes'] as int? ?? 0;
      final pages = savedCheckin?['manualPages'] as int? ?? 0;
      final qualified =
          autoRead + autoListen >= 300 || minutes > 0 || pages > 0;
      tx.update(profile, {
        'stats.${reading ? 'totalReadingSec' : 'totalListeningSec'}':
            FieldValue.increment(elapsed),
        if (saveNote) ...{
          'lastCountedEntryId': journal.id,
          'stats.entryCount': FieldValue.increment(1),
        },
        ...streak.update(
          DateTime.now(),
          day: value.localDate,
          qualified: qualified,
        ),
        'updatedAt': time,
      });
      tx.set(checkin, {
        'date': value.localDate,
        'autoReadSec': autoRead,
        'autoListenSec': autoListen,
        'manualMinutes': minutes,
        'manualPages': pages,
        'note': savedCheckin?['note'],
        'bookIds': {
          ...?((savedCheckin?['bookIds'] as List?)?.cast<String>()),
          value.bookId,
        }.toList(),
        'qualified': qualified,
      });
      return true;
    });
    return saved
        ? _decode(await ref.get(const GetOptions(source: Source.server)))
        : null;
  }

  Future<void> delete(String sessionId) => _streaks.commit((tx, streak) async {
    final entry = _sessions.doc(sessionId);
    final snapshot = await tx.get(entry);
    if (!snapshot.exists) return;
    final session = _decode(snapshot);
    if (session.isActive) {
      throw const AppException(AppStrings.sessionAlreadyActive);
    }
    final profile = _db.doc(FirestorePaths.user(_uid));
    final book = _db.collection(FirestorePaths.books(_uid)).doc(session.bookId);
    final checkin = _db
        .collection(FirestorePaths.checkins(_uid))
        .doc(session.localDate);
    final savedProfile = (await tx.get(profile)).data();
    final savedCheckin = (await tx.get(checkin)).data();
    final reading = session.kind == SessionKind.read;
    final savedBook = reading || session.bookTotalsApplied
        ? (await tx.get(book)).data()
        : null;
    if (savedProfile == null) {
      throw const AppException(AppStrings.sessionUnavailable);
    }
    int subtract(Object? total, int delta) {
      final value = (total as int? ?? 0) - delta;
      return value < 0 ? 0 : value;
    }

    final time = FieldValue.serverTimestamp();
    final key = reading ? 'totalReadingSec' : 'totalListeningSec';
    final stats = savedProfile['stats'] as Map<String, dynamic>;

    if (savedBook != null && (reading || session.bookTotalsApplied)) {
      tx.update(book, {
        'totalReadingSec': subtract(
          savedBook['totalReadingSec'],
          session.activeSec,
        ),
        'sessionCount': subtract(savedBook['sessionCount'], 1),
        'updatedAt': time,
      });
    }
    bool? qualified;
    if (savedCheckin != null) {
      final read = subtract(
        savedCheckin['autoReadSec'],
        reading ? session.activeSec : 0,
      );
      final listen = subtract(
        savedCheckin['autoListenSec'],
        reading ? 0 : session.activeSec,
      );
      qualified =
          read + listen >= 300 ||
          (savedCheckin['manualMinutes'] as int? ?? 0) > 0 ||
          (savedCheckin['manualPages'] as int? ?? 0) > 0;
      if (read != savedCheckin['autoReadSec'] ||
          listen != savedCheckin['autoListenSec']) {
        tx.update(checkin, {
          'autoReadSec': read,
          'autoListenSec': listen,
          'qualified': qualified,
        });
      }
    }
    tx.update(profile, {
      'lastDeletedSessionId': sessionId,
      'stats.$key': subtract(stats[key], session.activeSec),
      ...streak.update(
        DateTime.now(),
        day: session.localDate,
        qualified: qualified,
      ),
      'updatedAt': time,
    });
    tx.delete(entry);
  });

  Future<void> discard(String sessionId) => _db.runTransaction((tx) async {
    final lock = await tx.get(_active);
    if (lock.data()?['sessionId'] != sessionId) return;
    tx.delete(_sessions.doc(sessionId));
    tx.delete(_active);
  });

  static ReadingSession _decode(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data()!;
    DateTime? date(String key) => (data[key] as Timestamp?)?.toDate();
    return ReadingSession(
      id: snapshot.id,
      bookId: data['bookId'] as String,
      bookTitle: data['bookTitle'] as String,
      startedAt: date('startedAt')!,
      localDate: data['localDate'] as String,
      trigger: SessionTrigger.values.byName(data['trigger'] as String),
      kind: SessionKind.values.byName(data['kind'] as String),
      activeSec: data['activeSec'] as int,
      startPage: data['startPage'] as int?,
      endPage: data['endPage'] as int?,
      startTrack: data['startTrack'] as int?,
      endTrack: data['endTrack'] as int?,
      endedAt: date('endedAt'),
      lastHeartbeatAt: date('lastHeartbeatAt'),
      bookTotalsApplied: data['bookTotalsApplied'] == true,
      tagId: data['tagId'] as String?,
      deviceId: data['deviceId'] as String?,
      pauses: (data['pauses'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (pause) => SessionPause(
              (pause['start'] as Timestamp).toDate(),
              (pause['end'] as Timestamp?)?.toDate(),
              PauseReason.values.byName(pause['reason'] as String),
            ),
          )
          .toList(),
    );
  }
}

String sessionLocalDate(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
