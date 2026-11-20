import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/mqtt_service.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import 'device_delivery.dart';

final readingDeviceSyncProvider = Provider<void>((ref) {
  final account = ref.watch(activeAccountIdProvider);
  if (account == null) return;
  final active = ref.watch(activeSessionProvider).value;
  final deviceId = active?.deviceId;
  final user = ref.watch(currentUserProvider).value;
  final mqtt = ref.watch(mqttServiceProvider);
  final delivery = ref.watch(deviceDeliveryProvider);
  if (active == null ||
      active.kind != SessionKind.read ||
      deviceId == null ||
      user == null ||
      user.uid != account ||
      user.status != UserStatus.active) {
    return;
  }

  final live = ref.watch(deviceStateProvider(deviceId)).value;
  final runtime = ref.watch(_devicePublicationProvider(account));
  if (live == null || !live.online) {
    runtime.last = null;
    return;
  }
  final expected = active.isPaused ? 'paused' : 'running';
  final key = (account, deviceId, active.id, expected);
  if (runtime.last != key) {
    runtime.last = key;
    unawaited(() async {
      try {
        if (delivery != null &&
            !await delivery.prepareSession(deviceId, active.id)) {
          if (runtime.last == key) runtime.last = null;
          return;
        }
        if (runtime.last != key) return;
        await mqtt.publishSession(
          deviceId,
          state: expected,
          sessionId: active.id,
          bookTitle: active.bookTitle,
        );
      } on Exception {
        if (runtime.last == key) runtime.last = null;
      }
    }());
  }
  if (!user.settings.autoPause || !live.presenceKnown) return;

  final repo = ref.read(sessionsRepositoryProvider);
  if (!live.present && !active.isPaused) {
    unawaited(
      repo.pause(active.id, PauseReason.away).catchError((Object _) {}),
    );
  } else if (live.present &&
      active.isPaused &&
      active.pauses.last.reason == PauseReason.away) {
    unawaited(repo.resume(active.id).catchError((Object _) {}));
  }
});

final _devicePublicationProvider = Provider.autoDispose
    .family<_LastDevicePublication, String>((_, _) => _LastDevicePublication());

class _LastDevicePublication {
  (String, String, String, String)? last;
}
