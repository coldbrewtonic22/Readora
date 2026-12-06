import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/services/mqtt_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../domain/family.dart';

final familyRepositoryProvider = Provider<FamilyRepository?>((ref) {
  final uid = ref.watch(activeAccountIdProvider);
  if (uid == null || uid.isEmpty || !ref.watch(firebaseEnabledProvider)) {
    return null;
  }
  return FamilyRepository(
    FirebaseFirestore.instance,
    ref.watch(mqttServiceProvider),
    uid,
  );
});

final parentLinkProvider = StreamProvider<FamilyLink?>(
  (ref) => _waitForServer(
    ref.watch(familyRepositoryProvider)?.watchParent() ?? Stream.value(null),
  ),
  retry: (_, _) => null,
);

final childLinksProvider = StreamProvider.autoDispose<List<FamilyLink>>(
  (ref) => _waitForServer(
    ref.watch(familyRepositoryProvider)?.watchChildren() ?? Stream.value([]),
  ),
  retry: (_, _) => null,
);

final familyCornerProvider = StreamProvider.autoDispose.family<String?, String>(
  (ref, uid) => _waitForServer(
    ref.watch(familyRepositoryProvider)?.watchCorner(uid) ?? Stream.value(null),
  ),
  retry: (_, _) => null,
);

typedef ReminderListKey = ({String child, String author, String? link});

final familyRemindersProvider = StreamProvider.autoDispose
    .family<List<FamilyReminder>, ReminderListKey>(
      (ref, key) => _waitForServer(
        ref.watch(familyRepositoryProvider)?.watchReminders(key) ??
            Stream.value([]),
      ),
      retry: (_, _) => null,
    );

const familyInitialSyncTimeout = Duration(seconds: 6);

Stream<T> _waitForServer<T>(Stream<T> source) => Stream.multi((controller) {
  // Keep listening after the deadline so a confirmed snapshot can recover
  // the UI when Firestore reconnects. An idle healthy stream does not expire.
  final timer = Timer(familyInitialSyncTimeout, () {
    controller.addError(TimeoutException('Waiting for a server snapshot'));
  });
  final subscription = source.listen(
    (data) {
      timer.cancel();
      controller.add(data);
    },
    onError: (Object error, StackTrace stack) {
      timer.cancel();
      controller.addError(error, stack);
    },
    onDone: () {
      if (timer.isActive) {
        controller.addError(StateError('No server snapshot received'));
      }
      timer.cancel();
      controller.close();
    },
  );
  controller.onCancel = () {
    timer.cancel();
    return subscription.cancel();
  };
});

class FamilyRepository {
  FamilyRepository(this._db, this._gateway, this.uid);
  final FirebaseFirestore _db;
  final MqttService _gateway;
  final String uid;

  CollectionReference<Map<String, dynamic>> get _links =>
      _db.collection(FirestorePaths.familyLinks);
  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection(FirestorePaths.familyInvites);

  Stream<FamilyLink?> watchParent() => _links
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map((doc) => doc.data() == null ? null : _link(doc));

  Stream<List<FamilyLink>> watchChildren() => _links
      .where('parentId', isEqualTo: uid)
      .limit(25)
      .snapshots(includeMetadataChanges: true)
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map((result) => result.docs.map(_link).toList());

  Future<String> invite(String child) => _familyRequest(() async {
    final target = child.trim();
    if (target == uid) throw const AppException(AppStrings.familyInviteSelf);
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(target)) {
      throw const AppException(AppStrings.familyAccountCodeInvalid);
    }
    final ref = _invites.doc();
    await _db.runTransaction((transaction) async {
      final profile = await transaction.get(_db.doc(FirestorePaths.user(uid)));
      final name = profile.data()?['displayName'];
      if (name is! String) {
        throw const AppException(AppStrings.familyInvitePermission);
      }
      transaction.set(ref, {
        'parentId': uid,
        'parentName': name,
        'childId': target,
        'expiresAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(hours: 1)),
        ),
        'claimedAt': null,
      });
    }, timeout: const Duration(seconds: 15));
    return ref.id;
  });

  Future<void> accept(String code) => _familyRequest(() async {
    final id = code.trim();
    if (!RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(id)) {
      throw const AppException(AppStrings.familyInviteFormat);
    }
    final invitation = _invites.doc(id);
    final link = _links.doc(uid);
    await _db.runTransaction((transaction) async {
      final invite = (await transaction.get(invitation)).data();
      if (invite == null) {
        throw const AppException(AppStrings.familyInviteUnknown);
      }
      if (invite['parentId'] == uid) {
        throw const AppException(AppStrings.familyInviteSelf);
      }
      if (invite['childId'] != uid) {
        throw const AppException(AppStrings.familyInvitePermission);
      }
      if (invite['claimedAt'] != null) {
        throw const AppException(AppStrings.familyInviteUsed);
      }
      if (!(invite['expiresAt'] as Timestamp).toDate().isAfter(
        DateTime.now(),
      )) {
        throw const AppException(AppStrings.familyInviteExpired);
      }
      final existing = await transaction.get(link);
      if (existing.exists) {
        throw const AppException(AppStrings.familyAlreadyLinked);
      }
      final profile = await transaction.get(_db.doc(FirestorePaths.user(uid)));
      final name = profile.data()?['displayName'];
      if (name is! String) {
        throw const AppException(AppStrings.familyInvitePermission);
      }
      transaction.set(link, {
        'parentId': invite['parentId'],
        'parentName': invite['parentName'],
        'childName': name,
        'inviteId': id,
        'createdAt': FieldValue.serverTimestamp(),
      });
      transaction.update(invitation, {
        'claimedAt': FieldValue.serverTimestamp(),
      });
    }, timeout: const Duration(seconds: 15));
  });

  Future<void> checkSelfDeletionAllowed() => _familyRequest(() async {
    final link = await _links
        .doc(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(familyInitialSyncTimeout);
    if (link.exists) {
      throw const AppException(AppStrings.familyManagedDeletionDenied);
    }
  });

  Future<T> _familyRequest<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TimeoutException {
      throw const AppException(AppStrings.familyInviteNetwork);
    } on FirebaseException catch (error) {
      throw AppException(switch (error.code) {
        'permission-denied' ||
        'unauthenticated' => AppStrings.familyInvitePermission,
        'unavailable' ||
        'deadline-exceeded' ||
        'cancelled' => AppStrings.familyInviteNetwork,
        _ => AppStrings.familyInviteFailed,
      }, cause: error);
    }
  }

  Future<void> unlink(FamilyLink link) async {
    final target = _links.doc(link.childId);
    await _db.runTransaction((transaction) async {
      final saved = (await transaction.get(target)).data();
      if (saved?['inviteId'] == link.id) transaction.delete(target);
    });
  }

  Stream<String?> watchCorner(String child) => _db
      .doc(FirestorePaths.familyCorner(child))
      .snapshots(includeMetadataChanges: true)
      .where((doc) => !doc.metadata.isFromCache)
      .map((doc) => doc.data()?['deviceId'] as String?);

  Future<void> assignCorner(String deviceId, String timeZone) async {
    final device = _db.collection(FirestorePaths.devices).doc(deviceId);
    final corner = _db.doc(FirestorePaths.familyCorner(uid));
    final saved = await device.get(const GetOptions(source: Source.server));
    final data = saved.data();
    if (data == null ||
        data['ownerUid'] != uid ||
        data['claimedAt'] is! Timestamp) {
      throw const AppException(AppStrings.familyNoCorner);
    }
    // Reapply an existing assignment when its initial gateway request timed out.
    Map<String, dynamic>? old;
    try {
      old = (await corner.get(const GetOptions(source: Source.server))).data();
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
    }
    final sameClaim =
        old?['deviceId'] == deviceId && old?['claimedAt'] == data['claimedAt'];
    await corner.set({
      'deviceId': deviceId,
      'timeZone': timeZone,
      'claimedAt': data['claimedAt'],
      'assignmentId': sameClaim ? old!['assignmentId'] : _links.doc().id,
    });
    final gateway = _gateway;
    if (gateway is! ReadoraMqttService) {
      throw const AppException(AppStrings.familyGatewayError);
    }
    await gateway.assignFamilyCorner();
  }

  Future<FamilyReport> report(
    String child,
    DateTime date,
    FamilyReportPeriod period,
  ) async {
    final gateway = _gateway;
    if (gateway is! ReadoraMqttService) {
      throw const AppException(AppStrings.familyGatewayError);
    }
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return FamilyReport.fromJson(
      await gateway.familyReport(child, '$year-$month-$day', period.name),
    );
  }

  CollectionReference<Map<String, dynamic>> _items(String child) =>
      _db.collection(FirestorePaths.familyReminderItems(child));

  Stream<List<FamilyReminder>> watchReminders(ReminderListKey key) =>
      _items(key.child)
          .where('authorId', isEqualTo: key.author)
          .where(
            'linkId',
            isEqualTo: key.link,
            isNull: key.link == null ? true : null,
          )
          .limit(25)
          .snapshots(includeMetadataChanges: true)
          .where(
            (result) =>
                !result.metadata.isFromCache &&
                !result.metadata.hasPendingWrites,
          )
          .map((result) => result.docs.map(_reminder).toList());

  Future<void> saveReminder(
    ReminderListKey key, {
    FamilyReminder? previous,
    required int hour,
    required int minute,
    required int days,
    required String text,
  }) async {
    final clean = toNfc(text.trim());
    if (clean.isEmpty || clean.length > 160 || days <= 0 || days > 127) {
      throw const AppException(AppStrings.familyInvalidSchedule);
    }
    final doc = previous == null
        ? _items(key.child).doc()
        : _items(key.child).doc(previous.id);
    await _db.runTransaction((transaction) async {
      final current = previous == null
          ? null
          : (await transaction.get(doc)).data();
      if (previous != null && current == null) {
        throw const AppException(AppStrings.familyInvalidSchedule);
      }
      transaction.set(doc, {
        'authorId': uid,
        'linkId': key.link,
        'hour': hour,
        'minute': minute,
        'days': days,
        'text': clean,
        'textNorm': normalizeVi(clean),
        'version': (current?['version'] as int? ?? 0) + 1,
        'ackVersion': 0,
        'exact': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteReminder(String child, String id) =>
      _items(child).doc(id).delete();

  Future<void> acknowledge(FamilyReminder reminder, bool? exact) async {
    final version = exact == null ? 0 : reminder.version;
    if (reminder.ackVersion == version && reminder.exact == exact) return;
    await _items(uid)
        .doc(reminder.id)
        .update({'ackVersion': version, 'exact': exact});
  }

  FamilyLink _link(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return FamilyLink(
      doc.id,
      data['parentId'] as String,
      data['inviteId'] as String,
      data['childName'] as String,
      data['parentName'] as String,
    );
  }

  FamilyReminder _reminder(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return FamilyReminder(
      id: doc.id,
      authorId: data['authorId'] as String,
      linkId: data['linkId'] as String?,
      hour: data['hour'] as int,
      minute: data['minute'] as int,
      days: data['days'] as int,
      text: data['text'] as String,
      version: data['version'] as int,
      ackVersion: data['ackVersion'] as int,
      exact: data['exact'] as bool?,
    );
  }
}
