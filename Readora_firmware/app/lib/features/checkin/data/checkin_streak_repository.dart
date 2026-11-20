import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../domain/streak.dart';

class CheckinStreakRepository {
  CheckinStreakRepository(this._db, String uid)
    : _profile = _db.doc(FirestorePaths.user(uid)),
      _records = _db.collection(FirestorePaths.checkins(uid));

  final FirebaseFirestore _db;
  final DocumentReference<Map<String, dynamic>> _profile;
  final CollectionReference<Map<String, dynamic>> _records;

  Future<T> commit<T>(
    Future<T> Function(Transaction, CheckinStreakSnapshot) action,
  ) async {
    const server = GetOptions(source: Source.server);
    for (var attempt = 0; attempt < 5; attempt++) {
      final version = (await _profile.get(server)).data()?['updatedAt'];
      final qualifiedDays =
          (await _records.where('qualified', isEqualTo: true).get(server)).docs
              .map((doc) => doc.id)
              .toSet();
      try {
        return await _db.runTransaction((transaction) async {
          final profile = (await transaction.get(_profile)).data();
          if (profile == null || profile['status'] != 'active') {
            throw const AppException(AppStrings.checkinInvalid);
          }
          if (version != profile['updatedAt']) throw const _CheckinsChanged();
          return action(
            transaction,
            CheckinStreakSnapshot(_profile, qualifiedDays),
          );
        });
      } on _CheckinsChanged {
        // A concurrent change advanced the profile version; read a fresh timeline.
      }
    }
    throw const AppException(AppStrings.checkinConflict);
  }
}

class _CheckinsChanged implements Exception {
  const _CheckinsChanged();
}

class CheckinStreakSnapshot {
  const CheckinStreakSnapshot(this.profile, this.qualifiedDays);
  final DocumentReference<Map<String, dynamic>> profile;
  final Set<String> qualifiedDays;

  Map<String, Object?> update(DateTime now, {String? day, bool? qualified}) {
    final dates = Set.of(qualifiedDays);
    if (day != null && qualified != null) {
      if (qualified) {
        dates.add(day);
      } else {
        dates.remove(day);
      }
    }
    final streak = computeStreak(dates, now);
    return {
      'stats.currentStreak': streak.current,
      'stats.longestStreak': streak.longest,
    };
  }
}
