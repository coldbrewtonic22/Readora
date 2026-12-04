import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../data/family_repository.dart';
import '../domain/family.dart';

class FamilyAlarms {
  const FamilyAlarms();

  static const _channel = MethodChannel('readora/family-alarms');

  Future<void> setOwner(String? uid) =>
      _channel.invokeMethod<void>('owner', uid);

  Future<({bool notifications, bool exact})> apply(
    String owner,
    List<FamilyReminder> reminders,
  ) async {
    final status = await _channel.invokeMapMethod<String, bool>('apply', {
      'owner': owner,
      'items': reminders.map((row) => row.toAlarm()).toList(),
    });
    return (
      notifications: status?['notifications'] == true,
      exact: status?['exact'] == true,
    );
  }

  Future<void> settings() => _channel.invokeMethod<void>('settings');
}

final familyAlarmsProvider = Provider<FamilyAlarms>(
  (ref) => const FamilyAlarms(),
);

final familyAlarmPermissionsProvider =
    NotifierProvider<
      FamilyAlarmPermissions,
      ({bool notifications, bool exact})?
    >(FamilyAlarmPermissions.new);

class FamilyAlarmPermissions
    extends Notifier<({bool notifications, bool exact})?> {
  @override
  ({bool notifications, bool exact})? build() => null;

  void update(({bool notifications, bool exact}) value) => state = value;
}

final familyAlarmSyncProvider = Provider<void>((ref) {
  final alarms = ref.read(familyAlarmsProvider);
  Future<void> queue = Future.value();
  var generation = 0;

  void run() {
    final access = ref.read(appAccessProvider);
    if (access == AppAccess.loading || access == AppAccess.unavailable) return;
    final repository = ref.read(familyRepositoryProvider);
    final result = ref.read(_localFamilyRemindersProvider);
    final current = ++generation;
    queue = queue
        .then((_) async {
          if (!ref.mounted || current != generation) return;
          await alarms.setOwner(repository?.uid);
          final reminders = result.asData?.value;
          if (!ref.mounted ||
              current != generation ||
              repository == null ||
              reminders == null) {
            return;
          }
          final status = await alarms.apply(repository.uid, reminders);
          if (!ref.mounted || current != generation) return;
          ref.read(familyAlarmPermissionsProvider.notifier).update(status);
          for (final reminder in reminders) {
            if (!ref.mounted || current != generation) break;
            await repository
                .acknowledge(
                  reminder,
                  status.notifications ? status.exact : null,
                )
                .catchError((Object _) {});
          }
        })
        .catchError((Object _) {});
  }

  ref.listen(appAccessProvider, (_, _) => run());
  ref.listen(_localFamilyRemindersProvider, (_, _) => run());
  final lifecycle = AppLifecycleListener(onResume: run);
  ref.onDispose(lifecycle.dispose);
  scheduleMicrotask(() {
    if (ref.mounted) run();
  });
});

final _localFamilyRemindersProvider =
    Provider<AsyncValue<List<FamilyReminder>>>((ref) {
      final repo = ref.watch(familyRepositoryProvider);
      if (repo == null) return const AsyncData([]);
      final own = ref.watch(
        familyRemindersProvider((
          child: repo.uid,
          author: repo.uid,
          link: null,
        )),
      );
      final relationship = ref.watch(parentLinkProvider);
      final children = relationship.asData;
      if (children == null || own.asData == null) return const AsyncLoading();
      final link = children.value;
      if (link == null) return own;
      final parent = ref.watch(
        familyRemindersProvider((
          child: repo.uid,
          author: link.parentId,
          link: link.id,
        )),
      );
      return parent.whenData((assigned) => [...own.asData!.value, ...assigned]);
    });
