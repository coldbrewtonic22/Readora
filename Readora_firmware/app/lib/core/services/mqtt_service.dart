import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/application/auth_providers.dart';
import '../../features/auth/application/preview_session.dart';
import '../firebase/firebase_setup.dart';

enum LightMode { off, welcome, reading, auto, test }

class DeviceState {
  const DeviceState({
    this.online = false,
    this.reconnecting = false,
    this.connectionFailed = false,
    bool? present,
    this.presentSince,
    this.lux,
    this.lightMode,
    this.brightness,
    this.firmware,
  }) : _presence = present;
  final bool online, reconnecting, connectionFailed;
  final bool? _presence;
  bool get present => _presence == true;
  bool get presenceKnown => _presence != null;
  final DateTime? presentSince;
  final int? lux, brightness;
  final LightMode? lightMode;
  final String? firmware;

  DeviceState apply(String topic, Map<String, dynamic> value) {
    final status = topic == 'status';
    final presence = topic == 'presence';
    final light = topic == 'light/state';
    final epoch = value['since'] as int?;
    return DeviceState(
      online: status ? value['online'] == true : online,
      firmware: status ? (value['fw'] as String? ?? firmware) : firmware,
      present: presence ? value['present'] as bool? : _presence,
      presentSince: presence && epoch != null
          ? DateTime.fromMillisecondsSinceEpoch(epoch * 1000, isUtc: true)
          : presentSince,
      lux: presence ? (value['lux'] as num?)?.round() : lux,
      brightness: light ? (value['brightness'] as num?)?.round() : brightness,
      lightMode: light
          ? LightMode.values
                .where((mode) => mode.name == value['mode'])
                .firstOrNull
          : lightMode,
    );
  }
}

abstract class MqttService {
  Future<void> connect();
  Future<void> disconnect();
  Stream<DeviceState> watch(String deviceId);
  Stream<Map<String, bool>> watchAllOnline();
  Future<void> publishSession(
    String deviceId, {
    required String state,
    String? sessionId,
    String? bookTitle,
  });
  Future<void> setLight(String deviceId, LightMode mode, {int? brightness});
  Future<void> pushConfig(String deviceId, Map<String, dynamic> config);
}

final mqttServiceProvider = Provider<MqttService>((ref) {
  final owner = ref.watch(activeAccountIdProvider);
  final firebase = ref.watch(firebaseEnabledProvider);
  final service = ReadoraMqttService(
    token: () async {
      if (!firebase || owner == null || owner.isEmpty) return null;
      final user = FirebaseAuth.instance.currentUser;
      return user?.uid == owner ? user?.getIdToken() : null;
    },
  );
  ref.onDispose(() => unawaited(service.disconnect()));
  return service;
});

final deviceStateProvider = StreamProvider.autoDispose
    .family<DeviceState, String>((ref, id) {
      final service = ref.watch(deviceMqttServiceProvider(id));
      unawaited(service.connect().catchError((Object error) {}));
      return service.watch(id);
    });

const simulatedDeviceId = 'readora-local-simulation';

final deviceSimulationProvider = Provider<bool>(
  (_) => previewEnabled && (!FirebaseSetup.requested || FirebaseSetup.emulator),
);

final deviceMqttServiceProvider = Provider.autoDispose
    .family<MqttService, String>((ref, id) {
      if (id != simulatedDeviceId || !ref.watch(deviceSimulationProvider)) {
        return ref.watch(mqttServiceProvider);
      }
      final service = FakeMqttService();
      ref.onDispose(() => unawaited(service.disconnect()));
      return service;
    });

class FakeMqttService implements MqttService {
  final _events = StreamController<DeviceState>.broadcast();
  var _state = const DeviceState(
    online: true,
    present: false,
    lightMode: LightMode.auto,
    brightness: 180,
  );

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() => _events.close();

  @override
  Stream<DeviceState> watch(String deviceId) => Stream.multi((sink) {
    final subscription = _events.stream.listen(sink.add, onDone: sink.close);
    sink.onCancel = subscription.cancel;
    sink.add(_state);
  });

  @override
  Stream<Map<String, bool>> watchAllOnline() =>
      watch(simulatedDeviceId)
          .map((state) => {simulatedDeviceId: state.online});

  @override
  Future<void> publishSession(
    String deviceId, {
    required String state,
    String? sessionId,
    String? bookTitle,
  }) async {}

  @override
  Future<void> setLight(
    String deviceId,
    LightMode mode, {
    int? brightness,
  }) async {
    _state = _state.apply('light/state', {
      'mode': mode.name,
      'brightness': brightness ?? _state.brightness,
    });
    _events.add(_state);
  }

  @override
  Future<void> pushConfig(String deviceId, Map<String, dynamic> config) async {
    if (config['readingBrightness'] case final int level) {
      await setLight(deviceId, _state.lightMode!, brightness: level);
    }
  }
}

class ReadoraMqttService implements MqttService {
  ReadoraMqttService({
    required this.token,
    http.Client? client,
    String gateway = const String.fromEnvironment('READORA_IOT_GATEWAY_URL'),
  }) : _client = client ?? http.Client(),
       _root = Uri.tryParse(gateway);

  final Future<String?> Function() token;
  final http.Client _client;
  final Uri? _root;
  final _updates = StreamController<void>.broadcast();
  final _state = <String, DeviceState>{};
  final _watchers = <String, int>{};
  Map<String, DeviceState> _adminState = const {};
  Timer? _timer;
  var _watchAll = 0;
  var _failures = 0;
  bool _polling = false, _closed = false;

  bool get _configured =>
      _root?.scheme == 'https' &&
      _root?.host.isNotEmpty == true &&
      _root?.userInfo.isEmpty == true &&
      _root?.hasQuery == false &&
      _root?.hasFragment == false;

  @override
  Future<void> connect() async {
    if (_closed || !_configured) return;
    _timer?.cancel();
    _schedule(Duration.zero);
  }

  void _schedule(Duration delay) {
    if (_closed || !_configured || _polling || _timer?.isActive == true) return;
    _timer = Timer(delay, () => unawaited(_poll()));
  }

  Future<Map<String, dynamic>> _request(
    String path,
    Map<String, dynamic> data,
  ) async {
    if (_closed || !_configured) throw const _GatewayError(503);
    final idToken = await token().timeout(const Duration(seconds: 5));
    if (idToken == null || _closed) throw const _GatewayError(401);
    final root = _root!;
    final prefix = root.path.endsWith('/')
        ? root.path.substring(0, root.path.length - 1)
        : root.path;
    final response = await _client
        .post(
          root.replace(path: '$prefix/v1/$path'),
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(data),
        )
        .timeout(Duration(seconds: path == 'command' ? 24 : 5));
    if (response.statusCode != 200) throw _GatewayError(response.statusCode);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> assignFamilyCorner() async {
    await _request('family-assign', const {});
  }

  Future<Map<String, dynamic>> familyReport(
    String child,
    String date,
    String period,
  ) => _request('family-report', {
    'childUid': child,
    'date': date,
    'period': period,
  });

  Future<void> _poll() async {
    if (_closed || _polling || (_watchers.isEmpty && _watchAll == 0)) return;
    _polling = true;
    var failed = false;
    Future<Map<String, DeviceState>> status(String path, [String? id]) async {
      try {
        final result = await _request(path, {'deviceId': ?id});
        final devices = result['devices'] as Map<String, dynamic>;
        final connected = result['connected'] == true;
        failed |= !connected;
        final states = devices.map((id, value) {
          final row = value as Map<String, dynamic>;
          return MapEntry(
            id,
            DeviceState(
              online: connected && row['online'] == true,
              present: connected ? row['present'] as bool? : null,
              presentSince: row['since'] is int
                  ? DateTime.fromMillisecondsSinceEpoch(
                      (row['since'] as int) * 1000,
                      isUtc: true,
                    )
                  : null,
              lux: row['lux'] as int?,
              brightness: row['brightness'] as int?,
              firmware: row['fw'] as String?,
              lightMode: LightMode.values
                  .where((mode) => mode.name == row['mode'])
                  .firstOrNull,
              connectionFailed: !connected,
            ),
          );
        });
        if (!connected && id != null) {
          states.putIfAbsent(
            id,
            () => const DeviceState(connectionFailed: true),
          );
        }
        return states;
      } on _GatewayError catch (error) {
        failed = true;
        // A revoked link clears cached telemetry immediately.
        if ([401, 403, 404].contains(error.status)) {
          return {?id: const DeviceState(connectionFailed: true)};
        }
      } on Exception {
        failed = true;
      }
      return {
        ?id: const DeviceState(connectionFailed: true),
        if (id == null)
          for (final key in _adminState.keys)
            key: const DeviceState(connectionFailed: true),
      };
    }

    try {
      final ids = _watchers.keys.toList();
      final results = await Future.wait([
        for (final id in ids) status('device', id),
        if (_watchAll > 0) status('status'),
      ]);
      if (_closed) return;
      _state.clear();
      for (var index = 0; index < ids.length; index++) {
        if (_watchers.containsKey(ids[index])) _state.addAll(results[index]);
      }
      _adminState = results.length > ids.length ? results.last : const {};
      _updates.add(null);
    } finally {
      _polling = false;
      _failures = failed ? (_failures + 1).clamp(1, 5) : 0;
      if (_watchers.isNotEmpty || _watchAll > 0) {
        _schedule(
          Duration(
            milliseconds: failed
                ? (1000 << _failures).clamp(1000, 30000)
                : 1050,
          ),
        );
      }
    }
  }

  @override
  Stream<DeviceState> watch(String deviceId) => Stream.multi((sink) {
    _watchers.update(deviceId, (count) => count + 1, ifAbsent: () => 1);
    final subscription = _updates.stream.listen(
      (_) => sink.add(_state[deviceId] ?? const DeviceState()),
      onDone: sink.close,
    );
    sink.add(
      _state[deviceId] ??
          DeviceState(
            reconnecting: _configured,
            connectionFailed: !_configured,
          ),
    );
    _schedule(Duration.zero);
    sink.onCancel = () {
      if (_watchers[deviceId] == 1) {
        _watchers.remove(deviceId);
        _state.remove(deviceId);
      } else {
        _watchers.update(deviceId, (count) => count - 1);
      }
      return subscription.cancel();
    };
  });

  Stream<Map<String, DeviceState>> watchAdminStatus() async* {
    _watchAll++;
    _schedule(Duration.zero);
    try {
      yield _adminState;
      yield* _updates.stream.map((_) => _adminState);
    } finally {
      if (--_watchAll == 0) _adminState = const {};
    }
  }

  @override
  Stream<Map<String, bool>> watchAllOnline() => watchAdminStatus().map(
    (rows) => rows.map((id, state) => MapEntry(id, state.online)),
  );

  Future<void> _command(String id, Map<String, dynamic> data) async {
    await _request('command', {'deviceId': id, ...data});
  }

  @override
  Future<void> publishSession(
    String deviceId, {
    required String state,
    String? sessionId,
    String? bookTitle,
  }) => _command(deviceId, {
    'action': 'session',
    'state': state,
    'sessionId': sessionId,
    'bookTitle': bookTitle,
  });

  @override
  Future<void> setLight(String deviceId, LightMode mode, {int? brightness}) =>
      _command(deviceId, {
        'action': 'light',
        'mode': mode.name,
        'brightness': brightness,
      });

  @override
  Future<void> pushConfig(String deviceId, Map<String, dynamic> config) =>
      _command(deviceId, {'action': 'config', 'config': config});

  Future<void> adminTest(String deviceId) =>
      _command(deviceId, {'action': 'admin_test'});

  @override
  Future<void> disconnect() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    _client.close();
    await _updates.close();
  }
}

class _GatewayError implements Exception {
  const _GatewayError(this.status);
  final int status;
}

extension MqttAdminControls on MqttService {
  Future<void> testRegisteredDevice(String id) {
    final service = this;
    return service is ReadoraMqttService
        ? service.adminTest(id)
        : service.setLight(id, LightMode.test);
  }

  Stream<Map<String, DeviceState>> watchRegisteredStatus() {
    final service = this;
    return service is ReadoraMqttService
        ? service.watchAdminStatus()
        : service.watchAllOnline().map(
            (rows) => rows.map(
              (id, online) => MapEntry(id, DeviceState(online: online)),
            ),
          );
  }
}

int brightnessToPercent(int value) => (value.clamp(0, 255) * 100 / 255).round();
int percentToBrightness(int percent) =>
    (percent.clamp(0, 100) * 255 / 100).round();
