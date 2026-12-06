import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:readora/core/services/mqtt_service.dart';

void main() {
  test(
    'gateway failure is offline and retry obtains fresh telemetry',
    () async {
      var response = http.Response('', 503);
      final service = ReadoraMqttService(
        gateway: 'https://gateway.example.test',
        token: () async => 'test',
        client: MockClient((_) async => response),
      );
      final states = StreamIterator(service.watch('device'));
      addTearDown(() async {
        await states.cancel();
        await service.disconnect();
      });

      expect(await states.moveNext(), isTrue);
      expect(states.current.reconnecting, isTrue);
      expect(states.current.online, isFalse);
      expect(await states.moveNext(), isTrue);
      expect(states.current.connectionFailed, isTrue);
      expect(states.current.online, isFalse);

      response = http.Response(
        '{"connected":true,"devices":{"device":{"online":true,"brightness":180}}}',
        200,
      );
      await service.connect();
      expect(await states.moveNext(), isTrue);
      expect(states.current.online, isTrue);
      expect(states.current.connectionFailed, isFalse);
      expect(states.current.brightness, 180);

      response = http.Response(
        '{"connected":true,"devices":{"device":{"online":false}}}',
        200,
      );
      await service.connect();
      expect(await states.moveNext(), isTrue);
      expect(states.current.online, isFalse);
      expect(states.current.connectionFailed, isFalse);
    },
  );

  test('simulated light controls update only local telemetry', () async {
    final service = FakeMqttService();
    final states = StreamIterator(service.watch(simulatedDeviceId));
    addTearDown(() async {
      await states.cancel();
      await service.disconnect();
    });
    expect(await states.moveNext(), isTrue);
    expect(states.current.online, isTrue);
    await service.setLight(simulatedDeviceId, LightMode.reading);
    expect(await states.moveNext(), isTrue);
    expect(states.current.lightMode, LightMode.reading);
    await service.pushConfig(simulatedDeviceId, {'readingBrightness': 128});
    expect(await states.moveNext(), isTrue);
    expect(states.current.brightness, 128);
  });
}
