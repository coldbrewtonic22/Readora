import 'dart:async';

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/services/mqtt_service.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';

class ReadingDevice {
  const ReadingDevice(
    this.id,
    this.name,
    this.ownerUid,
    this.settings,
    this.firmware,
  );
  final String id, name;
  final String? ownerUid, firmware;
  final Map<String, dynamic> settings;
}

final devicesRepositoryProvider = Provider<DevicesRepository>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw const AppException(AppStrings.setupPending);
  return DevicesRepository(FirebaseFirestore.instance, uid);
});

final devicesProvider = StreamProvider.autoDispose
    .family<List<ReadingDevice>, bool>((ref, admin) {
      if (!ref.watch(firebaseEnabledProvider) ||
          ref.watch(currentUidProvider) == null ||
          (admin && !ref.watch(isAdminProvider))) {
        return Stream.value(const []);
      }
      return ref.watch(devicesRepositoryProvider).watch(admin: admin);
    });

final adminDeviceStatusProvider =
    StreamProvider.autoDispose<Map<String, DeviceState>>((ref) {
      if (!ref.watch(isAdminProvider)) return Stream.value(const {});
      final mqtt = ref.watch(mqttServiceProvider);
      unawaited(mqtt.connect().catchError((Object _) {}));
      return mqtt.watchRegisteredStatus();
    });

final adminDeviceOnlineProvider = StreamProvider.autoDispose<Map<String, bool>>(
  (ref) {
    final rows =
        ref.watch(adminDeviceStatusProvider).asData?.value ??
        const <String, DeviceState>{};
    return Stream.value(rows.map((id, state) => MapEntry(id, state.online)));
  },
);

class DevicesRepository {
  DevicesRepository(FirebaseFirestore firestore, this._uid)
    : _devices = firestore.collection(FirestorePaths.devices);

  static const defaults = <String, dynamic>{
    'awayTimeoutSec': 120,
    'luxThreshold': 50,
    'readingBrightness': 180,
    'welcomeEnabled': true,
  };
  static final _idPattern = RegExp(r'^rd-[a-z0-9]{12}$');
  final String _uid;
  final CollectionReference<Map<String, dynamic>> _devices;

  Stream<List<ReadingDevice>> watch({bool admin = false}) {
    final query = admin
        ? _devices
        : _devices.where('ownerUid', isEqualTo: _uid);
    return query.snapshots().map(
      (value) =>
          value.docs.map(_decode).toList()
            ..sort((left, right) => left.name.compareTo(right.name)),
    );
  }

  Future<String> register(String name) async {
    if (name.trim().isEmpty) throw const AppException(AppStrings.deviceError);
    final random = Random.secure();
    const symbols = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final id =
        'rd-${List.generate(12, (_) => symbols[random.nextInt(symbols.length)]).join()}';
    await _devices.doc(id).set({
      'name': toNfc(name.trim()),
      'ownerUid': null,
      'settings': defaults,
      'firmwareVersion': null,
      'lastSeenAt': null,
      'claimedAt': null,
      'createdBy': _uid,
    });
    return id;
  }

  Future<void> claim(String code) async {
    final uri = Uri.tryParse(code.trim());
    final id =
        uri?.scheme == 'readora' &&
            uri?.host == 'device' &&
            uri?.pathSegments.length == 1
        ? uri!.pathSegments.single
        : code.trim();
    if (!_idPattern.hasMatch(id)) {
      throw const AppException(AppStrings.deviceInvalidId);
    }
    final doc = _devices.doc(id);
    await doc.firestore.runTransaction((transaction) async {
      final current = (await transaction.get(doc)).data();
      if (current == null ||
          (current['ownerUid'] != null && current['ownerUid'] != _uid)) {
        throw const AppException(AppStrings.deviceInvalidId);
      }
      if (current['ownerUid'] == _uid) return;
      transaction.update(doc, {
        'ownerUid': _uid,
        'claimedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> update(
    String id, {
    String? name,
    Map<String, dynamic>? settings,
  }) => _devices.doc(id).update({
    if (name != null) 'name': toNfc(name.trim()),
    'settings': ?settings,
  });

  Future<Map<String, dynamic>> updateSetting(
    String id,
    String key,
    Object value,
  ) {
    if (!defaults.containsKey(key)) {
      throw ArgumentError.value(key, 'key', 'Unknown device setting');
    }
    final doc = _devices.doc(id);
    return doc.firestore.runTransaction((transaction) async {
      final current = (await transaction.get(doc)).data();
      if (current == null || current['ownerUid'] != _uid) {
        throw const AppException(AppStrings.deviceInvalidId);
      }
      final next = {
        ...defaults,
        ...?(current['settings'] as Map<String, dynamic>?),
        key: value,
      };
      transaction.update(doc, {'settings': next});
      return next;
    });
  }

  Future<void> unlink(String id) =>
      _devices.doc(id).update({'ownerUid': null, 'claimedAt': null});

  Future<void> delete(String id) => _devices.doc(id).delete();

  static ReadingDevice _decode(
    QueryDocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    return ReadingDevice(
      snapshot.id,
      data['name'] as String,
      data['ownerUid'] as String?,
      {...defaults, ...?(data['settings'] as Map<String, dynamic>?)},
      data['firmwareVersion'] as String?,
    );
  }
}
