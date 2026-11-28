import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/firebase/firestore_paths.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../domain/app_user.dart';

class UserRepository {
  UserRepository(this._db);
  static const _profileTimeout = Duration(seconds: 8);
  final FirebaseFirestore _db;
  AppUser? _verifiedProfile;

  DocumentReference<Map<String, dynamic>> _profile(String uid) =>
      _db.doc(FirestorePaths.user(uid));

  void primeVerifiedProfile(AppUser profile) => _verifiedProfile = profile;

  Stream<AppUser?> watch(String uid) async* {
    final verified = _verifiedProfile;
    _verifiedProfile = null;
    final useVerified = verified?.uid == uid;
    if (useVerified) yield verified;
    yield* _profile(uid)
        .snapshots(includeMetadataChanges: useVerified)
        // Keep the verified role/status until the live listener reaches the server.
        .skipWhile((snapshot) => useVerified && snapshot.metadata.isFromCache)
        .map((snapshot) {
          final data = snapshot.data();
          return data == null ? null : _decode(uid, data);
        });
  }

  Future<AppUser?> readFromServer(String uid) async {
    final snapshot = await _profile(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(_profileTimeout);
    final data = snapshot.data();
    return data == null ? null : _decode(uid, data);
  }

  Stream<List<AppUser>> watchUsers() =>
      _db.collection(FirestorePaths.users).snapshots().map((snapshot) {
        final users = snapshot.docs
            .map((doc) => _decode(doc.id, doc.data()))
            .toList();
        users.sort(
          (a, b) => (a.createdAt ?? DateTime(0)).compareTo(
            b.createdAt ?? DateTime(0),
          ),
        );
        return users;
      });

  Future<void> administer(
    String actor,
    String uid, {
    UserRole? role,
    UserStatus? status,
    String? reason,
  }) => _db.runTransaction((transaction) async {
    if (actor == uid) throw StateError('Cannot change own account.');
    final ref = _profile(uid);
    final current = (await transaction.get(ref)).data();
    if (current == null) throw StateError('Account does not exist.');
    final note = toNfc(reason?.trim() ?? '');
    if (status == UserStatus.locked &&
        (note.isEmpty || note.runes.length > 250)) {
      throw ArgumentError.value(reason);
    }
    transaction.update(ref, {
      if (role != null) 'role': role.name,
      if (status != null) ...{
        'status': status.name,
        'statusReason': status == UserStatus.locked ? note : null,
      },
      'updatedAt': FieldValue.serverTimestamp(),
    });
  });

  static AppUser _decode(String uid, Map<String, dynamic> data) {
    final profile = AppUser.fromMap(uid, data);
    return AppUser(
      uid: uid,
      displayName: profile.displayName,
      email: profile.email,
      photoUrl: profile.photoUrl,
      role: profile.role,
      status: profile.status,
      statusReason: profile.statusReason,
      stats: profile.stats,
      settings: profile.settings,
      lastActiveAt: (data['lastActiveAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Future<AppUser?> ensureProfile(User user) async {
    final email = user.email;
    if (email == null) throw StateError('Firebase user has no email.');
    final ref = _profile(user.uid);
    final profile = await readFromServer(user.uid);
    if (profile != null) {
      unawaited(_touchIfNeeded(ref, profile));
      return profile;
    }
    await _db.runTransaction((transaction) async {
      if ((await transaction.get(ref)).exists) return;
      final name = toNfc(
        user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : email.split('@').first,
      );
      final displayName = String.fromCharCodes(name.runes.take(50));
      transaction.set(ref, {
        'displayName': displayName,
        'displayNameNorm': normalizeVi(displayName),
        'email': email,
        'photoUrl': user.photoURL,
        'role': 'user',
        'status': 'active',
        'statusReason': null,
        'stats': const UserStats().toMap(),
        'settings': const UserSettings().toMap(),
        'lastActiveAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }, timeout: _profileTimeout);
    return null;
  }

  Future<void> _touchIfNeeded(
    DocumentReference<Map<String, dynamic>> ref,
    AppUser profile,
  ) async {
    if (profile.status != UserStatus.active) return;
    final last = profile.lastActiveAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(hours: 1)) {
      return;
    }
    try {
      await ref
          .update({
            'lastActiveAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 8));
    } on Exception {
      // A presence update is best effort and must not block authentication.
    }
  }

  Future<void> updateSettings(String uid, UserSettings settings) =>
      _profile(uid).update({
        'settings': settings.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> updateProfile(String uid, {String? displayName}) async {
    if (displayName == null) return;
    final name = toNfc(displayName.trim());
    if (name.isEmpty || name.runes.length > 50) {
      throw ArgumentError.value(displayName);
    }
    await _profile(uid).update({
      'displayName': name,
      'displayNameNorm': normalizeVi(name),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> incrementStats(
    String uid, {
    int books = 0,
    int finished = 0,
    int readingSec = 0,
    int listeningSec = 0,
    int entries = 0,
  }) async {
    final deltas = {
      'totalBooks': books,
      'finishedBooks': finished,
      'totalReadingSec': readingSec,
      'totalListeningSec': listeningSec,
      'entryCount': entries,
    };
    if (deltas.values.every((value) => value == 0)) return;
    await _profile(uid).update({
      for (final delta in deltas.entries)
        if (delta.value != 0)
          'stats.${delta.key}': FieldValue.increment(delta.value),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStreak(
    String uid, {
    required int current,
    required int longest,
  }) => _profile(uid).update({
    'stats.currentStreak': current,
    'stats.longestStreak': longest,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
