import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../auth/application/auth_providers.dart';
import '../data/sessions_repository.dart';
import '../domain/reading_session.dart';

const _channel = MethodChannel('readora/reading_timer');

final readingNotificationProvider = Provider<void>((ref) {
  if (!Platform.isAndroid) return;

  ReadingSession? current() {
    if (ref.read(activeAccountIdProvider) == null) return null;
    final session = ref.read(activeSessionProvider).asData?.value;
    return session?.kind == SessionKind.read ? session : null;
  }

  Future<void> update() async {
    final session = current();
    try {
      if (session == null) {
        await _channel.invokeMethod<void>('stop');
        return;
      }
      await _channel.invokeMethod<void>('update', {
        'sessionId': session.id,
        'bookTitle': session.bookTitle,
        'seconds': session.elapsedAt(ref.read(readingClockProvider)()),
        'paused': session.isPaused,
      });
    } on PlatformException catch (error) {
      debugPrint('Reading notification unavailable: ${error.code}');
    } on MissingPluginException {
      // Native service unavailable in Flutter-only runners.
    }
  }

  Future<void> handle(String action, Object? payload) async {
    if (!ref.mounted) return;
    final session = current();
    if (session == null || payload != session.id) return;
    try {
      if (action == 'toggle') {
        final repo = ref.read(sessionsRepositoryProvider);
        if (session.isPaused) {
          await repo.resume(session.id);
        } else {
          await repo.pause(session.id, PauseReason.manual);
        }
      } else if (action == 'finish') {
        final router = ref.read(routerProvider);
        if (router.state.matchedLocation != '/read/finish') {
          unawaited(
            router.push<void>(
              Uri(
                path: '/read/finish',
                queryParameters: {'session': session.id},
              ).toString(),
            ),
          );
        }
      }
    } on Exception catch (error) {
      debugPrint('Reading notification action failed: ${error.runtimeType}');
    }
  }

  Future<void> takeFinish() async {
    try {
      final id = await _channel.invokeMethod<String>('takePendingFinish');
      if (id != null) await handle('finish', id);
    } on PlatformException catch (error) {
      debugPrint('Reading notification action unavailable: ${error.code}');
    } on MissingPluginException {
      // Native service unavailable in Flutter-only runners.
    }
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'finishAvailable') {
      await takeFinish();
    } else {
      await handle(call.method, call.arguments);
    }
  });
  final lifecycle = AppLifecycleListener(
    onResume: () {
      unawaited(update());
      if (current() != null) unawaited(takeFinish());
    },
  );
  ref.listen(activeAccountIdProvider, (_, _) => unawaited(update()));
  ref.listen(activeSessionProvider, (_, _) {
    unawaited(update());
    if (current() != null) unawaited(takeFinish());
  });
  final heartbeat = Timer.periodic(const Duration(minutes: 1), (_) async {
    final session = current();
    if (session == null) return;
    try {
      await ref.read(sessionsRepositoryProvider).heartbeat(session.id);
    } on Exception catch (error) {
      debugPrint('Reading session heartbeat unavailable: ${error.runtimeType}');
    }
  });
  ref.onDispose(() {
    heartbeat.cancel();
    lifecycle.dispose();
    _channel.setMethodCallHandler(null);
  });
  unawaited(update());
});
