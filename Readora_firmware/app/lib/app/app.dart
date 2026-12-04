import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/mqtt_service.dart';
import '../core/strings/app_strings.dart';
import '../features/audio/application/audio_controller.dart';
import '../features/auth/application/auth_providers.dart';
import '../features/checkin/application/checkin_reminder.dart';
import '../features/devices/data/reading_device_sync.dart';
import '../features/family/application/family_alarm_sync.dart';
import '../features/sessions/application/reading_notification.dart';
import '../features/offline/application/library_outbox.dart';
import '../features/sessions/data/sessions_repository.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(activeAccountIdProvider, (previous, current) {
      if (previous != null && previous != current) {
        ref.invalidate(audioControllerProvider);
        ref.invalidate(mqttServiceProvider);
      }
    });
    ref.listen(activeSessionProvider, (_, next) {
      final session = next.value;
      if (session != null &&
          ref.read(activeAccountIdProvider) != null &&
          AudioController.expiredListeningAt(
                session,
                ref.read(readingClockProvider)(),
              ) !=
              null) {
        ref.read(audioControllerProvider).recover(session);
      }
    });
    ref.watch(readingDeviceSyncProvider);
    ref.watch(readingNotificationProvider);
    ref.watch(checkinReminderProvider);
    ref.watch(familyAlarmSyncProvider);
    ref.watch(libraryOutboxProvider);
    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(currentUserProvider).value?.settings.themeMode,
      locale: const Locale('vi', 'VN'),
      supportedLocales: const [Locale('vi', 'VN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
