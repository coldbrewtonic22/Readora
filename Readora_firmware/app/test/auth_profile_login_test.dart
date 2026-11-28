import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readora/features/auth/data/user_repository.dart';
import 'package:readora/features/auth/domain/app_user.dart';

void main() {
  test(
    'an existing account returns before the activity write completes',
    () async {
      final document = _ProfileDocument();
      final repository = UserRepository(_Firestore(document));
      document.server.complete(_Snapshot(UserRole.user, UserStatus.active));

      final profile = await repository.ensureProfile(_User());

      expect(profile?.uid, 'member');
      expect(document.readSource, Source.server);
      expect(document.readCount, 1);
      expect(document.activityStarted, isTrue);
      expect(document.activity.isCompleted, isFalse);
      document.activity.complete();
    },
  );

  test('a verified admin opens while a stale cached role is skipped', () async {
    final document = _ProfileDocument();
    final repository = UserRepository(_Firestore(document));
    document.server.complete(_Snapshot(UserRole.admin, UserStatus.active));
    document.live = Stream.fromIterable([
      _Snapshot(UserRole.user, UserStatus.active, cached: true),
      _Snapshot(UserRole.admin, UserStatus.locked),
      _Snapshot(UserRole.user, UserStatus.active),
    ]);
    final verified = (await repository.readFromServer('member'))!;
    repository.primeVerifiedProfile(verified);

    final updates = repository.watch('member').map((profile) {
      return (profile?.role, profile?.status);
    });
    await expectLater(
      updates,
      emitsInOrder([
        (UserRole.admin, UserStatus.active),
        (UserRole.admin, UserStatus.locked),
        (UserRole.user, UserStatus.active),
        emitsDone,
      ]),
    );
  });

  test('a verified profile is consumed only by the matching account', () async {
    final document = _ProfileDocument();
    final repository = UserRepository(_Firestore(document));
    document.server.complete(_Snapshot(UserRole.admin, UserStatus.active));
    document.live = Stream.value(_Snapshot(UserRole.user, UserStatus.active));
    repository.primeVerifiedProfile(
      (await repository.readFromServer('old-account'))!,
    );

    final user = await repository.watch('new-account').first;
    expect(user?.uid, 'new-account');
    expect(user?.role, UserRole.user);
  });

  testWidgets('a stalled server profile read has a deadline', (tester) async {
    final document = _ProfileDocument();
    final repository = UserRepository(_Firestore(document));
    final outcome = expectLater(
      repository.readFromServer('member'),
      throwsA(isA<TimeoutException>()),
    );

    await tester.pump(const Duration(seconds: 8));
    await outcome;
    document.server.complete(_Snapshot(UserRole.user, UserStatus.active));
  });
}

class _User extends Fake implements User {
  @override
  String get uid => 'member';

  @override
  String get email => 'member@example.test';
}

class _Firestore extends Fake implements FirebaseFirestore {
  _Firestore(this.profile);
  final _ProfileDocument profile;

  @override
  DocumentReference<Map<String, dynamic>> doc(String documentPath) => profile;
}

// The sealed Firebase wrapper is faked only in this test.
// ignore: subtype_of_sealed_class, must_be_immutable
class _ProfileDocument extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final server = Completer<DocumentSnapshot<Map<String, dynamic>>>();
  final activity = Completer<void>();
  Stream<DocumentSnapshot<Map<String, dynamic>>> live = const Stream.empty();
  Source? readSource;
  int readCount = 0;
  bool activityStarted = false;

  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) {
    readCount++;
    readSource = options?.source;
    return server.future;
  }

  @override
  Future<void> update(Map<Object, Object?> data) {
    activityStarted = true;
    return activity.future;
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => live;
}

// ignore: subtype_of_sealed_class
class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot(this.role, this.status, {this.cached = false});
  final UserRole role;
  final UserStatus status;
  final bool cached;

  @override
  SnapshotMetadata get metadata => _SnapshotMetadata(cached);

  @override
  Map<String, dynamic> data() => {
    'displayName': 'Member',
    'email': 'member@example.test',
    'role': role.name,
    'status': status.name,
    'stats': const UserStats().toMap(),
    'settings': const UserSettings().toMap(),
  };
}

class _SnapshotMetadata extends Fake implements SnapshotMetadata {
  _SnapshotMetadata(this.isFromCache);

  @override
  final bool isFromCache;
}
