import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import '../data/checkin_streak_repository.dart';

export '../domain/streak.dart' show computeStreak;

class Checkin {
  const Checkin({
    required this.date,
    required this.autoReadSec,
    required this.autoListenSec,
    required this.manualMinutes,
    required this.manualPages,
    required this.qualified,
    this.note,
  });
  final String date;
  final int autoReadSec, autoListenSec, manualMinutes, manualPages;
  final bool qualified;
  final String? note;
  int get minutes => (autoReadSec + autoListenSec) ~/ 60 + manualMinutes;
}

final checkinServiceProvider = Provider<CheckinService>((ref) {
  final uid = ref.watch(activeAccountIdProvider);
  if (uid == null || uid.isEmpty || !ref.watch(firebaseEnabledProvider)) {
    throw const AppException(AppStrings.setupPending);
  }
  return CheckinService(FirebaseFirestore.instance, uid);
});

final checkinsProvider = StreamProvider.autoDispose<List<Checkin>>((ref) {
  if (!ref.watch(firebaseEnabledProvider) ||
      ref.watch(activeAccountIdProvider)?.isNotEmpty != true) {
    return Stream.value(const []);
  }
  return ref
      .watch(checkinServiceProvider)
      .watchRange('2000-01-01', '2199-12-31');
});

class CheckinService {
  CheckinService(FirebaseFirestore firestore, String uid)
    : _records = firestore.collection(FirestorePaths.checkins(uid)),
      _streaks = CheckinStreakRepository(firestore, uid);

  final CollectionReference<Map<String, dynamic>> _records;
  final CheckinStreakRepository _streaks;

  Future<void> manualCheckin({
    required String date,
    int minutes = 0,
    int pages = 0,
    String? bookId,
    String? note,
  }) {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if ((date != sessionLocalDate(now) &&
            date != sessionLocalDate(yesterday)) ||
        minutes < 0 ||
        minutes > 1440 ||
        pages < 0 ||
        pages > 100000 ||
        (minutes == 0 && pages == 0)) {
      throw const AppException(AppStrings.checkinInvalid);
    }
    final document = _records.doc(date);
    return _streaks.commit((transaction, snapshot) async {
      final old = (await transaction.get(document)).data();
      final totalMinutes = (old?['manualMinutes'] as int? ?? 0) + minutes;
      final totalPages = (old?['manualPages'] as int? ?? 0) + pages;
      if (totalMinutes > 1440 || totalPages > 100000) {
        throw const AppException(AppStrings.checkinInvalid);
      }
      final owners =
          (old?['bookIds'] as List?)?.cast<String>() ?? const <String>[];
      transaction.set(document, {
        'date': date,
        'autoReadSec': old?['autoReadSec'] ?? 0,
        'autoListenSec': old?['autoListenSec'] ?? 0,
        'manualMinutes': totalMinutes,
        'manualPages': totalPages,
        'bookIds': {...owners, ?bookId}.toList(),
        'note': note?.trim().isNotEmpty == true
            ? toNfc(note!.trim())
            : old?['note'],
        'qualified': true,
      });
      transaction.update(snapshot.profile, {
        ...snapshot.update(now, day: date, qualified: true),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<Checkin>> watchRange(String fromDate, String toDate) => _records
      .where('date', isGreaterThanOrEqualTo: fromDate)
      .where('date', isLessThanOrEqualTo: toDate)
      .orderBy('date')
      .snapshots()
      .map(
        (snapshot) => [for (final doc in snapshot.docs) _decode(doc.data())],
      );

  static Checkin _decode(Map<String, dynamic> value) => Checkin(
    date: value['date'] as String,
    autoReadSec: value['autoReadSec'] as int,
    autoListenSec: value['autoListenSec'] as int,
    manualMinutes: value['manualMinutes'] as int,
    manualPages: value['manualPages'] as int,
    note: value['note'] as String?,
    qualified: value['qualified'] as bool,
  );
}

typedef ReadingTimePoint = ({
  DateTime date,
  int read,
  int listen,
  int manual,
  int active,
  int total,
});

int checkinHeat(int minutes) => switch (minutes) {
  >= 60 => 4,
  >= 30 => 3,
  >= 15 => 2,
  > 0 => 1,
  _ => 0,
};

List<ReadingTimePoint> readingTimePoints({
  required Iterable<Checkin> records,
  required DateTime today,
  required int year,
  required bool weekly,
  int dailyCount = 7,
  ReadingSession? activeSession,
}) {
  final selectedToday = today.year == year;
  final end = selectedToday ? today : DateTime(year, 12, 31);
  final lastStart = DateTime(
    end.year,
    end.month,
    end.day - (weekly ? end.weekday - 1 : 0),
  );
  final width = weekly ? 7 : 1;
  final count = weekly ? 12 : dailyCount;
  final byDate = {for (final record in records) record.date: record};
  return List.generate(count, (index) {
    final start = DateTime(
      lastStart.year,
      lastStart.month,
      lastStart.day - (count - 1 - index) * width,
    );
    var read = 0;
    var listen = 0;
    var manual = 0;
    var active = 0;
    for (var offset = 0; offset < width; offset++) {
      final date = DateTime(start.year, start.month, start.day + offset);
      if (date.year != year ||
          date.isAfter(DateTime(end.year, end.month, end.day))) {
        continue;
      }
      final key = sessionLocalDate(date);
      final record = byDate[key];
      read += record?.autoReadSec ?? 0;
      listen += record?.autoListenSec ?? 0;
      manual += (record?.manualMinutes ?? 0) * 60;
      if (selectedToday &&
          key == sessionLocalDate(today) &&
          activeSession != null &&
          activeSession.isActive &&
          activeSession.localDate == key) {
        active += activeSession.elapsedAt(today);
      }
    }
    return (
      date: start,
      read: read,
      listen: listen,
      manual: manual,
      active: active,
      total: read + listen + manual + active,
    );
  });
}
