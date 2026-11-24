part of 'reading_screens.dart';

class SessionHistoryScreen extends ConsumerStatefulWidget {
  const SessionHistoryScreen({super.key});
  @override
  ConsumerState<SessionHistoryScreen> createState() =>
      _SessionHistoryScreenState();
}

class _SessionHistoryScreenState extends ConsumerState<SessionHistoryScreen> {
  SessionKind? _filter;
  bool _deleting = false;

  Future<void> _delete(ReadingSession session) async {
    if (_deleting) return;
    final account = ref.read(activeAccountIdProvider);
    if (account == null) return;
    setState(() => _deleting = true);
    try {
      final confirmed = await _confirmSessionAction(
        context,
        AppStrings.sessionConfirmDelete,
        AppStrings.sessionDelete,
        detail: AppStrings.sessionDeleteDetail,
      );
      if (!confirmed ||
          !mounted ||
          account != ref.read(activeAccountIdProvider)) {
        return;
      }
      await ref.read(sessionsRepositoryProvider).delete(session.id);
    } on Exception catch (error) {
      if (mounted) _showSessionError(context, error);
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _choose() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, label) in [
              AppStrings.readingHistoryAll,
              AppStrings.readingHistoryRead,
              AppStrings.readingHistoryListen,
            ].indexed)
              ListTile(
                title: Text(label),
                trailing: (_filter == null ? 0 : _filter!.index + 1) == index
                    ? const Icon(Symbols.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, index),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) {
      setState(
        () => _filter = choice == 0 ? null : SessionKind.values[choice - 1],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(booksStreamProvider).value ?? const <Book>[];
    final history = ref.watch(sessionHistoryProvider);
    final colors = Theme.of(context).colorScheme;
    final canGoBack = context.canPop();
    return PopScope(
      canPop: canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !canGoBack) context.go('/home');
      },
      child: Scaffold(
        appBar: _readingDetailsBar(
          context,
          AppStrings.sessionHistory,
          backTo: '/home',
          actions: [
            IconButton(
              tooltip: AppStrings.readingHistoryFilter,
              onPressed: _choose,
              icon: Icon(
                Symbols.filter_list_rounded,
                color: _filter == null ? null : colors.primary,
              ),
            ),
            const SizedBox(width: AppTokens.space4),
          ],
        ),
        body: history.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text(AppStrings.sessionUnavailable)),
          data: (sessions) {
            final today = ref.watch(readingClockProvider)();
            final byDay = <String, List<ReadingSession>>{};
            for (final session in sessions) {
              if (_filter == null || _filter == session.kind) {
                (byDay[session.localDate] ??= []).add(session);
              }
            }
            if (byDay.isEmpty) {
              return const Center(child: Text(AppStrings.sessionNoHistory));
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.space16,
                AppTokens.space20,
                AppTokens.space16,
                AppTokens.space16,
              ),
              children: [
                for (final day in byDay.entries) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _dayLabel(day.key, today),
                          style: _readingLabel.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        _durationLabel(
                          day.value.fold<int>(
                            0,
                            (seconds, row) => seconds + row.elapsedAt(today),
                          ),
                        ),
                        style: _readingLabel.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space12),
                  for (final session in day.value) ...[
                    _SessionHistoryRow(
                      session: session,
                      book: _sessionBook(session, books),
                      now: today,
                      onDelete: session.isActive || _deleting
                          ? null
                          : () => _delete(session),
                    ),
                    if (session != day.value.last)
                      const SizedBox(height: AppTokens.space8),
                  ],
                  const SizedBox(height: AppTokens.space20),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SessionHistoryRow extends StatelessWidget {
  const _SessionHistoryRow({
    required this.session,
    required this.book,
    required this.now,
    this.onDelete,
  });
  final ReadingSession session;
  final Book book;
  final DateTime now;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = session.isActive;
    final color = active ? AppTokens.readingAwayInk : colors.onSurface;
    final muted = active ? AppTokens.readingAwayInk : colors.onSurfaceVariant;
    final meta = session.kind == SessionKind.read
        ? (session.startPage == null
              ? null
              : (session.endPage == null
                    ? AppStrings.readingFromPage(session.startPage!)
                    : AppStrings.readingHeldPages(
                        session.startPage!,
                        session.endPage!,
                      )))
        : (session.startTrack == null
              ? null
              : (session.endTrack == null
                    ? '${AppStrings.audioTrack} ${session.startTrack! + 1}'
                    : '${AppStrings.audioTrack} ${session.startTrack! + 1} → ${AppStrings.audioTrack} ${session.endTrack! + 1}'));
    final trigger = switch (session.trigger) {
      SessionTrigger.manual => (
        Symbols.touch_app_rounded,
        AppStrings.sessionManualSource,
      ),
      SessionTrigger.nfc => (Symbols.nfc_rounded, AppStrings.sessionNfcSource),
      SessionTrigger.player => (
        Symbols.headphones_rounded,
        AppStrings.sessionPlayerSource,
      ),
    };
    final details = Row(
      children: [
        Stack(
          children: [
            BookCover(
              book.draft,
              width: AppTokens.nfcSmallCoverWidth,
              height: AppTokens.nfcSmallCoverHeight,
              readingLayout: true,
            ),
            if (session.kind == SessionKind.listen)
              Positioned(
                bottom: AppTokens.space4,
                right: AppTokens.space4,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: const BoxDecoration(
                    color: AppTokens.readingNight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.headphones_rounded,
                    color: AppTokens.lamp,
                    size: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: AppTokens.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                session.bookTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: bookTitleStyle().copyWith(
                  color: color,
                  height: 22 / 16,
                  letterSpacing: 0,
                ),
              ),
              Text(
                '${_time(context, session.startedAt)}${session.endedAt == null ? ' – ${AppStrings.readingHistoryRunning}' : '–${_time(context, session.endedAt!)}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _readingLabel.copyWith(color: muted),
              ),
              if (meta != null)
                _ReadingRangeText(
                  meta,
                  maxLines: 1,
                  style: _readingCaption.copyWith(color: muted),
                ),
            ],
          ),
        ),
        const SizedBox(width: AppTokens.space12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _durationLabel(session.elapsedAt(now)),
              style: TextStyle(
                color: color,
                fontSize: 16,
                height: 22 / 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 0,
              ),
            ),
            Row(
              children: [
                Icon(trigger.$1, size: 14, color: muted),
                const SizedBox(width: AppTokens.space4),
                Text(trigger.$2, style: _readingCaption.copyWith(color: muted)),
              ],
            ),
          ],
        ),
      ],
    );
    final row = Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space8).copyWith(
        left: active ? AppTokens.space8 : 0,
        right: active ? AppTokens.space8 : 0,
      ),
      decoration: active
          ? BoxDecoration(
              color: AppTokens.nfcLampSoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            )
          : null,
      child: details,
    );
    return onDelete == null
        ? row
        : InkWell(
            onLongPress: onDelete,
            onTap: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (context) => SafeArea(
                child: ListTile(
                  leading: const Icon(Symbols.delete_outline_rounded),
                  title: const Text(AppStrings.sessionDelete),
                  onTap: () {
                    Navigator.pop(context);
                    onDelete!();
                  },
                ),
              ),
            ),
            child: row,
          );
  }
}
