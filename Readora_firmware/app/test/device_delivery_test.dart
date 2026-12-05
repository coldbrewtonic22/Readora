import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:readora/core/services/mqtt_service.dart';
import 'package:readora/features/devices/data/device_delivery.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';

const device = 'rd-aaaaabbbbbcc';

class _Mqtt extends Fake implements MqttService {
  bool available = false;
  Future<void> Function()? beforeConfig;
  final configs = <Map<String, dynamic>>[];
  final ended = <(String, String?)>[];

  @override
  Future<void> pushConfig(String deviceId, Map<String, dynamic> config) async {
    expect(deviceId, device);
    if (!available) throw Exception('Gateway unavailable');
    await beforeConfig?.call();
    configs.add(config);
  }

  @override
  Future<void> publishSession(
    String deviceId, {
    required String state,
    String? sessionId,
    String? bookTitle,
  }) async {
    expect(state, 'ended');
    if (!available) throw Exception('Gateway unavailable');
    ended.add((deviceId, sessionId));
  }
}

ReadingSession _read(String id) => ReadingSession(
  id: id,
  bookId: 'book',
  bookTitle: 'Book',
  startedAt: DateTime(2026, 11, 20),
  localDate: '2026-11-20',
  trigger: SessionTrigger.manual,
  kind: SessionKind.read,
  pauses: const [],
  deviceId: device,
);

void main() {
  testWidgets(
    'a stalled Firebase token cannot block or send a late gateway request',
    (tester) async {
      final token = Completer<String?>();
      var requests = 0;
      final mqtt = ReadoraMqttService(
        gateway: 'https://example.test',
        token: () => token.future,
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );
      addTearDown(mqtt.disconnect);
      final outcome = expectLater(
        mqtt.familyReport('child', '2026-12-05', 'day'),
        throwsA(isA<TimeoutException>()),
      );
      await tester.pump(const Duration(seconds: 5));
      await outcome;
      token.complete('late-token');
      await tester.pump();
      expect(requests, 0);
    },
  );
  late _Mqtt mqtt;
  String? disk;
  DeviceDelivery open() {
    final delivery = DeviceDelivery(
      key: 'test-device-delivery',
      mqtt: mqtt,
      load: () async => disk,
      save: (value) async => disk = value,
      retryInterval: const Duration(days: 1),
    );
    addTearDown(delivery.close);
    return delivery;
  }

  setUp(() {
    mqtt = _Mqtt();
    disk = null;
  });

  test('latest configuration survives restart and clears after ACK', () async {
    final first = open();
    await first.queueSettings(device, {'awayTimeoutSec': 180});
    await first.queueSettings(device, {'awayTimeoutSec': 240});
    await first.flush();
    expect(mqtt.configs, isEmpty);
    first.close();

    mqtt.available = true;
    final restarted = open();
    await restarted.flush();
    expect(mqtt.configs, [
      {'awayTimeoutSec': 240},
    ]);
    expect((jsonDecode(disk!) as Map)['settings'], isEmpty);
  });

  test(
    'a newer brightness sends immediately after an in-flight update',
    () async {
      final firstStarted = Completer<void>();
      final releaseFirst = Completer<void>();
      mqtt.available = true;
      mqtt.beforeConfig = () async {
        if (firstStarted.isCompleted) return;
        firstStarted.complete();
        await releaseFirst.future;
      };
      final delivery = open();
      await delivery.queueSettings(device, {'readingBrightness': 120});
      final sending = delivery.flush();
      await firstStarted.future;
      await delivery.queueSettings(device, {'readingBrightness': 185});
      releaseFirst.complete();
      await sending;

      expect(mqtt.configs, [
        {'readingBrightness': 120},
        {'readingBrightness': 185},
      ]);
      expect((jsonDecode(disk!) as Map)['settings'], isEmpty);
    },
  );

  test(
    'interrupted end waits for the first session snapshot after restart',
    () async {
      final first = open();
      first.observe(_read('read-1'));
      expect(await first.prepareSession(device, 'read-1'), isTrue);
      first.observe(null);
      await first.flush();
      first.close();

      mqtt.available = true;
      final restarted = open();
      await restarted.flush();
      expect(mqtt.ended, isEmpty);
      restarted.observe(null);
      await restarted.flush();
      expect(mqtt.ended, [(device, 'read-1')]);
      expect((jsonDecode(disk!) as Map)['sessions'], isEmpty);
    },
  );

  test(
    'an active read on the same device supersedes the previous marker',
    () async {
      final first = open();
      first.observe(_read('older'));
      expect(await first.prepareSession(device, 'older'), isTrue);
      first.close();

      mqtt.available = true;
      final restarted = open();
      restarted.observe(_read('newer'));
      expect(await restarted.prepareSession(device, 'newer'), isTrue);
      await restarted.flush();
      expect(mqtt.ended, isEmpty);
      restarted.observe(null);
      await restarted.flush();
      expect(mqtt.ended, [(device, 'newer')]);
    },
  );
}
