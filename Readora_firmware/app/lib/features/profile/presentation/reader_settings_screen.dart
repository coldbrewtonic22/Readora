import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/checkin/application/checkin_reminder.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/domain/app_user.dart';

import 'profile_dialogs.dart';

class ReaderSettingsScreen extends ConsumerStatefulWidget {
  const ReaderSettingsScreen({super.key});
  @override
  ConsumerState<ReaderSettingsScreen> createState() =>
      _ReaderSettingsScreenState();
}

class _ReaderSettingsScreenState extends ConsumerState<ReaderSettingsScreen> {
  bool _saving = false;
  int _versionTaps = 0;
  Timer? _versionTapWindow;

  @override
  void dispose() {
    _versionTapWindow?.cancel();
    super.dispose();
  }

  void _resetVersionTaps() {
    _versionTapWindow?.cancel();
    _versionTapWindow = null;
    _versionTaps = 0;
  }

  void _tapVersion() {
    _versionTapWindow ??= Timer(const Duration(seconds: 3), _resetVersionTaps);
    _versionTaps++;
    if (_versionTaps < 7) return;
    _resetVersionTaps();
    context.push('/settings/debug');
  }

  Future<void> _update(
    AppUser user, {
    bool? autoPause,
    bool? reminder,
    int? goal,
    ThemeMode? mode,
  }) async {
    if (_saving) return;
    final previous = user.settings;
    setState(() => _saving = true);
    try {
      await ref
          .read(userRepositoryProvider)
          .updateSettings(
            user.uid,
            UserSettings(
              autoPause: autoPause ?? previous.autoPause,
              reminderEnabled: reminder ?? previous.reminderEnabled,
              dailyGoalMinutes: goal ?? previous.dailyGoalMinutes,
              themeMode: mode ?? previous.themeMode,
              defaultDeviceId: previous.defaultDeviceId,
            ),
          );
      if (reminder == true) await requestCheckinNotificationPermission();
    } on Exception {
      if (mounted) showProfileSaveError(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).value;
    final settings = user?.settings ?? const UserSettings();
    final devices = ref.watch(devicesProvider(false)).value ?? const [];
    final defaultDevice = devices
        .where((row) => row.id == settings.defaultDeviceId)
        .firstOrNull;
    final awaySeconds = defaultDevice?.settings['awayTimeoutSec'] as int?;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: AppTokens.readingAppBarHeight,
        titleSpacing: 0,
        title: Text(
          AppStrings.profileSettings,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontSize: AppTokens.nfcTitleSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space12,
          AppTokens.space16,
          AppTokens.space24,
        ),
        children: [
          const _SettingsHeading(AppStrings.profileReadingSection),
          const SizedBox(height: AppTokens.space8),
          _SettingsCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(
                    left: AppTokens.space16,
                    right: AppTokens.space8,
                  ),

                  value: settings.autoPause,
                  title: Text(
                    AppStrings.profileAutoPause,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(letterSpacing: 0),
                  ),
                  subtitle: Text(
                    devices.isEmpty
                        ? AppStrings.profileNoDevice
                        : AppStrings.profileAutoPauseHint,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(letterSpacing: 0),
                  ),
                  onChanged: user == null || _saving || devices.isEmpty
                      ? null
                      : (value) => _update(user, autoPause: value),
                ),
                if (defaultDevice != null && awaySeconds != null) ...[
                  const _SettingsDivider(),
                  ListTile(
                    title: const Text(AppStrings.profileAwayTimeout),
                    subtitle: Text(
                      '${AppStrings.sessionMinuteCount(awaySeconds ~/ 60)} · ${defaultDevice.name}',
                    ),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () => context.push(
                      '/devices/${Uri.encodeComponent(defaultDevice.id)}',
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space24),
          const _SettingsHeading(AppStrings.profileGoals),
          const SizedBox(height: AppTokens.space8),
          _SettingsCard(
            child: Column(
              children: [
                ListTile(
                  title: const Text(AppStrings.profileDailyGoal),
                  subtitle: const Text(AppStrings.profileGoalRange),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppStrings.sessionMinuteCount(
                          settings.dailyGoalMinutes,
                        ),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(width: AppTokens.space8),
                      const Icon(
                        Symbols.chevron_right_rounded,
                        size: AppTokens.space20,
                      ),
                    ],
                  ),
                  onTap: user == null || _saving
                      ? null
                      : () async {
                          final value = await showProfileTextDialog(
                            context,
                            AppStrings.profileDailyGoal,
                            '${settings.dailyGoalMinutes}',
                            number: true,
                          );
                          if (!mounted || value == null) return;
                          final goal = int.tryParse(value.trim());
                          if (goal == null || goal < 5 || goal > 240) {
                            if (context.mounted) showProfileSaveError(context);
                            return;
                          }
                          await _update(user, goal: goal);
                        },
                ),
                const _SettingsDivider(),
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(
                    left: AppTokens.space16,
                    right: AppTokens.space8,
                  ),

                  title: Text(
                    AppStrings.profileReminder,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(letterSpacing: 0),
                  ),
                  subtitle: Text(
                    AppStrings.profileReminderHint,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(letterSpacing: 0),
                  ),
                  value: settings.reminderEnabled,
                  onChanged: user == null || _saving
                      ? null
                      : (value) => _update(user, reminder: value),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space24),
          const _SettingsHeading(AppStrings.profileAppearance),
          const SizedBox(height: AppTokens.space8),
          _SettingsCard(
            child: Column(
              children: [
                for (final mode in [
                  ThemeMode.light,
                  ThemeMode.dark,
                  ThemeMode.system,
                ]) ...[
                  if (mode != ThemeMode.light) const _SettingsDivider(),
                  ListTile(
                    title: Text(switch (mode) {
                      ThemeMode.light => AppStrings.profileLight,
                      ThemeMode.dark => AppStrings.profileDark,
                      ThemeMode.system => AppStrings.profileSystem,
                    }),
                    trailing: Icon(
                      color: settings.themeMode == mode
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      settings.themeMode == mode
                          ? Symbols.radio_button_checked_rounded
                          : Symbols.radio_button_unchecked_rounded,
                    ),
                    onTap: user == null || _saving
                        ? null
                        : () => _update(user, mode: mode),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space24),
          const _SettingsHeading(AppStrings.profileAboutSection),
          const SizedBox(height: AppTokens.space8),
          _SettingsCard(
            child: Column(
              children: [
                ListTile(
                  title: const Text(AppStrings.profileAbout),
                  subtitle: const Text(AppStrings.profileAboutHint),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: AppStrings.appName,
                    applicationVersion: AppStrings.appVersion,
                  ),
                ),
                const _SettingsDivider(),
                ListTile(
                  title: const Text(AppStrings.profileVersion),
                  trailing: const Text(AppStrings.appVersion),
                  onTap: kDebugMode ? _tapVersion : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: child,
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppTokens.space4),
    child: Text(
      title,
      style: Theme.of(context).textTheme.labelLarge
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    indent: AppTokens.space16,
    endIndent: AppTokens.space8,
  );
}
