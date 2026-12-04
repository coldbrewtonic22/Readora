import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../devices/data/devices_repository.dart';
import '../application/family_alarm_sync.dart';
import '../data/family_repository.dart';
import '../domain/family.dart';

Future<void> _act(
  BuildContext context,
  Future<void> Function() action, {
  String fallback = AppStrings.communityError,
}) async {
  try {
    await action();
  } on Exception catch (error) {
    if (context.mounted) {
      _snack(context, error is AppException ? error.message : fallback);
    }
  }
}

void _snack(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<String?> _prompt(BuildContext context, String title, String hint) =>
    showDialog<String>(
      context: context,
      builder: (context) => _PromptDialog(title: title, hint: hint),
    );

class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  Future<void> _invite(BuildContext context, FamilyRepository repo) async {
    final child = await _prompt(
      context,
      AppStrings.familyInvite,
      AppStrings.familyChildId,
    );
    if (child == null || !context.mounted) return;
    await _act(context, () async {
      final code = await repo.invite(child);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(AppStrings.familyInviteCode),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(code),
              const SizedBox(height: AppTokens.space8),
              const Text(AppStrings.familyInviteHint),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text(AppStrings.familyCopyInvite),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(AppStrings.v2Confirm),
            ),
          ],
        ),
      );
    }, fallback: AppStrings.familyInvalidInvite);
  }

  Future<void> _accept(BuildContext context, FamilyRepository repo) async {
    final code = await _prompt(
      context,
      AppStrings.familyAccept,
      AppStrings.familyInviteCode,
    );
    if (code == null || !context.mounted) return;
    await _act(
      context,
      () => repo.accept(code),
      fallback: AppStrings.familyInvalidInvite,
    );
  }

  Future<void> _unlink(
    BuildContext context,
    FamilyRepository repo,
    FamilyLink link,
  ) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.familyUnlinkConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppStrings.v2Cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppStrings.familyUnlink),
          ),
        ],
      ),
    );
    if (answer == true && context.mounted) {
      await _act(context, () => repo.unlink(link));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(familyRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.family)),
      body: repo == null
          ? const Center(child: Text(AppStrings.familySignIn))
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                Text(
                  AppStrings.familyChildren,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                ref
                    .watch(childLinksProvider)
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => const Text(AppStrings.communityError),
                      data: (children) => children.isEmpty
                          ? const Text(AppStrings.familyNone)
                          : Column(
                              children: [
                                for (final child in children)
                                  Card(
                                    child: Column(
                                      children: [
                                        ListTile(
                                          leading: const Icon(Symbols.person),
                                          title: Text(child.childName),
                                          subtitle: const Text(
                                            AppStrings.familyChild,
                                          ),
                                          trailing: IconButton(
                                            tooltip: AppStrings.familyUnlink,
                                            onPressed: () =>
                                                _unlink(context, repo, child),
                                            icon: const Icon(Symbols.link_off),
                                          ),
                                        ),
                                        Wrap(
                                          spacing: AppTokens.space8,
                                          children: [
                                            FilledButton.tonal(
                                              onPressed: () => context.push(
                                                '/family/report/${child.childId}',
                                              ),
                                              child: const Text(
                                                AppStrings.familyShowReport,
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: () => context.push(
                                                '/family/reminders/${child.childId}',
                                              ),
                                              child: const Text(
                                                AppStrings.familySchedule,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                const SizedBox(height: AppTokens.space24),
                Text(
                  AppStrings.familyChild,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                ref
                    .watch(parentLinkProvider)
                    .when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => const Text(AppStrings.communityError),
                      data: (link) => link == null
                          ? FilledButton.tonal(
                              onPressed: () => _accept(context, repo),
                              child: const Text(AppStrings.familyAccept),
                            )
                          : ListTile(
                              title: Text(link.parentName),
                              subtitle: const Text(AppStrings.familyParent),
                              trailing: IconButton(
                                icon: const Icon(Symbols.link_off),
                                tooltip: AppStrings.familyUnlink,
                                onPressed: () => _unlink(context, repo, link),
                              ),
                            ),
                    ),
                TextButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: repo.uid));
                    if (context.mounted) {
                      _snack(context, AppStrings.familyCopied);
                    }
                  },
                  child: const Text(AppStrings.familyCopyId),
                ),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Symbols.desk),
                        title: const Text(AppStrings.familyCorner),
                        onTap: () => context.push('/family/report/${repo.uid}'),
                      ),
                      ListTile(
                        leading: const Icon(Symbols.notifications),
                        title: const Text(AppStrings.familySchedule),
                        onTap: () =>
                            context.push('/family/reminders/${repo.uid}'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: repo == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(AppTokens.space16),
              child: FilledButton(
                onPressed: () => _invite(context, repo),
                child: const Text(AppStrings.familyInvite),
              ),
            ),
    );
  }
}

typedef _ReportKey = ({
  String child,
  DateTime date,
  FamilyReportPeriod period,
  int version,
});

final _reportProvider = FutureProvider.autoDispose
    .family<FamilyReport, _ReportKey>((ref, key) {
      final repository = ref.watch(familyRepositoryProvider);
      if (repository == null) throw const AppException(AppStrings.familySignIn);
      return repository.report(key.child, key.date, key.period);
    });

class FamilyReportScreen extends ConsumerStatefulWidget {
  const FamilyReportScreen({super.key, required this.child});
  final String child;

  @override
  ConsumerState<FamilyReportScreen> createState() => _FamilyReportScreenState();
}

class _FamilyReportScreenState extends ConsumerState<FamilyReportScreen> {
  DateTime _date = DateUtils.dateOnly(
    DateTime.now().toUtc().add(const Duration(hours: 7)),
  );
  FamilyReportPeriod _period = FamilyReportPeriod.day;
  int _version = 0;

  Future<void> _chooseDevice(FamilyRepository repository) async {
    final devices = ref.read(devicesProvider(false)).value ?? const [];
    if (devices.isEmpty) {
      _snack(context, AppStrings.familyNoCorner);
      await context.push('/devices');
      return;
    }
    final choice = await showDialog<({String id, String zone})>(
      context: context,
      builder: (context) => _DeviceDialog(devices: devices),
    );
    if (choice == null || !mounted) return;
    await _act(context, () async {
      await repository.assignCorner(choice.id, choice.zone);
      if (mounted) setState(() => _version++);
    }, fallback: AppStrings.familyGatewayError);
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (mounted && selected != null) setState(() => _date = selected);
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(familyRepositoryProvider);
    final own = repo?.uid == widget.child;
    final child = widget.child;
    final links = own ? null : ref.watch(childLinksProvider);
    final canSee =
        own ||
        links?.asData?.value.any((link) => link.childId == child) == true;
    final corner = canSee ? ref.watch(familyCornerProvider(child)) : null;
    final configured = corner?.asData?.value != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.familyCorner),
        actions: [
          if (own)
            IconButton(
              tooltip: AppStrings.familyAssign,
              onPressed: () => _chooseDevice(repo!),
              icon: const Icon(Symbols.add_link),
            ),
          if (canSee)
            IconButton(
              tooltip: AppStrings.retry,
              onPressed: () => setState(() => _version++),
              icon: const Icon(Symbols.refresh),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          if (repo == null)
            const Text(AppStrings.familySignIn)
          else if (!canSee)
            if (links?.isLoading == true)
              const LinearProgressIndicator()
            else
              const Text(AppStrings.communityDenied)
          else if (corner?.isLoading == true)
            const LinearProgressIndicator()
          else if (!configured) ...[
            const Text(AppStrings.familyNoCorner),
            if (own)
              FilledButton(
                onPressed: () => _chooseDevice(repo),
                child: const Text(AppStrings.familyAssign),
              ),
          ] else ...[
            SegmentedButton<FamilyReportPeriod>(
              segments: const [
                ButtonSegment(
                  value: FamilyReportPeriod.day,
                  label: Text(AppStrings.familyDay),
                ),
                ButtonSegment(
                  value: FamilyReportPeriod.month,
                  label: Text(AppStrings.familyMonth),
                ),
                ButtonSegment(
                  value: FamilyReportPeriod.quarter,
                  label: Text(AppStrings.familyQuarter),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (period) =>
                  setState(() => _period = period.single),
            ),
            TextButton.icon(
              onPressed: _chooseDate,
              icon: const Icon(Symbols.calendar_month),
              label: Text(
                AppStrings.familyDate(_date.day, _date.month, _date.year),
              ),
            ),
            ref
                .watch(
                  _reportProvider((
                    child: child,
                    date: _date,
                    period: _period,
                    version: _version,
                  )),
                )
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const Text(AppStrings.familyGatewayError),
                  data: (report) =>
                      _ReportDetails(report: report, period: _period),
                ),
          ],
        ],
      ),
    );
  }
}

class _ReportDetails extends StatelessWidget {
  const _ReportDetails({required this.report, required this.period});
  final FamilyReport report;
  final FamilyReportPeriod period;

  @override
  Widget build(BuildContext context) {
    final missing = report.days.any((day) => day['missing'] == true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: ListTile(
            title: const Text(AppStrings.familyStudyTime),
            subtitle: Text(
              '${AppStrings.familyVisits(report.count)} · ${report.timeZone}',
            ),
            trailing: Text(AppStrings.familyDuration(report.seconds)),
          ),
        ),
        if (report.present)
          const ListTile(
            leading: Icon(Symbols.sensors),
            title: Text(AppStrings.familyPresent),
          ),
        if (missing)
          const ListTile(
            leading: Icon(Symbols.warning),
            title: Text(AppStrings.familyMissingData),
          ),
        if (report.count == 0 &&
            report.seconds == 0 &&
            !report.present &&
            !missing)
          const Text(AppStrings.familyNoVisits),
        if (period == FamilyReportPeriod.day)
          for (final item in report.intervals)
            ListTile(
              leading: Icon(
                item['kind'] == 'missing' ? Symbols.warning : Symbols.schedule,
              ),
              title: Text(
                item['kind'] == 'missing'
                    ? AppStrings.familyMissingData
                    : AppStrings.familyVisit,
              ),
              subtitle: Text('${item['startTime']} – ${item['endTime']}'),
            )
        else
          for (final day in report.days.where(
            (day) => day['seconds'] != 0 || day['missing'] == true,
          ))
            ListTile(
              title: Text(day['date'] as String),
              subtitle: Text(
                day['missing'] == true
                    ? AppStrings.familyMissingData
                    : AppStrings.familyVisits(day['count'] as int),
              ),
              trailing: Text(AppStrings.familyDuration(day['seconds'] as int)),
            ),
      ],
    );
  }
}

class FamilyRemindersScreen extends ConsumerWidget {
  const FamilyRemindersScreen({super.key, required this.child});
  final String child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(familyRepositoryProvider);
    final own = repo?.uid == child;
    final parent = own ? ref.watch(parentLinkProvider).asData?.value : null;
    final children = own || repo == null ? null : ref.watch(childLinksProvider);
    final link = children?.asData?.value
        .where((link) => link.childId == child)
        .firstOrNull;
    final permissions = own ? ref.watch(familyAlarmPermissionsProvider) : null;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.familySchedule)),
      body: repo == null
          ? const Center(child: Text(AppStrings.familySignIn))
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                if (permissions != null &&
                    (!permissions.notifications || !permissions.exact)) ...[
                  Text(
                    permissions.notifications
                        ? AppStrings.familyInexact
                        : AppStrings.familyNeedsNotification,
                  ),
                  TextButton(
                    onPressed: () =>
                        _act(context, ref.read(familyAlarmsProvider).settings),
                    child: const Text(AppStrings.familyAlarmSettings),
                  ),
                ],
                if (own) ...[
                  _ReminderList(
                    title: AppStrings.familyPersonalSchedule,
                    keyFields: (child: child, author: repo.uid, link: null),
                    editable: true,
                  ),
                  if (parent != null)
                    _ReminderList(
                      title: AppStrings.familyAssignedSchedule,
                      keyFields: (
                        child: child,
                        author: parent.parentId,
                        link: parent.id,
                      ),
                      editable: false,
                    ),
                ] else if (link != null)
                  _ReminderList(
                    title: AppStrings.familyAssignedSchedule,
                    keyFields: (child: child, author: repo.uid, link: link.id),
                    editable: true,
                  )
                else if (children?.isLoading == true)
                  const LinearProgressIndicator()
                else
                  const Text(AppStrings.communityDenied),
              ],
            ),
    );
  }
}

class _ReminderList extends ConsumerWidget {
  const _ReminderList({
    required this.title,
    required this.keyFields,
    required this.editable,
  });
  final String title;
  final ReminderListKey keyFields;
  final bool editable;

  Future<void> _edit(
    BuildContext context,
    FamilyRepository repo, [
    FamilyReminder? old,
  ]) async {
    final saved = await showDialog<({TimeOfDay time, int days, String text})>(
      context: context,
      builder: (context) => _ReminderDialog(previous: old),
    );
    if (saved == null || !context.mounted) return;
    await _act(
      context,
      () => repo.saveReminder(
        keyFields,
        previous: old,
        hour: saved.time.hour,
        minute: saved.time.minute,
        days: saved.days,
        text: saved.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(familyRepositoryProvider)!;
    final rows = ref.watch(familyRemindersProvider(keyFields));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (editable)
          FilledButton.tonal(
            onPressed: () => _edit(context, repo),
            child: const Text(AppStrings.familyAddSchedule),
          ),
        rows.when(
          loading: () => const LinearProgressIndicator(),
          error: (_, _) => const Text(AppStrings.communityError),
          data: (rows) => rows.isEmpty
              ? const Text(AppStrings.familyEmptySchedule)
              : Column(
                  children: [
                    for (final row in rows)
                      Card(
                        child: ListTile(
                          title: Text(
                            '${TimeOfDay(hour: row.hour, minute: row.minute).format(context)} · ${row.text}',
                          ),
                          subtitle: Text(
                            [
                              for (var i = 0; i < 7; i++)
                                if (row.days & (1 << i) != 0)
                                  AppStrings.familyDays[i],
                              row.synced
                                  ? AppStrings.familySynced
                                  : AppStrings.familyPending,
                              if (row.exact == false) AppStrings.familyInexact,
                            ].join(' · '),
                          ),
                          onTap: editable
                              ? () => _edit(context, repo, row)
                              : null,
                          trailing: editable
                              ? IconButton(
                                  tooltip: AppStrings.familyDeleteSchedule,
                                  icon: const Icon(Symbols.delete),
                                  onPressed: () => _act(
                                    context,
                                    () => repo.deleteReminder(
                                      keyFields.child,
                                      row.id,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: AppTokens.space16),
      ],
    );
  }
}

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({this.previous});
  final FamilyReminder? previous;
  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late final _text = TextEditingController(text: widget.previous?.text);
  late int _days = widget.previous?.days ?? 31;
  late TimeOfDay _time = TimeOfDay(
    hour: widget.previous?.hour ?? 9,
    minute: widget.previous?.minute ?? 0,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AppStrings.familySchedule),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton(
            onPressed: () async {
              final time = await showTimePicker(
                context: context,
                initialTime: _time,
              );
              if (mounted && time != null) setState(() => _time = time);
            },
            child: Text(_time.format(context)),
          ),
          Wrap(
            spacing: AppTokens.space4,
            children: [
              for (var i = 0; i < 7; i++)
                FilterChip(
                  selected: _days & (1 << i) != 0,
                  label: Text(AppStrings.familyDays[i]),
                  onSelected: (_) => setState(() => _days ^= 1 << i),
                ),
            ],
          ),
          TextField(
            controller: _text,
            maxLength: 160,
            decoration: const InputDecoration(
              labelText: AppStrings.familyReminderText,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AppStrings.v2Cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (
          time: _time,
          days: _days,
          text: _text.text,
        )),
        child: const Text(AppStrings.v2Save),
      ),
    ],
  );
}

class _DeviceDialog extends StatefulWidget {
  const _DeviceDialog({required this.devices});
  final List<ReadingDevice> devices;
  @override
  State<_DeviceDialog> createState() => _DeviceDialogState();
}

class _DeviceDialogState extends State<_DeviceDialog> {
  late String _device = widget.devices.first.id;
  String _zone = 'Asia/Ho_Chi_Minh';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AppStrings.familyAssign),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _device,
          decoration: const InputDecoration(
            labelText: AppStrings.familyChooseDevice,
          ),
          items: [
            for (final device in widget.devices)
              DropdownMenuItem(value: device.id, child: Text(device.name)),
          ],
          onChanged: (id) => _device = id!,
        ),
        DropdownButtonFormField<String>(
          initialValue: _zone,
          decoration: const InputDecoration(
            labelText: AppStrings.familyTimeZone,
          ),
          items: [
            for (final zone in const [
              'Asia/Ho_Chi_Minh',
              'Asia/Bangkok',
              'UTC',
            ])
              DropdownMenuItem(value: zone, child: Text(zone)),
          ],
          onChanged: (zone) => _zone = zone!,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AppStrings.v2Cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (id: _device, zone: _zone)),
        child: const Text(AppStrings.v2Save),
      ),
    ],
  );
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({required this.title, required this.hint});
  final String title;
  final String hint;
  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _input,
      decoration: InputDecoration(labelText: widget.hint),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AppStrings.v2Cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _input.text),
        child: const Text(AppStrings.v2Confirm),
      ),
    ],
  );
}
