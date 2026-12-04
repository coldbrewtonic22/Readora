import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/firebase/firebase_setup.dart';
import '../../../core/services/mqtt_service.dart';
import '../../auth/application/auth_providers.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';

final deviceDeliveryProvider = Provider<DeviceDelivery?>((ref) {
  final account = ref.watch(activeAccountIdProvider);
  if (account == null ||
      account.isEmpty ||
      !ref.watch(firebaseEnabledProvider)) {
    return null;
  }
  final mqtt = ref.watch(mqttServiceProvider);
  final key = 'readora-iot-${Uri.encodeComponent(account)}.json';
  final file = getApplicationSupportDirectory().then(
    (folder) => File('${folder.path}/$key'),
  );
  final delivery = DeviceDelivery(
    key: key,
    mqtt: mqtt,
    load: () async {
      final target = await file;
      return await target.exists() ? target.readAsString() : null;
    },
    save: (value) async {
      final target = await file;
      await target.parent.create(recursive: true);
      final temporary = File('${target.path}.tmp');
      await temporary.writeAsString(value, flush: true);
      await temporary.rename(target.path);
    },
  );
  ref.listen(activeSessionProvider, (_, next) {
    final snapshot = next.asData;
    if (snapshot != null) delivery.observe(snapshot.value);
  }, fireImmediately: true);
  ref.onDispose(delivery.close);
  return delivery;
});

typedef _ReadingOnDevice = ({String deviceId, String sessionId});

class DeviceDelivery {
  DeviceDelivery({
    required this.key,
    required this.mqtt,
    required Future<String?> Function() load,
    required this.save,
    Duration retryInterval = const Duration(seconds: 10),
  }) {
    _ready = (_storageWrites[key] ?? Future<void>.value()).then((_) async {
      final raw = await load();
      if (raw == null) return;
      try {
        final stored = jsonDecode(raw) as Map<String, dynamic>;
        _sessions.addAll(Map<String, String>.from(stored['sessions'] as Map));
        final configs = stored['settings'] as Map<String, dynamic>;
        _settings.addAll(
          configs.map(
            (id, config) =>
                MapEntry(id, Map<String, dynamic>.from(config as Map)),
          ),
        );
      } on TypeError {
        throw const FormatException('Invalid device delivery file');
      }
    });
    _timer = Timer.periodic(retryInterval, (_) => unawaited(flush()));
    unawaited(flush());
  }

  final String key;
  final MqttService mqtt;
  final Future<void> Function(String) save;
  final _sessions = <String, String>{};
  final _settings = <String, Map<String, dynamic>>{};
  static final _storageWrites = <String, Future<void>>{};
  late final Future<void> _ready;
  late final Timer _timer;
  _ReadingOnDevice? _active;
  bool _sessionKnown = false;
  bool _closed = false;
  bool _settingsQueuedDuringSend = false;
  Future<void>? _sending;

  void observe(ReadingSession? session) {
    if (_closed) return;
    _active = session?.kind == SessionKind.read && session?.deviceId != null
        ? (deviceId: session!.deviceId!, sessionId: session.id)
        : null;
    _sessionKnown = true;
    unawaited(flush());
  }

  Future<void> _change(
    bool Function(Map<String, String>, Map<String, Map<String, dynamic>>) edit,
  ) {
    final pending = (_storageWrites[key] ?? Future<void>.value()).then((
      _,
    ) async {
      await _ready;
      if (_closed) return;
      final sessions = Map<String, String>.of(_sessions);
      final settings = Map<String, Map<String, dynamic>>.of(_settings);
      if (!edit(sessions, settings)) return;
      await save(jsonEncode({'sessions': sessions, 'settings': settings}));
      _sessions
        ..clear()
        ..addAll(sessions);
      _settings
        ..clear()
        ..addAll(settings);
    });
    final settled = pending.then((_) {}, onError: (Object _, StackTrace _) {});
    _storageWrites[key] = settled;
    unawaited(
      settled.then((_) {
        if (identical(_storageWrites[key], settled)) _storageWrites.remove(key);
      }),
    );
    return pending;
  }

  Future<void> queueSettings(
    String deviceId,
    Map<String, dynamic> settings,
  ) async {
    if (_closed) return;
    await _change((_, queued) {
      queued[deviceId] = Map.unmodifiable(settings);
      return true;
    });
    if (_sending == null) {
      unawaited(flush());
    } else {
      _settingsQueuedDuringSend = true;
    }
  }

  /// Store the id before a retained running or paused message can reach MQTT.
  Future<bool> prepareSession(String deviceId, String sessionId) async {
    final wanted = (deviceId: deviceId, sessionId: sessionId);
    if (_closed || !_sessionKnown || _active != wanted) return false;
    await _change((sessions, _) {
      if (_active != wanted || sessions[deviceId] == sessionId) return false;
      sessions[deviceId] = sessionId;
      return true;
    });
    return !_closed && _active == wanted && _sessions[deviceId] == sessionId;
  }

  Future<void> flush() {
    if (_closed) return Future.value();
    return _sending ??= _drain().whenComplete(() async {
      _sending = null;
      if (!_settingsQueuedDuringSend) return;
      _settingsQueuedDuringSend = false;
      await flush();
    });
  }

  Future<void> _drain() async {
    try {
      await _ready;
      for (final entry in _settings.entries.toList()) {
        if (_closed) return;
        try {
          await mqtt.pushConfig(entry.key, entry.value);
          await _change((_, queued) {
            if (!identical(queued[entry.key], entry.value)) return false;
            queued.remove(entry.key);
            return true;
          });
        } on Exception {
          // Firestore remains authoritative. Keep the retry marker.
        }
      }
      if (!_sessionKnown) return;
      for (final entry in _sessions.entries.toList()) {
        if (_closed) return;
        // An active read on this device now supersedes an earlier read.
        if (_active?.deviceId == entry.key ||
            _sessions[entry.key] != entry.value) {
          continue;
        }
        try {
          await mqtt.publishSession(
            entry.key,
            state: 'ended',
            sessionId: entry.value,
          );
          await _change((sessions, _) {
            if (sessions[entry.key] != entry.value) return false;
            sessions.remove(entry.key);
            return true;
          });
        } on Exception {
          // Keep the id for the next attempt or app launch.
        }
      }
    } on Exception {
      // A damaged or unavailable store cannot acknowledge a command.
    }
  }

  void close() {
    _closed = true;
    _timer.cancel();
  }
}
