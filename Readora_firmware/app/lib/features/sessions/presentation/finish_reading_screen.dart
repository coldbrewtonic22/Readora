part of 'reading_screens.dart';

class FinishReadingScreen extends ConsumerStatefulWidget {
  const FinishReadingScreen({
    this.returnAfterSave = false,
    this.expectedSessionId,
    super.key,
  });
  final bool returnAfterSave;
  final String? expectedSessionId;

  @override
  ConsumerState<FinishReadingScreen> createState() =>
      _FinishReadingScreenState();
}

class _FinishReadingScreenState extends ConsumerState<FinishReadingScreen> {
  ReadingSession? _session;

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeSessionProvider).value;
    if (active?.kind == SessionKind.read &&
        (widget.expectedSessionId == null ||
            active?.id == widget.expectedSessionId)) {
      _session ??= active;
    }
    final session = _session;
    final books = ref.watch(booksStreamProvider).value ?? const <Book>[];
    return session != null
        ? _FinishReadingForm(
            key: ValueKey(session.id),
            session: session,
            book: _sessionBook(session, books),
            returnAfterSave: widget.returnAfterSave,
          )
        : Scaffold(
            appBar: _readingDetailsBar(
              context,
              AppStrings.sessionFinish,
              backTo: '/read',
            ),
            body: const Center(child: Text(AppStrings.sessionUnavailable)),
          );
  }
}

class _FinishReadingForm extends ConsumerStatefulWidget {
  const _FinishReadingForm({
    required this.session,
    required this.book,
    required this.returnAfterSave,
    super.key,
  });
  final ReadingSession session;
  final Book book;
  final bool returnAfterSave;

  @override
  ConsumerState<_FinishReadingForm> createState() => _FinishReadingFormState();
}

class _FinishReadingFormState extends ConsumerState<_FinishReadingForm> {
  final _form = GlobalKey<FormState>();
  late final _finishAt = ref.read(readingClockProvider)();
  final _reflection = TextEditingController();
  late final _page = TextEditingController(
    text: '${widget.session.startPage ?? 0}',
  );
  bool _saving = false;

  @override
  void dispose() {
    _page.dispose();
    _reflection.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    final session = widget.session;
    if (session.elapsedAt(_finishAt) < 60) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(AppStrings.sessionReadShort),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(AppStrings.sessionSave),
            ),
          ],
        ),
      );
      if (!mounted || confirm != true) return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(sessionsRepositoryProvider)
          .end(
            session.id,
            endPage: int.parse(_page.text.trim()),
            at: _finishAt,
            reflection: _reflection.text,
          );
      if (mounted) {
        if (widget.returnAfterSave) {
          context.pop(true);
        } else if (context.canPop()) {
          context.pushReplacement('/read/history');
        } else {
          context.go('/read/history');
        }
      }
    } on Exception catch (error) {
      if (mounted) _showSessionError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final initial = session.startPage ?? 0;
    final current = int.tryParse(_page.text.trim()) ?? initial;
    final limit = widget.book.draft.pageCount;
    final elapsed = session.elapsedAt(_finishAt);
    final paused = _finishAt.difference(session.startedAt).inSeconds - elapsed;
    final colors = Theme.of(context).colorScheme;
    final records = ref.watch(checkinsProvider).value ?? const <Checkin>[];
    final todayKey = sessionLocalDate(_finishAt);
    final today = records.where((row) => row.date == todayKey).firstOrNull;
    final goal =
        ref.watch(currentUserProvider).value?.settings.dailyGoalMinutes ?? 20;
    final countsForToday = session.localDate == todayKey;
    final qualifies =
        countsForToday &&
        (today?.qualified == true ||
            (today?.autoReadSec ?? 0) + (today?.autoListenSec ?? 0) + elapsed >=
                300);
    final streak = computeStreak({
      for (final day in records)
        if (day.qualified) day.date,
      if (qualifies) todayKey,
    }, _finishAt).current;
    final tagId = session.tagId;
    final label = tagId == null
        ? null
        : ref
                  .watch(ownedBookmarksProvider)
                  .value
                  ?.where((bookmark) => bookmark.id == tagId)
                  .firstOrNull
                  ?.label ??
              AppStrings.sessionNfcSource;
    final dateLabel = countsForToday
        ? AppStrings.readingToday
        : MaterialLocalizations.of(context)
              .formatCompactDate(session.startedAt);
    final showDate = [
      dateLabel,
      '${_time(context, session.startedAt)}–${_time(context, _finishAt)}',
      ?label,
    ].join(' · ');
    void changePage(int page) => setState(() => _page.text = '$page');
    return Scaffold(
      appBar: _readingDetailsBar(
        context,
        AppStrings.sessionFinish,
        backTo: '/read',
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            AppTokens.space8,
            AppTokens.space16,
            AppTokens.space16,
          ),
          children: [
            _SessionBook(
              book: widget.book,
              subtitle: showDate,
              showRibbon: tagId != null,
            ),
            const SizedBox(height: AppTokens.space20),
            Row(
              children: [
                Expanded(
                  child: _TimeCard(
                    seconds: elapsed,
                    label: AppStrings.sessionReadTime,
                    icon: Symbols.timer_rounded,
                  ),
                ),
                const SizedBox(width: AppTokens.space12),
                Expanded(
                  child: _TimeCard(
                    seconds: paused,
                    label:
                        session.pauses.any(
                          (pause) => pause.reason == PauseReason.away,
                        )
                        ? AppStrings.sessionBreakTime
                        : AppStrings.readingNoAway,
                    icon: Symbols.pause_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space20),
            const Text(AppStrings.sessionEndPage, style: _readingLabel),
            const SizedBox(height: AppTokens.space8),
            Row(
              children: [
                _PageAdjustButton(
                  icon: Symbols.remove_rounded,
                  onPressed: current > initial
                      ? () => changePage(current - 1)
                      : null,
                ),
                const SizedBox(width: AppTokens.space8),
                Expanded(
                  child: TextFormField(
                    controller: _page,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 19,
                      height: 26 / 19,
                      letterSpacing: 0,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: colors.surfaceContainerHighest,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        borderSide: BorderSide(color: colors.primary, width: 2),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      final next = int.tryParse(value?.trim() ?? '');
                      return next == null ||
                              next < initial ||
                              (limit != null && next > limit)
                          ? AppStrings.sessionInvalidPage
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: AppTokens.space8),
                _PageAdjustButton(
                  icon: Symbols.add_rounded,
                  onPressed: limit == null || current < limit
                      ? () => changePage(current + 1)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space8),
            if (current >= initial)
              _ReadingRangeText(
                AppStrings.sessionPageRange(initial, current),
                style: _readingBody.copyWith(color: colors.onSurfaceVariant),
              ),
            const SizedBox(height: AppTokens.space20),
            const Text(AppStrings.readingReflectionLabel, style: _readingLabel),
            const SizedBox(height: AppTokens.space8),
            TextField(
              controller: _reflection,
              minLines: 3,
              maxLines: 5,
              maxLength: 4000,
              style: const TextStyle(
                fontSize: 16,
                height: 22 / 16,
                letterSpacing: 0,
              ),
              decoration: InputDecoration(
                hintText: AppStrings.readingReflectionHint,
                constraints: const BoxConstraints(minHeight: 100),
                hintStyle: TextStyle(color: colors.onSurfaceVariant),
                filled: true,
                fillColor: colors.surfaceContainerHighest,
                contentPadding: const EdgeInsets.all(AppTokens.space16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
                counterText: '',
              ),
            ),
            if (qualifies) ...[
              const SizedBox(height: AppTokens.space20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                  vertical: AppTokens.space12,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.nfcLampSoft,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Symbols.local_fire_department_rounded,
                      color: AppTokens.readingAwayInk,
                      fill: 1,
                    ),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            today?.qualified == true
                                ? AppStrings.checkinDone
                                : AppStrings.readingCheckinTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 22 / 16,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w600,
                              color: AppTokens.readingAwayInk,
                            ),
                          ),
                          Text(
                            AppStrings.readingCheckinStreak(
                              (today?.minutes ?? 0) + elapsed ~/ 60,
                              goal,
                              streak,
                            ),
                            style: _readingBody.copyWith(
                              color: AppTokens.readingAwayInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space12,
              AppTokens.space16,
              AppTokens.space12,
            ),
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Symbols.check_rounded, size: 18),
              label: const Text(AppStrings.sessionSave),
              style: FilledButton.styleFrom(textStyle: _readingLabel),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageAdjustButton extends StatelessWidget {
  const _PageAdjustButton({required this.icon, required this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        minimumSize: const Size.square(AppTokens.tapTarget),
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.primary,
      ),
    );
  }
}
