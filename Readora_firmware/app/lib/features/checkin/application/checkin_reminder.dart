import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../auth/application/auth_providers.dart';
import '../../sessions/data/sessions_repository.dart';
import 'checkin_service.dart';

const _channel = MethodChannel('readora/checkin_reminder');

typedef _Reminder = ({String? owner, String? qualifiedDay});

final _reminderState = Provider<_Reminder?>((ref) {
  if (!ref.watch(firebaseEnabledProvider)) return null;
  final access = ref.watch(appAccessProvider);
  if (access == AppAccess.loading) return null;
  final owner = ref.watch(activeAccountIdProvider);
  final profile = ref.watch(currentUserProvider).value;
  if (owner == null ||
      profile?.uid != owner ||
      !profile!.settings.reminderEnabled) {
    return (owner: null, qualifiedDay: null);
  }
  final records = ref.watch(checkinsProvider).asData?.value;
  if (records == null) return null;
  final day = sessionLocalDate(ref.read(readingClockProvider)());
  return (
    owner: owner,
    qualifiedDay:
        records.any((record) => record.date == day && record.qualified)
        ? day
        : null,
  );
});

final checkinReminderProvider = Provider<void>((ref) {
  if (!Platform.isAndroid || !ref.watch(firebaseEnabledProvider)) return;

  Future<void> sync(_Reminder? settings) async {
    if (settings == null) return;
    try {
      await _channel.invokeMethod<void>('configure', {
        'owner': settings.owner,
        'qualifiedDay': settings.qualifiedDay,
      });
    } on Exception catch (error) {
      debugPrint('Check-in reminder could not update: ${error.runtimeType}');
    }
  }

  Future<void> open() async {
    if (!ref.mounted) return;
    final account = ref.read(activeAccountIdProvider);
    if (account == null) return;
    try {
      final pending = await _channel.invokeMethod<String>('takeOpen');
      if (!ref.mounted ||
          pending != account ||
          ref.read(activeAccountIdProvider) != account) {
        return;
      }
      final router = ref.read(routerProvider);
      if (router.state.matchedLocation != '/checkin') router.go('/checkin');
    } on Exception catch (error) {
      debugPrint('Check-in reminder could not open: ${error.runtimeType}');
    }
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'openAvailable') await open();
  });
  final lifecycle = AppLifecycleListener(
    onResume: () {
      ref.invalidate(_reminderState);
      unawaited(sync(ref.read(_reminderState)));
      unawaited(open());
    },
  );
  ref.listen(
    _reminderState,
    (_, next) => unawaited(sync(next)),
    fireImmediately: true,
  );
  ref.listen(activeAccountIdProvider, (_, _) => unawaited(open()));
  ref.onDispose(() {
    lifecycle.dispose();
    _channel.setMethodCallHandler(null);
  });
});

Future<void> requestCheckinNotificationPermission() async {
  if (!Platform.isAndroid) return;
  try {
    await _channel.invokeMethod<void>('requestPermission');
  } on Exception catch (error) {
    debugPrint(
      'Check-in notification permissions unavailable: ${error.runtimeType}',
    );
  }
}
