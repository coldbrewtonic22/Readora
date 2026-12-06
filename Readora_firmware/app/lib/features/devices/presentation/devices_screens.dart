import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/mqtt_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../../nfc/presentation/admin_orders_screen.dart';
import '../data/device_delivery.dart';
import '../data/devices_repository.dart';

const _simulatedDevice = ReadingDevice(
  simulatedDeviceId,
  AppStrings.deviceSimulationName,
  null,
  DevicesRepository.defaults,
  null,
);

final _deviceOwnerProvider = StreamProvider.autoDispose
    .family<AppUser?, String>((ref, uid) {
      if (!ref.watch(isAdminProvider)) return Stream.value(null);
      return ref.watch(userRepositoryProvider).watch(uid);
    });

String _ownerName(
  WidgetRef ref,
  ReadingDevice device, {
  bool includeEmail = false,
}) {
  final uid = device.ownerUid;
  if (uid == null || uid.isEmpty) return AppStrings.deviceUnowned;
  final profile = ref.watch(_deviceOwnerProvider(uid)).value;
  if (profile == null) return uid;
  return includeEmail
      ? '${profile.displayName} · ${profile.email}'
      : profile.displayName;
}

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({this.admin = false, super.key});
  final bool admin;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    try {
      final repo = ref.read(devicesRepositoryProvider);
      if (admin) {
        final name = await _deviceInput(context, AppStrings.deviceName, '');
        if (name == null || !context.mounted) return;
        final id = await repo.register(name);
        if (context.mounted) context.push('/admin/devices/$id?registered=1');
      } else {
        final code = await context.push<String>('/devices/scan');
        if (code != null) await repo.claim(code);
      }
    } on Exception catch (error) {
      if (context.mounted) _deviceError(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref
        .watch(currentUserProvider)
        .value
        ?.settings
        .defaultDeviceId;
    final devices = ref.watch(devicesProvider(admin));
    final simulation = !admin && ref.watch(deviceSimulationProvider);
    final online = admin ? ref.watch(adminDeviceOnlineProvider).value : null;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !admin,
        titleSpacing: admin ? null : 0,
        title: admin
            ? const AdminTitle(AppStrings.deviceAdmin, main: true)
            : const Text(AppStrings.deviceMine),
      ),
      bottomNavigationBar: admin
          ? const AdminNavigationBar(selected: 4)
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: FilledButton.icon(
                  onPressed: () => _add(context, ref),
                  icon: const Icon(Symbols.qr_code_scanner_rounded),
                  label: const Text(AppStrings.deviceLink),
                ),
              ),
            ),
      body: devices.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(devicesProvider(admin)),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (rows) => ListView(
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            if (admin && rows.isNotEmpty) ...[
              Text(
                AppStrings.deviceAdminCount(
                  rows.length,
                  rows.where((device) => online?[device.id] == true).length,
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppTokens.space12),
            ],
            if (rows.isEmpty) const Text(AppStrings.deviceEmpty),
            for (final device in rows)
              _DeviceRow(
                device: device,
                admin: admin,
                isDefault: device.id == selected,
              ),
            if (simulation)
              ListTile(
                leading: const Icon(Symbols.router_rounded),
                title: const Text(AppStrings.deviceSimulationName),
                subtitle: const Text(AppStrings.deviceSimulationHint),
                onTap: () => context.push('/devices/$simulatedDeviceId'),
              ),
            if (admin)
              FilledButton.icon(
                onPressed: () => _add(context, ref),
                icon: const Icon(Symbols.add_rounded),
                label: const Text(AppStrings.deviceRegister),
              )
            else
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Symbols.qr_code_rounded),
                title: Text(AppStrings.deviceQrHint),
              ),
          ],
        ),
      ),
    );
  }
}

class _DeviceRow extends ConsumerWidget {
  const _DeviceRow({
    required this.device,
    required this.admin,
    required this.isDefault,
  });
  final ReadingDevice device;
  final bool admin, isDefault;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = admin
        ? (ref.watch(adminDeviceStatusProvider).value?[device.id] ??
              const DeviceState())
        : ref.watch(deviceStateProvider(device.id)).value ??
              const DeviceState();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final firmware = live.firmware ?? device.firmware;
    return _DeviceCard(
      margin: const EdgeInsets.only(bottom: AppTokens.space12),
      color: live.online && live.present && !admin
          ? AppTokens.nfcLampSoft
          : null,
      child: ListTile(
        leading: admin
            ? const _RouterIcon()
            : SvgPicture.asset(
                'assets/figma/device-ring.svg',
                width: 48,
                height: 48,
                excludeFromSemantics: true,
              ),
        title: Text(
          device.name,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (admin) ...[
              Text(device.id),
              Text(
                [
                  '${AppStrings.deviceOwner}: ${_ownerName(ref, device)}',
                  if (firmware != null) 'fw $firmware',
                ].join(' · '),
              ),
              if (live.reconnecting)
                const Text(AppStrings.deviceReconnecting)
              else
                _OnlineStatus(live.online),
            ] else ...[
              Wrap(
                spacing: AppTokens.space4,
                runSpacing: AppTokens.space4,
                children: [
                  _DevicePill(_status(live)),
                  if (isDefault) const _DevicePill(AppStrings.deviceDefault),
                ],
              ),
              if (live.lightMode case final mode?)
                Text(AppStrings.deviceLightState(_modeLabel(mode))),
              Text(device.id, style: TextStyle(color: colors.onSurfaceVariant)),
            ],
          ],
        ),
        trailing: const Icon(Symbols.chevron_right_rounded),
        onTap: () =>
            context.push('${admin ? '/admin' : ''}/devices/${device.id}'),
      ),
    );
  }
}

class DeviceQrScreen extends StatefulWidget {
  const DeviceQrScreen({super.key});
  @override
  State<DeviceQrScreen> createState() => _DeviceQrScreenState();
}

class _DeviceQrScreenState extends State<DeviceQrScreen> {
  bool _selected = false;
  void _finish(String raw) {
    if (_selected || raw.isEmpty || !mounted) return;
    _selected = true;
    context.pop(raw);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(AppStrings.deviceLink)),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            onDetect: (capture) {
              final raw = capture.barcodes
                  .map((barcode) => barcode.rawValue)
                  .nonNulls
                  .where((value) => value.startsWith('readora://device/'))
                  .firstOrNull;
              if (raw != null) _finish(raw);
            },
          ),
        ),
        SafeArea(
          child: TextButton(
            onPressed: () async {
              final result = await _deviceInput(
                context,
                AppStrings.deviceCode,
                '',
              );
              if (result != null) _finish(result);
            },
            child: const Text(AppStrings.deviceCode),
          ),
        ),
      ],
    ),
  );
}

class DeviceDetailsScreen extends ConsumerStatefulWidget {
  const DeviceDetailsScreen({
    required this.id,
    this.admin = false,
    this.registered = false,
    super.key,
  });
  final String id;
  final bool admin, registered;
  @override
  ConsumerState<DeviceDetailsScreen> createState() =>
      _DeviceDetailsScreenState();
}

class _DeviceDetailsScreenState extends ConsumerState<DeviceDetailsScreen> {
  int? _brightness;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception catch (error) {
      if (mounted) _deviceError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final simulated =
        !widget.admin &&
        widget.id == simulatedDeviceId &&
        ref.watch(deviceSimulationProvider);
    final list = simulated
        ? const AsyncData([_simulatedDevice])
        : ref.watch(devicesProvider(widget.admin));
    final current = ref.watch(currentUserProvider).value;
    final mqtt = ref.watch(deviceMqttServiceProvider(widget.id));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: widget.admin
            ? AdminTitle(
                widget.registered
                    ? AppStrings.deviceRegister
                    : AppStrings.deviceGeneric,
              )
            : Text(
                list.value
                        ?.where((row) => row.id == widget.id)
                        .firstOrNull
                        ?.name ??
                    AppStrings.deviceMine,
              ),
        actions: [
          if (widget.admin &&
              !widget.registered &&
              list.value?.any((device) => device.id == widget.id) == true)
            IconButton(
              tooltip: AppStrings.deviceShowQr,
              icon: const Icon(Symbols.qr_code_rounded),
              onPressed: () {
                final code = 'readora://device/${widget.id}';
                showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text(AppStrings.deviceShowQr),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QrImageView(
                            data: code,
                            size: AppTokens.space48 * 4,
                            backgroundColor: AppTokens.surface,
                          ),
                          const SizedBox(height: AppTokens.space12),
                          SelectableText(code),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),

      bottomNavigationBar: widget.admin
          ? const AdminNavigationBar(selected: 4)
          : null,
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text(AppStrings.deviceError)),
        data: (rows) {
          final device = rows.where((row) => row.id == widget.id).firstOrNull;
          if (device == null) {
            return const Center(child: Text(AppStrings.deviceInvalidId));
          }
          final state = widget.admin
              ? (ref.watch(adminDeviceStatusProvider).value?[device.id] ??
                    const DeviceState())
              : ref.watch(deviceStateProvider(device.id)).value ??
                    const DeviceState(reconnecting: true);
          final settings = device.settings;
          final brightness =
              _brightness ??
              (simulated ? state.brightness : null) ??
              (settings['readingBrightness'] as int);
          final code = 'readora://device/${device.id}';
          final repo = simulated ? null : ref.read(devicesRepositoryProvider);

          Future<void> updateConfig(String key, Object value) async {
            if (simulated) {
              await mqtt.pushConfig(device.id, {key: value});
              return;
            }
            final delivery = ref.read(deviceDeliveryProvider);
            final next = await repo!.updateSetting(device.id, key, value);
            if (delivery != null) {
              await delivery.queueSettings(device.id, next);
            }
          }

          return ListView(
            padding: const EdgeInsets.all(AppTokens.space16),
            children: [
              if (widget.admin) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const _RouterIcon(),
                  title: Text(device.name, style: theme.textTheme.titleSmall),
                  subtitle: state.reconnecting || state.connectionFailed
                      ? Text(_status(state))
                      : _OnlineStatus(state.online),
                ),
                _DeviceCard(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space12),
                    child: Column(
                      children: [
                        _DeviceField(AppStrings.deviceId, device.id),
                        _DeviceField(
                          AppStrings.deviceFirmware,
                          state.firmware ?? device.firmware ?? '—',
                        ),
                        _DeviceField(
                          AppStrings.deviceOwner,
                          _ownerName(ref, device, includeEmail: true),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                _DeviceCard(
                  color: state.online && state.present
                      ? AppTokens.nfcLampSoft
                      : null,
                  child: ListTile(
                    leading: SvgPicture.asset(
                      'assets/figma/device-ring.svg',
                      width: 52,
                      height: 52,
                      excludeFromSemantics: true,
                    ),
                    title: simulated
                        ? const Text(AppStrings.deviceSimulationHint)
                        : state.online
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: _DevicePill(_status(state)),
                          )
                        : Text(_status(state)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (state.lux case final lux?)
                          Text(AppStrings.deviceRoomLight(lux)),
                        if (state.online && !simulated)
                          Text(
                            [
                              AppStrings.deviceOnline,
                              if (state.firmware ?? device.firmware
                                  case final firmware?)
                                AppStrings.deviceFirmwareVersion(firmware),
                            ].join(' · '),
                          ),
                      ],
                    ),
                  ),
                ),
              if (!simulated && !state.reconnecting && !state.online)
                OutlinedButton(
                  onPressed: () {
                    ref.invalidate(deviceStateProvider(device.id));
                    if (widget.admin) {
                      ref.invalidate(adminDeviceStatusProvider);
                    }
                    unawaited(mqtt.connect().catchError((Object _) {}));
                  },
                  child: const Text(AppStrings.retry),
                ),
              if (widget.admin && widget.registered) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Row(
                      children: [
                        QrImageView(
                          data: code,
                          size: AppTokens.space48 * 2,
                          backgroundColor: AppTokens.surface,
                        ),
                        const SizedBox(width: AppTokens.space12),
                        Expanded(child: SelectableText(code)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space12),
                if (widget.registered) ...[
                  SelectableText(
                    '#define DEVICE_ID "${device.id}"\n'
                    '#define MQTT_HOST "<cluster>.hivemq.cloud"\n'
                    '#define MQTT_PORT 8883\n#define MQTT_USER "${device.id}"\n'
                    '#define MQTT_PASS "<password>"',
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: code)),
                    icon: const Icon(Symbols.content_copy_rounded),
                    label: const Text(AppStrings.entriesCopy),
                  ),
                ],
              ],
              const SizedBox(height: AppTokens.space12),
              if (widget.admin) ...[
                _DeviceCard(
                  color: theme.colorScheme.surfaceContainer,
                  child: const ListTile(
                    leading: Icon(Symbols.lock_outline_rounded, size: 20),
                    title: Text(AppStrings.deviceAdminPrivacy),
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                FilledButton.tonalIcon(
                  onPressed: !state.online || _busy
                      ? null
                      : () => _run(() => mqtt.testRegisteredDevice(device.id)),
                  icon: const Icon(Symbols.lightbulb_outline_rounded),
                  label: const Text(AppStrings.deviceAdminTest),
                ),
              ] else ...[
                _DeviceCard(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.deviceLight,
                          style: AppTokens.panelTitle,
                        ),
                        Wrap(
                          spacing: AppTokens.space8,
                          runSpacing: AppTokens.space8,
                          children: [
                            for (final mode in [
                              LightMode.auto,
                              LightMode.reading,
                              LightMode.off,
                              LightMode.test,
                            ])
                              ChoiceChip(
                                selected: state.lightMode == mode,
                                backgroundColor:
                                    theme.colorScheme.surfaceContainerHighest,
                                shape: const StadiumBorder(),
                                side: BorderSide.none,
                                label: Text(_modeLabel(mode)),
                                onSelected: !state.online || _busy
                                    ? null
                                    : (_) => _run(
                                        () => mqtt.setLight(
                                          device.id,
                                          mode,
                                          brightness: brightness,
                                        ),
                                      ),
                              ),
                          ],
                        ),
                        if (state.lightMode case final mode?) ...[
                          const SizedBox(height: AppTokens.space8),
                          Text(
                            AppStrings.deviceLightState(_modeLabel(mode)),
                            style: AppTokens.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppTokens.space16),
                        Row(
                          children: [
                            const Icon(Symbols.brightness_6_rounded, size: 20),
                            const SizedBox(width: AppTokens.space8),
                            const Expanded(
                              child: Text(AppStrings.deviceBrightness),
                            ),
                            Text(
                              '${brightnessToPercent(brightness)}%',
                              style: AppTokens.buttonLabel,
                            ),
                          ],
                        ),
                        Slider(
                          min: 1,
                          max: 100,
                          value: brightnessToPercent(brightness)
                              .clamp(1, 100)
                              .toDouble(),
                          onChanged: !state.online || _busy
                              ? null
                              : (value) => setState(
                                  () => _brightness = percentToBrightness(
                                    value.round(),
                                  ),
                                ),
                          onChangeEnd: !state.online || _busy
                              ? null
                              : (value) => _run(() async {
                                  final level = percentToBrightness(
                                    value.round(),
                                  );
                                  try {
                                    await updateConfig(
                                      'readingBrightness',
                                      level,
                                    );
                                  } finally {
                                    if (mounted) {
                                      setState(() => _brightness = null);
                                    }
                                  }
                                }),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!simulated) ...[
                  const SizedBox(height: AppTokens.space12),
                  _DeviceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: Text(
                            AppStrings.profileSettings,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        ListTile(
                          title: const Text(AppStrings.deviceAway),
                          subtitle: const Text(AppStrings.deviceAwayHint),
                          trailing: Text(
                            AppStrings.sessionMinuteCount(
                              (settings['awayTimeoutSec'] as int) ~/ 60,
                            ),
                          ),
                          onTap: _busy
                              ? null
                              : () async {
                                  final raw = await _deviceInput(
                                    context,
                                    AppStrings.deviceAway,
                                    '${(settings['awayTimeoutSec'] as int) ~/ 60}',
                                    numeric: true,
                                  );
                                  final minutes = int.tryParse(raw ?? '');
                                  if (mounted &&
                                      minutes != null &&
                                      minutes >= 1 &&
                                      minutes <= 10) {
                                    await _run(
                                      () => updateConfig(
                                        'awayTimeoutSec',
                                        minutes * 60,
                                      ),
                                    );
                                  }
                                },
                        ),
                        ListTile(
                          title: const Text(AppStrings.deviceLux),
                          subtitle: const Text(AppStrings.deviceLuxHint),
                          trailing: Text('${settings['luxThreshold']} lux'),
                          onTap: _busy
                              ? null
                              : () async {
                                  final raw = await _deviceInput(
                                    context,
                                    AppStrings.deviceLux,
                                    '${settings['luxThreshold']}',
                                    numeric: true,
                                  );
                                  final lux = int.tryParse(raw ?? '');
                                  if (mounted &&
                                      lux != null &&
                                      lux >= 0 &&
                                      lux <= 10000) {
                                    await _run(
                                      () => updateConfig('luxThreshold', lux),
                                    );
                                  }
                                },
                        ),
                        SwitchListTile(
                          title: const Text(AppStrings.deviceWelcome),
                          value: settings['welcomeEnabled'] == true,
                          onChanged: _busy
                              ? null
                              : (value) => _run(
                                  () => updateConfig('welcomeEnabled', value),
                                ),
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    title: const Text(AppStrings.deviceRename),
                    onTap: _busy
                        ? null
                        : () async {
                            final name = await _deviceInput(
                              context,
                              AppStrings.deviceName,
                              device.name,
                            );
                            if (name != null && mounted) {
                              await _run(
                                () => repo!.update(device.id, name: name),
                              );
                            }
                          },
                  ),
                  if (!widget.admin &&
                      current != null &&
                      current.settings.defaultDeviceId != device.id)
                    ListTile(
                      title: const Text(AppStrings.deviceMakeDefault),
                      onTap: _busy
                          ? null
                          : () =>
                                _run(() => _updateDefault(current, device.id)),
                    ),
                ],
              ],
              if (device.ownerUid != null) ...[
                const SizedBox(height: AppTokens.space12),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!await _confirm(
                            context,
                            widget.admin
                                ? AppStrings.deviceRevoke
                                : AppStrings.deviceUnlink,
                          )) {
                            return;
                          }
                          await repo!.unlink(device.id);
                          if (current != null &&
                              current.settings.defaultDeviceId == device.id) {
                            await _updateDefault(current, null);
                          }
                          if (context.mounted) context.pop();
                        }),
                  child: Text(
                    widget.admin
                        ? AppStrings.deviceRevoke
                        : AppStrings.deviceUnlink,
                  ),
                ),
              ],
              if (widget.admin) ...[
                const SizedBox(height: AppTokens.space12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  ),
                  icon: const Icon(Symbols.delete_outline_rounded, size: 18),
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          if (!await _confirm(
                            context,
                            AppStrings.deviceDelete,
                          )) {
                            return;
                          }
                          await repo!.delete(device.id);
                          if (context.mounted) context.pop();
                        }),
                  label: const Text(AppStrings.deviceDelete),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _updateDefault(AppUser profile, String? id) {
    final settings = profile.settings;
    return ref
        .read(userRepositoryProvider)
        .updateSettings(
          profile.uid,
          UserSettings(
            defaultDeviceId: id,
            dailyGoalMinutes: settings.dailyGoalMinutes,
            autoPause: settings.autoPause,
            reminderEnabled: settings.reminderEnabled,
            themeMode: settings.themeMode,
          ),
        );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.child,
    this.color,
    this.margin = EdgeInsets.zero,
  });
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: color ?? colors.surface,
      margin: margin,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(
          color: color == null ? colors.outlineVariant : Colors.transparent,
        ),
      ),
      child: child,
    );
  }
}

class _RouterIcon extends StatelessWidget {
  const _RouterIcon();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Icon(Symbols.router_rounded, size: 20, color: colors.primary),
    );
  }
}

class _DevicePill extends StatelessWidget {
  const _DevicePill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    ),
  );
}

class _OnlineStatus extends StatelessWidget {
  const _OnlineStatus(this.online);
  final bool online;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          Symbols.circle,
          size: 9,
          fill: online ? 1 : 0,
          color: online ? theme.colorScheme.primary : theme.colorScheme.outline,
        ),
        const SizedBox(width: AppTokens.space4),
        Text(
          online ? AppStrings.deviceOnline : AppStrings.deviceOffline,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _DeviceField extends StatelessWidget {
  const _DeviceField(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          Expanded(
            flex: 2,
            child: Text(value, style: theme.textTheme.labelMedium),
          ),
        ],
      ),
    );
  }
}

String _modeLabel(LightMode mode) => switch (mode) {
  LightMode.auto => AppStrings.deviceAuto,
  LightMode.reading => AppStrings.read,
  LightMode.off => AppStrings.audioOff,
  LightMode.welcome => AppStrings.deviceWelcomeMode,
  LightMode.test => AppStrings.deviceTest,
};

String _status(DeviceState state) => state.reconnecting
    ? AppStrings.deviceReconnecting
    : state.connectionFailed
    ? AppStrings.deviceConnectionFailed
    : !state.online
    ? AppStrings.deviceOffline
    : !state.presenceKnown
    ? AppStrings.devicePresencePending
    : state.present
    ? AppStrings.devicePresent
    : AppStrings.deviceAwayStatus;

Future<String?> _deviceInput(
  BuildContext context,
  String title,
  String initial, {
  bool numeric = false,
}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextFormField(
        initialValue: initial,
        maxLength: 50,
        keyboardType: numeric ? TextInputType.number : null,
        onChanged: (input) => value = input,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            value.trim().isEmpty ? null : value.trim(),
          ),
          child: const Text(AppStrings.catalogSave),
        ),
      ],
    ),
  );
}

Future<bool> _confirm(BuildContext context, String label) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    ) ??
    false;

void _deviceError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is AppException ? error.message : AppStrings.deviceError,
        ),
      ),
    );
