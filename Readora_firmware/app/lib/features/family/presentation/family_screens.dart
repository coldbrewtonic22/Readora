import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../devices/data/devices_repository.dart';
import '../../auth/application/auth_providers.dart';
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

class _FamilyLoading extends StatelessWidget {
  const _FamilyLoading([this.message = AppStrings.familySyncLoading]);

  final String message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(message, style: AppTokens.bodySmall),
      const SizedBox(height: AppTokens.space8),
      const LinearProgressIndicator(),
    ],
  );
}

class _FamilyLoadError extends StatelessWidget {
  const _FamilyLoadError({
    required this.onRetry,
    this.message = AppStrings.familySyncUnavailable,
  });

  final VoidCallback onRetry;
  final String message;

  @override
  Widget build(BuildContext context) => ReadoraPanel(
    children: [
      Text(message, style: AppTokens.bodySmall),
      const SizedBox(height: AppTokens.space8),
      OutlinedButton(onPressed: onRetry, child: const Text(AppStrings.retry)),
    ],
  );
}

Future<String?> _prompt(
  BuildContext context,
  String title,
  String hint,
  String help,
) => showDialog<String>(
  context: context,
  builder: (context) => _PromptDialog(title: title, hint: hint, help: help),
);

class FamilyScreen extends ConsumerWidget {
  const FamilyScreen({super.key});

  Future<void> _invite(BuildContext context, FamilyRepository repo) async {
    final child = await _prompt(
      context,
      AppStrings.familyInvite,
      AppStrings.familyChildId,
      AppStrings.familyAccountCodeHelp,
    );
    if (child == null || !context.mounted) return;
    await _act(context, () async {
      final code = await repo.invite(child);
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            appBar: AppBar(title: const Text(AppStrings.familyInvite)),
            body: ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                const Text(
                  AppStrings.familyInviteTitle,
                  style: AppTokens.screenTitle,
                ),
                const SizedBox(height: AppTokens.space16),
                ReadoraPanel(
                  children: [
                    SelectableText(
                      code,
                      textAlign: TextAlign.center,
                      style: AppTokens.screenTitle,
                    ),
                    const SizedBox(height: AppTokens.space8),
                    const Text(
                      AppStrings.familyInviteValidity,
                      textAlign: TextAlign.center,
                      style: AppTokens.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space16),
                const Text(AppStrings.familyInviteHint),
                const SizedBox(height: AppTokens.space16),
                TextButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      _snack(context, AppStrings.familyCopied);
                    }
                  },
                  child: const Text(AppStrings.familyCopyInvite),
                ),
              ],
            ),
            bottomNavigationBar: ReadoraFooter(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(AppStrings.familyContinueOnChild),
              ),
            ),
          ),
        ),
      );
    }, fallback: AppStrings.familyInviteFailed);
  }

  Future<void> _accept(BuildContext context, FamilyRepository repo) async {
    final code = await _prompt(
      context,
      AppStrings.familyAccept,
      AppStrings.familyInviteCode,
      AppStrings.familyInviteCodeHelp,
    );
    if (code == null || !context.mounted) return;
    await _act(context, () async {
      await repo.accept(code);
      if (context.mounted) _snack(context, AppStrings.familyLinked);
    }, fallback: AppStrings.familyInviteFailed);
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
    if (repo == null) {
      return Scaffold(
        appBar: AppBar(title: const Text(AppStrings.family)),
        body: const Center(child: Text(AppStrings.familySignIn)),
      );
    }
    final colors = Theme.of(context).colorScheme;
    final children = ref.watch(childLinksProvider);
    final parent = ref.watch(parentLinkProvider);
    final parentLink = parent.asData?.value;
    final childView =
        parentLink != null && children.asData?.value.isEmpty == true;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.family)),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          if (!childView) ...[
            Text(
              AppStrings.familyChildren,
              style: AppTokens.bodySmall.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            children.when(
              skipLoadingOnRefresh: false,
              loading: () => const _FamilyLoading(),
              error: (_, _) => _FamilyLoadError(
                onRetry: () => ref.invalidate(childLinksProvider),
              ),
              data: (links) => links.isEmpty
                  ? const Text(AppStrings.familyNone)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final link in links) ...[
                          ReadoraPanel(
                            children: [
                              _FamilyIdentity(
                                name: link.childName,
                                role: AppStrings.familyChild,
                                action: IconButton(
                                  tooltip: AppStrings.familyUnlink,
                                  onPressed: () => _unlink(context, repo, link),
                                  icon: const Icon(Symbols.link_off_rounded),
                                ),
                              ),
                              const SizedBox(height: AppTokens.space12),
                              FilledButton.tonal(
                                onPressed: () => context.push(
                                  '/family/report/${link.childId}',
                                ),
                                child: const Text(
                                  AppStrings.familyShowReport,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space16),
                          ReadoraPanel(
                            children: [
                              ReadoraPanelItem(
                                title: AppStrings.familySchedule,
                                description:
                                    AppStrings.familyScheduleDescription,
                                onTap: () => context.push(
                                  '/family/reminders/${link.childId}',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space16),
                        ],
                      ],
                    ),
            ),
          ],
          if (parent.isLoading || parent.hasError) ...[
            const SizedBox(height: AppTokens.space16),
            if (parent.hasError)
              _FamilyLoadError(
                onRetry: () => ref.invalidate(parentLinkProvider),
              )
            else
              const _FamilyLoading(),
          ],
          if (parentLink != null) ...[
            ReadoraPanel(
              children: [
                _FamilyIdentity(
                  name: parentLink.parentName,
                  role: AppStrings.familyParent,
                ),
                const SizedBox(height: AppTokens.space12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space8,
                        vertical: AppTokens.space4,
                      ),
                      child: Text(
                        AppStrings.familyLinked,
                        style: AppTokens.bodySmall.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space16),
          ] else ...[
            const SizedBox(height: AppTokens.space16),
            if (!parent.isLoading && !parent.hasError)
              TextButton(
                onPressed: () => _accept(context, repo),
                child: const Text(AppStrings.familyAccept),
              ),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: repo.uid));
                if (context.mounted) _snack(context, AppStrings.familyCopied);
              },
              child: const Text(
                AppStrings.familyCopyId,
                textAlign: TextAlign.center,
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space16),
          ReadoraPanel(
            children: [
              ReadoraPanelItem(
                title: AppStrings.familyCorner,
                description: AppStrings.familyCornerDescription,
                onTap: () => context.push('/family/report/${repo.uid}'),
              ),
              const Divider(height: AppTokens.space24),
              ReadoraPanelItem(
                title: AppStrings.familySchedule,
                description: AppStrings.familyChildScheduleDescription,
                onTap: () => context.push('/family/reminders/${repo.uid}'),
              ),
            ],
          ),
          if (parentLink != null) ...[
            const SizedBox(height: AppTokens.space16),
            TextButton(
              onPressed: () => _act(context, () async {
                await repo.checkSelfDeletionAllowed();
                if (context.mounted) {
                  _snack(context, AppStrings.familyDeletionUnavailable);
                }
              }, fallback: AppStrings.familyDeletionUnavailable),
              child: const Text(AppStrings.familyDeleteAccount),
            ),
            TextButton(
              onPressed: () => _unlink(context, repo, parentLink),
              child: const Text(AppStrings.familyUnlink),
            ),
          ],
        ],
      ),
      bottomNavigationBar: ReadoraFooter(
        child: FilledButton(
          onPressed: childView
              ? () => context.push('/family/report/${repo.uid}')
              : () => _invite(context, repo),
          child: Text(
            childView ? AppStrings.familyStudyTime : AppStrings.familyInvite,
          ),
        ),
      ),
    );
  }
}

class _FamilyIdentity extends StatelessWidget {
  const _FamilyIdentity({required this.name, required this.role, this.action});

  final String name;
  final String role;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return Row(
      children: [
        CircleAvatar(
          radius: AppTokens.space16,
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.primary,
          child: Text(initials, style: AppTokens.bodySmall),
        ),
        const SizedBox(width: AppTokens.space8),
        Expanded(
          child: ReadoraPanelItem(title: name, description: role),
        ),
        ?action,
      ],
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
    }, retry: (_, _) => null);

class FamilyReportScreen extends ConsumerStatefulWidget {
  const FamilyReportScreen({super.key, required this.child});
  final String child;

  @override
  ConsumerState<FamilyReportScreen> createState() => _FamilyReportScreenState();
}

class _FamilyReportScreenState extends ConsumerState<FamilyReportScreen> {
  static DateTime _today() =>
      DateUtils.dateOnly(DateTime.now().toUtc().add(const Duration(hours: 7)));
  late DateTime _date = _today();
  FamilyReportPeriod _period = FamilyReportPeriod.day;
  int _version = 0;
  bool _assigning = false;

  Future<void> _chooseDevice(FamilyRepository repository) async {
    if (_assigning) return;
    setState(() => _assigning = true);
    try {
      await _act(context, () async {
        final provider = devicesProvider(false);
        var devices = await ref
            .read(provider.future)
            .timeout(const Duration(seconds: 10));
        if (!mounted) return;
        if (devices.isEmpty) {
          await context.push('/devices');
          if (!mounted) return;
          ref.invalidate(provider);
          devices = await ref
              .read(provider.future)
              .timeout(const Duration(seconds: 10));
        }
        if (!mounted || devices.isEmpty) return;
        final choice = await showDialog<({String id, String zone})>(
          context: context,
          builder: (context) => _DeviceDialog(devices: devices),
        );
        if (choice == null || !mounted) return;
        await repository.assignCorner(choice.id, choice.zone);
        if (mounted) setState(() => _version++);
      }, fallback: AppStrings.familyGatewayError);
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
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
    if (own) ref.watch(devicesProvider(false));
    final child = widget.child;
    final links = own ? null : ref.watch(childLinksProvider);
    final canSee =
        own ||
        links?.asData?.value.any((link) => link.childId == child) == true;
    final corner = canSee ? ref.watch(familyCornerProvider(child)) : null;
    final configured = corner?.asData?.value != null;
    final name = own
        ? ref.watch(currentUserProvider).value?.displayName
        : links?.value
              ?.where((link) => link.childId == child)
              .firstOrNull
              ?.childName;
    final isToday = DateUtils.isSameDay(_date, _today());
    final dateHeading = switch (_period) {
      FamilyReportPeriod.day => AppStrings.familyDayHeading(
        _date.day,
        _date.month,
        today: isToday,
      ),
      FamilyReportPeriod.month => AppStrings.familyMonthHeading(
        _date.month,
        _date.year,
      ),
      FamilyReportPeriod.quarter => AppStrings.familyQuarterHeading(
        (_date.month - 1) ~/ 3 + 1,
        _date.year,
      ),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.familyCorner),
        actions: [
          if (own)
            IconButton(
              tooltip: AppStrings.familyAssign,
              onPressed: _assigning ? null : () => _chooseDevice(repo!),
              icon: const Icon(Symbols.add_link),
            ),
          if (repo != null)
            IconButton(
              tooltip: AppStrings.retry,
              onPressed: () {
                if (links?.hasError == true || links?.isLoading == true) {
                  ref.invalidate(childLinksProvider);
                } else if (canSee && !configured) {
                  ref.invalidate(familyCornerProvider(child));
                } else if (configured) {
                  setState(() => _version++);
                }
              },
              icon: const Icon(Symbols.refresh),
            ),
        ],
      ),
      bottomNavigationBar: !configured
          ? null
          : ReadoraFooter(
              child: _period == FamilyReportPeriod.day
                  ? Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () =>
                                context.push('/family/reminders/$child'),
                            child: const Text(
                              AppStrings.familySchedule,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.space8),
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: () => setState(
                              () => _date = DateTime(
                                _date.year,
                                _date.month,
                                _date.day - 1,
                              ),
                            ),
                            child: const Text(
                              AppStrings.familyPreviousDay,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    )
                  : FilledButton.tonal(
                      onPressed: () => setState(() {
                        _date = _today();
                        _period = _period == FamilyReportPeriod.quarter
                            ? FamilyReportPeriod.month
                            : FamilyReportPeriod.day;
                      }),
                      child: Text(
                        _period == FamilyReportPeriod.quarter
                            ? AppStrings.familyCurrentMonth
                            : AppStrings.familyTodayVisits,
                      ),
                    ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          if (repo == null)
            const Text(AppStrings.familySignIn)
          else if (!canSee)
            if (links?.hasError == true)
              _FamilyLoadError(
                onRetry: () => ref.invalidate(childLinksProvider),
              )
            else if (links?.isLoading == true)
              const _FamilyLoading()
            else
              const Text(AppStrings.communityDenied)
          else if (corner?.isLoading == true)
            const _FamilyLoading()
          else if (corner?.hasError == true)
            _FamilyLoadError(
              onRetry: () => ref.invalidate(familyCornerProvider(child)),
            )
          else if (!configured) ...[
            const Text(AppStrings.familyNoCorner),
            if (own)
              FilledButton(
                onPressed: _assigning ? null : () => _chooseDevice(repo),
                child: const Text(AppStrings.familyAssign),
              ),
          ] else ...[
            if (name != null && name.isNotEmpty) ...[
              _FamilyIdentity(name: name, role: AppStrings.familyCorner),
              const SizedBox(height: AppTokens.space12),
            ],
            ReadoraSegments<FamilyReportPeriod>(
              options: const {
                FamilyReportPeriod.day: AppStrings.familyDay,
                FamilyReportPeriod.month: AppStrings.familyMonth,
                FamilyReportPeriod.quarter: AppStrings.familyQuarter,
              },
              selected: _period,
              onSelected: (period) => setState(() => _period = period),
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
                  loading: () =>
                      const _FamilyLoading(AppStrings.familyReportLoading),
                  error: (_, _) => _FamilyLoadError(
                    message: AppStrings.familyGatewayError,
                    onRetry: () => setState(() => _version++),
                  ),
                  data: (report) => _ReportDetails(
                    report: report,
                    period: _period,
                    date: _date,
                    deviceId: corner!.requireValue!,
                    showPresence: isToday,
                    dateHeading: dateHeading,
                    onChooseDate: _chooseDate,
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class _ReportDetails extends StatelessWidget {
  const _ReportDetails({
    required this.report,
    required this.period,
    required this.date,
    required this.deviceId,
    required this.showPresence,
    required this.dateHeading,
    required this.onChooseDate,
  });
  final FamilyReport report;
  final FamilyReportPeriod period;
  final DateTime date;
  final String deviceId;
  final bool showPresence;
  final String dateHeading;
  final VoidCallback onChooseDate;

  String _time(Object? value) {
    final text = value is String ? value : '—';
    return text.length >= 5 ? text.substring(0, 5) : text;
  }

  void _openInterval(BuildContext context, Map<String, dynamic> item) {
    final start = _time(item['startTime']);
    final end = _time(item['endTime']);
    final seconds = (item['ends'] as int) - (item['starts'] as int);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text(AppStrings.familyIntervalDetails)),
          body: ListView(
            padding: const EdgeInsets.all(AppTokens.space16),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Chip(label: Text(AppStrings.familyIntervalRecorded)),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                AppStrings.familyDuration(seconds),
                style: AppTokens.screenTitle,
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                '${AppStrings.familyDate(date.day, date.month, date.year)} · ${report.timeZone}',
                style: AppTokens.bodySmall,
              ),
              const SizedBox(height: AppTokens.space16),
              ReadoraPanel(
                children: [
                  ReadoraPanelItem(
                    title: AppStrings.familyIntervalStart,
                    description: start,
                  ),
                  const Divider(height: AppTokens.space24),
                  ReadoraPanelItem(
                    title: AppStrings.familyIntervalEnd,
                    description: end,
                  ),
                  const Divider(height: AppTokens.space24),
                  ReadoraPanelItem(
                    title: AppStrings.deviceGeneric,
                    description: deviceId,
                  ),
                ],
              ),
            ],
          ),
          bottomNavigationBar: ReadoraFooter(
            child: FilledButton.tonal(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(AppStrings.familyBackToReport),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = report.days.any((day) => day['missing'] == true);
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppTokens.space8),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onChooseDate,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: colors.onSurface,
                  ),
                  child: Text(dateHeading, style: AppTokens.barTitle),
                ),
              ),
            ),
            if (showPresence && period == FamilyReportPeriod.day)
              Chip(
                side: BorderSide.none,
                backgroundColor: report.present
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                label: Text(
                  report.present
                      ? AppStrings.familyPresent
                      : missing
                      ? AppStrings.familyMissingData
                      : AppStrings.familyReportAway,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.space8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ReadoraPanel(
                  children: [
                    ReadoraPanelItem(
                      title: AppStrings.familyDuration(report.seconds),
                      description: AppStrings.familyStudyTime,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.space8),
              Expanded(
                child: ReadoraPanel(
                  children: [
                    ReadoraPanelItem(
                      title: AppStrings.familyVisits(report.count),
                      description: period == FamilyReportPeriod.day
                          ? AppStrings.familyVisitsStartedToday
                          : AppStrings.familyVisitsStarted,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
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
        if (period == FamilyReportPeriod.day &&
            report.intervals.isNotEmpty) ...[
          const Text(
            AppStrings.familyReportVisits,
            style: AppTokens.panelTitle,
          ),
          const SizedBox(height: AppTokens.space16),
          ReadoraPanel(
            children: [
              for (final (index, item) in report.intervals.indexed) ...[
                if (index > 0) const Divider(height: AppTokens.space24),
                Row(
                  children: [
                    Expanded(
                      child: ReadoraPanelItem(
                        title:
                            '${_time(item['startTime'])}–${_time(item['endTime'])}',
                        description: item['kind'] == 'missing'
                            ? AppStrings.familyMissingData
                            : AppStrings.familyVisitNumber(
                                report.intervals
                                    .take(index + 1)
                                    .where(
                                      (interval) => interval['kind'] == 'visit',
                                    )
                                    .length,
                              ),
                        onTap: item['kind'] == 'visit'
                            ? () => _openInterval(context, item)
                            : null,
                      ),
                    ),
                    if (item['kind'] == 'visit')
                      TextButton(
                        onPressed: () => _openInterval(context, item),
                        child: Text(
                          AppStrings.familyDuration(
                            (item['ends'] as int) - (item['starts'] as int),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ],
        if (period != FamilyReportPeriod.day && report.days.isNotEmpty)
          _FamilyPeriodChart(days: report.days, period: period),
      ],
    );
  }
}

class _FamilyPeriodChart extends StatelessWidget {
  const _FamilyPeriodChart({required this.days, required this.period});

  final List<Map<String, dynamic>> days;
  final FamilyReportPeriod period;

  @override
  Widget build(BuildContext context) {
    final byWeek = period == FamilyReportPeriod.month;
    final totals = <int, int>{};
    for (final day in days) {
      final date = DateTime.parse(day['date'] as String);
      final index = byWeek ? (date.day - 1) ~/ 7 + 1 : date.month;
      totals.update(
        index,
        (total) => total + (day['seconds'] as int),
        ifAbsent: () => day['seconds'] as int,
      );
    }
    final peak = totals.values.fold(
      0,
      (max, value) => value > max ? value : max,
    );
    final colors = Theme.of(context).colorScheme;
    return ReadoraPanel(
      children: [
        Text(
          byWeek
              ? AppStrings.familyReportByWeek
              : AppStrings.familyReportByMonth,
          style: AppTokens.panelTitle,
        ),
        const SizedBox(height: AppTokens.space16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final total in totals.entries)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      AppStrings.familyChartHours(
                        (total.value / 3600)
                            .toStringAsFixed(total.value % 3600 == 0 ? 0 : 1)
                            .replaceAll('.', ','),
                      ),
                      style: AppTokens.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppTokens.space4),
                    Container(
                      height: peak == 0
                          ? 0
                          : AppTokens.space48 * 1.5 * total.value / peak,
                      width: AppTokens.space24,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(AppTokens.space4),
                      ),
                    ),
                    Divider(
                      height: AppTokens.space12,
                      color: colors.outlineVariant,
                    ),
                    Text(
                      byWeek
                          ? AppStrings.familyWeekLabel(total.key)
                          : AppStrings.familyMonthLabel(total.key),
                      style: AppTokens.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
          ],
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
    final ReminderListKey? editableKey = repo != null && (own || link != null)
        ? (child: child, author: repo.uid, link: own ? null : link!.id)
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          own ? AppStrings.familyOwnSchedule : AppStrings.familyChildSchedule,
        ),
      ),
      bottomNavigationBar: editableKey == null || repo == null
          ? null
          : ReadoraFooter(
              child: FilledButton(
                onPressed: () => _ReminderList.edit(context, repo, editableKey),
                child: const Text(AppStrings.familyAddSchedule),
              ),
            ),
      body: repo == null
          ? const Center(child: Text(AppStrings.familySignIn))
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                if (link != null) ...[
                  _FamilyIdentity(
                    name: link.childName,
                    role: AppStrings.familyChild,
                  ),
                  const SizedBox(height: AppTokens.space16),
                ],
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
                    title: null,
                    keyFields: (child: child, author: repo.uid, link: link.id),
                    editable: true,
                  )
                else if (children?.hasError == true)
                  _FamilyLoadError(
                    onRetry: () => ref.invalidate(childLinksProvider),
                  )
                else if (children?.isLoading == true)
                  const _FamilyLoading()
                else
                  const Text(AppStrings.communityDenied),
                if (link != null)
                  const Text(
                    AppStrings.familyReminderSyncHint,
                    style: AppTokens.bodySmall,
                  ),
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
  final String? title;
  final ReminderListKey keyFields;
  final bool editable;

  static Future<void> edit(
    BuildContext context,
    FamilyRepository repo,
    ReminderListKey keyFields, [
    FamilyReminder? old,
  ]) async {
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<({TimeOfDay time, int days, String text})>(
        builder: (context) => _ReminderEditor(previous: old),
      ),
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
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final name?) ...[
          Text(name, style: AppTokens.panelTitle),
          const SizedBox(height: AppTokens.space12),
        ],
        rows.when(
          skipLoadingOnRefresh: false,
          loading: () => const _FamilyLoading(),
          error: (_, _) => _FamilyLoadError(
            onRetry: () => ref.invalidate(familyRemindersProvider(keyFields)),
          ),
          data: (rows) => rows.isEmpty
              ? const Text(AppStrings.familyEmptySchedule)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in rows)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppTokens.space16,
                        ),
                        child: ReadoraPanel(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: ReadoraPanelItem(
                                    title: row.text,
                                    description: [
                                      TimeOfDay(
                                        hour: row.hour,
                                        minute: row.minute,
                                      ).format(context),
                                      if (row.days == 127)
                                        AppStrings.familyEveryDay
                                      else
                                        for (var i = 0; i < 7; i++)
                                          if (row.days & (1 << i) != 0)
                                            AppStrings.familyDays[i],
                                    ].join(' · '),
                                    onTap: editable
                                        ? () => edit(
                                            context,
                                            repo,
                                            keyFields,
                                            row,
                                          )
                                        : null,
                                  ),
                                ),
                                if (editable)
                                  IconButton(
                                    tooltip: AppStrings.familyDeleteSchedule,
                                    icon: const Icon(Symbols.delete),
                                    onPressed: () => _act(
                                      context,
                                      () => repo.deleteReminder(
                                        keyFields.child,
                                        row.id,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Chip(
                                side: BorderSide.none,
                                backgroundColor: row.synced
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerHighest,
                                label: Text(
                                  row.synced
                                      ? AppStrings.familySynced
                                      : AppStrings.familyPending,
                                ),
                              ),
                            ),
                            if (row.exact == false)
                              Text(
                                AppStrings.familyInexact,
                                style: AppTokens.bodySmall,
                              ),
                          ],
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

class _ReminderEditor extends StatefulWidget {
  const _ReminderEditor({this.previous});
  final FamilyReminder? previous;
  @override
  State<_ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<_ReminderEditor> {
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
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.familySchedule)),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          const Text(
            AppStrings.familyReminderText,
            style: AppTokens.buttonLabel,
          ),
          const SizedBox(height: AppTokens.space8),
          TextField(
            controller: _text,
            maxLength: 160,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          const Text(
            AppStrings.familyReminderTime,
            style: AppTokens.buttonLabel,
          ),
          const SizedBox(height: AppTokens.space8),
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
          const SizedBox(height: AppTokens.space16),
          const Text(AppStrings.familyRepeats, style: AppTokens.panelTitle),
          const SizedBox(height: AppTokens.space8),
          Wrap(
            spacing: AppTokens.space8,
            children: [
              ChoiceChip(
                label: const Text(AppStrings.familyEveryDay),
                selected: _days == 127,
                onSelected: (_) => setState(() => _days = 127),
              ),
              ChoiceChip(
                label: const Text(AppStrings.familyWeekdays),
                selected: _days != 127,
                onSelected: (_) => setState(() => _days = 31),
              ),
            ],
          ),
          if (_days != 127)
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
        ],
      ),
      bottomNavigationBar: ReadoraFooter(
        child: FilledButton(
          onPressed: _days == 0 || _text.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, (
                  time: _time,
                  days: _days,
                  text: _text.text,
                )),
          child: const Text(AppStrings.familySaveSchedule),
        ),
      ),
    );
  }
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
  const _PromptDialog({
    required this.title,
    required this.hint,
    required this.help,
  });
  final String title;
  final String hint;
  final String help;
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
      decoration: InputDecoration(
        labelText: widget.hint,
        helperText: widget.help,
        helperMaxLines: 3,
      ),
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
