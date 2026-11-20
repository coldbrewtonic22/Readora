import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_visuals.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';
import 'package:readora/features/stats/application/progress_demo.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';

import 'package:readora/core/widgets/reading_progress_widgets.dart';

class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({super.key, this.demo = false});
  final bool demo;
  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen> {
  ProgressDemoData? get _demo =>
      widget.demo ? ref.read(progressDemoProvider) : null;

  late DateTime _month = _demo?.now ?? ref.read(readingClockProvider)();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final demo = widget.demo ? ref.watch(progressDemoProvider) : null;
    if (widget.demo && demo == null) {
      return const Scaffold(
        body: Center(child: Text(AppStrings.profileDemoSeed)),
      );
    }
    final available = demo == null
        ? ref.watch(checkinsProvider)
        : AsyncData(demo.checkins);
    final today = demo?.now ?? ref.watch(readingClockProvider)();
    final active = demo?.active ?? ref.watch(activeSessionProvider).value;
    final sessions =
        demo?.sessions ??
        ref.watch(sessionHistoryProvider).value ??
        const <ReadingSession>[];
    final todayKey = sessionLocalDate(today);

    final yesterday = sessionLocalDate(
      DateTime(today.year, today.month, today.day - 1),
    );
    final first = DateTime(_month.year, _month.month);
    final start = DateTime(first.year, first.month, 2 - first.weekday);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: AppTokens.readingAppBarHeight,
        titleSpacing: 0,
        leading: BackButton(
          onPressed: () {
            if (widget.demo) {
              context.go('/settings/debug');
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          AppStrings.checkinTitle,
          style: theme.textTheme.titleLarge?.copyWith(
            fontSize: AppTokens.nfcTitleSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: available.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(checkinsProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (list) {
          final dates = {for (final record in list) record.date: record};
          final streak = computeStreak(
            list
                .where((record) => record.qualified)
                .map((record) => record.date)
                .toSet(),
            today,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space8,
              AppTokens.space16,
              AppTokens.space16,
            ),
            children: [
              ProgressPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Symbols.local_fire_department_rounded,
                          fill: 1,
                          color: AppTokens.lamp,
                        ),
                        const SizedBox(width: AppTokens.space8),
                        Text(
                          '${streak.current}',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(width: AppTokens.space8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(AppStrings.checkinStreak),
                              Text(
                                AppStrings.checkinLongest(streak.longest),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Text(
                      dates[todayKey]?.qualified == true
                          ? AppStrings.checkinDone
                          : AppStrings.checkinPending,
                    ),
                    if (active?.localDate == todayKey)
                      Text(
                        AppStrings.checkinActive,
                        style: theme.textTheme.bodySmall?.copyWith(
                          letterSpacing: 0,
                        ),
                      ),
                    const SizedBox(height: AppTokens.space12),
                    FilledButton.tonalIcon(
                      onPressed: () => _manual(todayKey),
                      icon: const Icon(Symbols.add_rounded),
                      label: const Text(AppStrings.checkinTitle),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              ProgressPanel(
                child: Column(
                  children: [
                    Row(
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: theme.colorScheme.onSurface,
                          ),
                          iconAlignment: IconAlignment.end,
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime(_month.year, _month.month),
                              firstDate: DateTime(2000),
                              lastDate: DateTime(today.year + 1, 12, 31),
                              helpText: AppStrings.checkinSelectMonth,
                            );
                            if (mounted && picked != null) {
                              setState(() => _month = picked);
                            }
                          },
                          icon: const Icon(
                            Symbols.expand_more_rounded,
                            size: AppTokens.space16,
                          ),
                          label: Text(
                            AppStrings.checkinMonth(_month.month, _month.year),
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        for (final weekday in AppStrings.checkinWeekdays)
                          Expanded(child: Center(child: Text(weekday))),
                      ],
                    ),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 7,
                      crossAxisSpacing: AppTokens.space4,
                      mainAxisSpacing: AppTokens.space4,
                      children: [
                        for (var i = 0; i < 42; i++)
                          Builder(
                            builder: (context) {
                              final date = DateTime(
                                start.year,
                                start.month,
                                start.day + i,
                              );
                              final key = sessionLocalDate(date);
                              final colors = theme.colorScheme;
                              return InkWell(
                                onTap: () => _day(
                                  date,
                                  dates[key],
                                  sessions
                                      .where(
                                        (row) =>
                                            !row.isActive &&
                                            row.localDate == key,
                                      )
                                      .toList(),
                                  canCheckin:
                                      key == todayKey || key == yesterday,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm,
                                ),
                                child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color:
                                        key != todayKey &&
                                            dates[key] == null &&
                                            date.month == _month.month
                                        ? Colors.transparent
                                        : progressHeatColor(
                                            theme,
                                            dates[key]?.minutes ?? 0,
                                          ),
                                    border: key == todayKey
                                        ? Border.all(
                                            color: colors.onSurface,
                                            width: 2,
                                          )
                                        : null,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusSm,
                                    ),
                                  ),
                                  child: Text(
                                    '${date.day}',
                                    style: TextStyle(
                                      color:
                                          checkinHeat(
                                                dates[key]?.minutes ?? 0,
                                              ) >=
                                              3
                                          ? AppTokens.ink
                                          : date.month == _month.month
                                          ? colors.onSurface
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _manual(String key) => showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    barrierColor: AppTokens.nfcScrim,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => _CheckinForm(
      date: key,
      demoBooks: _demo?.books,
      clock: _demo?.now ?? ref.read(readingClockProvider)(),
    ),
  );

  Future<void> _day(
    DateTime date,
    Checkin? record,
    List<ReadingSession> sessions, {
    required bool canCheckin,
  }) async {
    final books = {
      for (final book
          in _demo?.books ?? ref.read(booksStreamProvider).value ?? [])
        book.id: book,
    };
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      barrierColor: AppTokens.nfcScrim,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheet) {
        final theme = Theme.of(sheet);
        final locale = MaterialLocalizations.of(sheet);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space24,
              0,
              AppTokens.space24,
              AppTokens.space16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.checkinDayTitle(
                          date.weekday,
                          date.day,
                          date.month,
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      AppStrings.sessionMinuteCount(record?.minutes ?? 0),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space12),
                if (record?.qualified == true)
                  Row(
                    children: [
                      Icon(
                        Symbols.check_circle_rounded,
                        fill: 1,
                        color: theme.colorScheme.primary,
                        size: AppTokens.space16,
                      ),
                      const SizedBox(width: AppTokens.space8),
                      Expanded(
                        child: Text(
                          AppStrings.checkinDayTotals(
                            record!.autoReadSec ~/ 60,
                            record.autoListenSec ~/ 60,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                if (sessions.isEmpty) ...[
                  const SizedBox(height: AppTokens.space12),
                  const Text(AppStrings.checkinEmptyDay),
                ],
                for (final session in sessions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: switch (books[session.bookId]) {
                      final book? => BookCover(
                        book.draft,
                        width: AppTokens.space32,
                        height: AppTokens.space48,
                        readingLayout: true,
                      ),
                      null => Icon(
                        session.kind == SessionKind.listen
                            ? Symbols.headphones_rounded
                            : Symbols.menu_book_rounded,
                      ),
                    },
                    title: Text(
                      session.bookTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: bookTitleStyle(),
                    ),
                    subtitle: Text(
                      [
                        locale.formatTimeOfDay(
                          TimeOfDay.fromDateTime(session.startedAt.toLocal()),
                        ),
                        if (session.endedAt case final end?)
                          locale.formatTimeOfDay(
                            TimeOfDay.fromDateTime(end.toLocal()),
                          ),
                      ].join('–'),
                    ),
                    trailing: Text(
                      AppStrings.sessionMinuteCount(session.activeSec ~/ 60),
                    ),
                  ),
                const SizedBox(height: AppTokens.space12),
                Text(
                  record != null &&
                          (record.manualMinutes != 0 || record.manualPages != 0)
                      ? AppStrings.checkinManualSummary(
                          record.manualMinutes,
                          record.manualPages,
                        )
                      : AppStrings.checkinNoManual,
                  style: theme.textTheme.bodySmall,
                ),
                if (record?.note case final note?) Text(note),
                const SizedBox(height: AppTokens.space16),
                Wrap(
                  spacing: AppTokens.space12,
                  children: [
                    if (!widget.demo)
                      TextButton.icon(
                        onPressed: () => Navigator.pop(sheet, 'history'),
                        icon: const Icon(Symbols.history_rounded),
                        label: const Text(AppStrings.checkinHistory),
                      ),
                    if (canCheckin)
                      TextButton(
                        onPressed: () => Navigator.pop(sheet, 'manual'),
                        child: const Text(AppStrings.checkinTitle),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    if (action == 'manual') await _manual(sessionLocalDate(date));
    if (action == 'history' && mounted) {
      await context.push<void>('/read/history');
    }
  }
}

class _CheckinForm extends ConsumerStatefulWidget {
  const _CheckinForm({required this.date, required this.clock, this.demoBooks});
  final DateTime clock;
  final List<Book>? demoBooks;
  final String date;
  @override
  ConsumerState<_CheckinForm> createState() => _CheckinFormState();
}

class _CheckinFormState extends ConsumerState<_CheckinForm> {
  final _minutes = TextEditingController();
  final _pages = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _bookId;
  late String _date = widget.date;

  @override
  void dispose() {
    _minutes.dispose();
    _pages.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final minutes = _minutes.text.trim();
    final pages = _pages.text.trim();
    setState(() => _saving = true);
    try {
      final enteredMinutes = minutes.isEmpty ? 0 : int.tryParse(minutes) ?? -1;
      final enteredPages = pages.isEmpty ? 0 : int.tryParse(pages) ?? -1;
      if (widget.demoBooks != null) {
        ref
            .read(progressDemoProvider.notifier)
            .checkin(_date, enteredMinutes, enteredPages, _note.text);
      } else {
        await ref
            .read(checkinServiceProvider)
            .manualCheckin(
              date: _date,
              minutes: enteredMinutes,
              pages: enteredPages,
              note: _note.text,
              bookId: _bookId,
            );
      }
      if (mounted) Navigator.pop(context);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.checkinInvalid)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clock = widget.clock;
    final today = sessionLocalDate(clock);
    final yesterday = sessionLocalDate(
      DateTime(clock.year, clock.month, clock.day - 1),
    );
    final options =
        widget.demoBooks ?? ref.watch(booksStreamProvider).value ?? [];
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space24,
          0,
          AppTokens.space24,
          AppTokens.space12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.checkinManualTitle,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              ProgressSegments<String>(
                selected: _date,
                options: [
                  (today, AppStrings.checkinDayToday),
                  (yesterday, AppStrings.checkinDayYesterday),
                ],
                onSelected: (date) => setState(() => _date = date),
              ),
              const SizedBox(height: AppTokens.space16),
              Row(
                children: [
                  Expanded(
                    child: _manualField(
                      _minutes,
                      AppStrings.checkinShortMinutes,
                      AppStrings.checkinMinutesExample,
                      number: true,
                    ),
                  ),
                  const SizedBox(width: AppTokens.space12),
                  Expanded(
                    child: _manualField(
                      _pages,
                      AppStrings.catalogPages,
                      AppStrings.checkinOptional,
                      number: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                AppStrings.checkinManualHint,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                AppStrings.checkinBookOptional,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: AppTokens.space8),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: '',
                decoration: _manualDecoration(theme),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text(AppStrings.checkinChooseBook),
                  ),
                  for (final book in options)
                    DropdownMenuItem(
                      value: book.id,
                      child: Text(book.title, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => _bookId = value == '' ? null : value,
              ),
              const SizedBox(height: AppTokens.space16),
              _manualField(
                _note,
                AppStrings.checkinNoteOptional,
                AppStrings.checkinNoteHint,
              ),
              const SizedBox(height: AppTokens.space16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Symbols.check_rounded),
                label: const Text(AppStrings.checkinTitle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _manualField(
    TextEditingController controller,
    String label,
    String hint, {
    bool number = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: AppTokens.space8),
      TextField(
        controller: controller,
        enabled: !_saving,
        keyboardType: number ? TextInputType.number : TextInputType.multiline,
        minLines: number ? 1 : 3,
        maxLines: number ? 1 : 4,
        decoration: _manualDecoration(Theme.of(context), hint),
      ),
    ],
  );
}

InputDecoration _manualDecoration(ThemeData theme, [String? hint]) {
  final edges = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: theme.colorScheme.surfaceContainerHighest,
    border: edges,
    enabledBorder: edges,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppTokens.space16,
      vertical: AppTokens.space12,
    ),
  );
}
