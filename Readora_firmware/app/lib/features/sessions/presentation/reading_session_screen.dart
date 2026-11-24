part of 'reading_screens.dart';

class ReadingScreen extends ConsumerStatefulWidget {
  const ReadingScreen({
    this.book,
    this.tagId,
    this.autoConfirm = false,
    this.chooseBook = false,
    super.key,
  });
  final Book? book;
  final String? tagId;
  final bool autoConfirm, chooseBook;

  @override
  ConsumerState<ReadingScreen> createState() => _ReadingScreenState();
}

class _ReadingScreenState extends ConsumerState<ReadingScreen> {
  Timer? _clock;

  bool _saving = false;
  bool _autoPrompted = false, _pickedBook = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final session = ref.read(activeSessionProvider).value;
      if (!mounted || session == null) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } on Exception catch (error) {
      if (mounted) _showSessionError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _start(Book book) => _run(() async {
    final account = ref.read(activeAccountIdProvider);
    if (account == null) return;
    bool sameAccount() =>
        mounted && ref.read(activeAccountIdProvider) == account;
    final previous = ref.read(activeSessionProvider).value;
    if (previous != null) {
      if (previous.kind == SessionKind.read && previous.bookId == book.id) {
        setState(() => _pickedBook = true);
        return;
      }
      if (!await _confirmSessionAction(
        context,
        AppStrings.sessionSwitchTitle(previous.bookTitle),
        AppStrings.sessionFinish,
      )) {
        return;
      }
    }
    if (!mounted || !sameAccount()) return;
    final page = await showDialog<int>(
      context: context,
      builder: (_) => _StartPageDialog(book: book),
    );
    if (page == null || !mounted || !sameAccount()) return;
    final latest = ref.read(activeSessionProvider).value;
    if (latest != null && latest.id != previous?.id) {
      throw const AppException(AppStrings.sessionAlreadyActive);
    }
    final repo = ref.read(sessionsRepositoryProvider);
    if (latest?.kind == SessionKind.read) {
      final saved = await context.push<bool>(
        Uri(
          path: '/read/finish',
          queryParameters: {'switch': '1', 'session': latest!.id},
        ).toString(),
      );
      if (saved != true || !sameAccount()) return;
    } else if (latest != null) {
      await ref.read(audioControllerProvider).stop();
      if (!sameAccount()) return;
      await repo.end(latest.id);
      if (!sameAccount()) return;
    }
    final deviceList = devicesProvider(false);
    var devices = ref.read(deviceList).value;
    if (devices == null) {
      try {
        devices = await ref
            .read(deviceList.future)
            .timeout(const Duration(seconds: 2));
      } on Exception {
        devices = const [];
      }
      if (!sameAccount()) return;
    }
    final preference = ref
        .read(currentUserProvider)
        .value
        ?.settings
        .defaultDeviceId;
    final target =
        devices.where((item) => item.id == preference).firstOrNull ??
        devices.firstOrNull;
    await repo.startRead(
      book: book,
      startPage: page,
      trigger: widget.tagId == null
          ? SessionTrigger.manual
          : SessionTrigger.nfc,
      tagId: widget.tagId,
      deviceId: target?.id,
    );
    if (sameAccount()) setState(() => _pickedBook = true);
  });

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeSessionProvider);
    final library = ref.watch(booksStreamProvider).value ?? const <Book>[];
    final linkedDevices = ref.watch(devicesProvider(false)).value;
    final session = active.value;
    final selected = widget.book;
    final choosing =
        !_pickedBook &&
        (widget.chooseBook ||
            (selected != null && selected.id != session?.bookId));
    if (widget.autoConfirm &&
        !_autoPrompted &&
        selected != null &&
        active.hasValue &&
        (session?.kind != SessionKind.read || session?.bookId != selected.id)) {
      _autoPrompted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          unawaited(_start(selected));
        }
      });
    }
    if (session == null || session.kind != SessionKind.read || choosing) {
      return Scaffold(
        appBar: _readingDetailsBar(
          context,
          AppStrings.read,
          backTo: '/home',
          actions: [
            IconButton(
              tooltip: AppStrings.sessionHistory,
              onPressed: () => context.push('/read/history'),
              icon: const Icon(Symbols.history_rounded),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            Text(
              session == null
                  ? AppStrings.readDescription
                  : AppStrings.sessionAlreadyActive,
            ),
            if (active.hasError) const Text(AppStrings.sessionUnavailable),
            if (active.isLoading) const LinearProgressIndicator(),
            if (selected != null) ...[
              const SizedBox(height: AppTokens.space16),
              _SessionBook(book: selected),
              const SizedBox(height: AppTokens.space16),
              FilledButton(
                onPressed: _saving || active.isLoading
                    ? null
                    : () => _start(selected),
                child: const Text(AppStrings.nfcStartReading),
              ),
            ] else ...[
              const SizedBox(height: AppTokens.space16),
              if (library.any((book) => book.format != BookFormat.audio))
                const Text(AppStrings.sessionSelectBook),
              for (final book in library.where(
                (book) => book.format != BookFormat.audio,
              ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(book.title),
                  onTap: _saving || active.isLoading
                      ? null
                      : () => _start(book),
                  trailing: const Icon(Symbols.play_arrow_rounded),
                ),
              OutlinedButton(
                onPressed: () => context.go('/library'),
                child: const Text(AppStrings.openLibrary),
              ),
            ],
          ],
        ),
      );
    }

    final deviceId = session.deviceId;
    final live = deviceId == null
        ? null
        : ref.watch(deviceStateProvider(deviceId)).value;
    final device = linkedDevices
        ?.where((item) => item.id == deviceId)
        .firstOrNull;
    final now = ref.watch(readingClockProvider)();
    final seconds = session.elapsedAt(now);
    final goal =
        ref.watch(currentUserProvider).value?.settings.dailyGoalMinutes ?? 20;
    final today = ref
        .watch(checkinsProvider)
        .value
        ?.where((item) => item.date == sessionLocalDate(now))
        .firstOrNull;
    final minutes = (today?.minutes ?? 0) + seconds ~/ 60;
    final book = _sessionBook(session, library);
    final offline = deviceId != null && live?.online != true;
    final away =
        session.isPaused && session.pauses.last.reason == PauseReason.away;
    final status = offline
        ? (AppStrings.readingOffline, 'reading-dot-offline.svg')
        : live?.present == true
        ? (AppStrings.devicePresent, 'reading-dot-present.svg')
        : live?.presenceKnown == true
        ? (AppStrings.deviceAwayStatus, 'reading-dot-away.svg')
        : deviceId != null
        ? (AppStrings.devicePresencePending, 'reading-dot-offline.svg')
        : (AppStrings.sessionNoDevice, 'reading-dot-offline.svg');
    final ring = offline
        ? 'reading-ring-offline.svg'
        : session.isPaused
        ? 'reading-ring-away.svg'
        : 'reading-ring-active.svg';
    final note = offline
        ? (
            Symbols.cloud_off_rounded,
            AppStrings.readingOfflineTitle,
            AppStrings.readingOfflineHint,
          )
        : away
        ? (
            Symbols.person_off_rounded,
            AppStrings.readingAwayTitle,
            AppStrings.readingAwayHint,
          )
        : null;
    final routeContext = {'book': session.bookId};
    return Scaffold(
      backgroundColor: AppTokens.readingNight,
      appBar: AppBar(
        toolbarHeight: AppTokens.readingAppBarHeight,
        foregroundColor: AppTokens.readingInk,
        backgroundColor: AppTokens.readingNight,
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: AppStrings.sessionChooseAnother,
            icon: const Icon(Symbols.more_vert_rounded),
            onPressed: () => context.push('/read?choose=1'),
          ),
        ],
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
          icon: const Icon(Symbols.expand_more_rounded),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              device?.name ?? AppStrings.sessionWithoutDevice,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: AppTokens.nfcBodySize,
                height: 20 / 14,
                letterSpacing: 0,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: AppTokens.space4),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppTokens.readingNightSurface,
                borderRadius: BorderRadius.circular(AppTokens.radiusPill),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/figma/${status.$2}',
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      status.$1,
                      style: const TextStyle(
                        fontSize: AppTokens.space12,
                        height: 16 / 12,
                        letterSpacing: 0,
                        color: AppTokens.readingInk,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space12,
          AppTokens.space16,
          AppTokens.space16,
        ),
        children: [
          Center(
            child: SizedBox.square(
              dimension: AppTokens.readingRingSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (ring == 'reading-ring-active.svg')
                    ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                      child: SvgPicture.asset(
                        'assets/figma/$ring',
                        excludeFromSemantics: true,
                        colorFilter: const ColorFilter.matrix([
                          0,
                          0,
                          0,
                          0,
                          240,
                          0,
                          0,
                          0,
                          0,
                          169,
                          0,
                          0,
                          0,
                          0,
                          46,
                          1.35,
                          0,
                          0,
                          0,
                          -92,
                        ]),
                      ),
                    ),
                  SvgPicture.asset(
                    'assets/figma/$ring',
                    excludeFromSemantics: true,
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _timer(seconds),
                        style: TextStyle(
                          color: session.isPaused
                              ? AppTokens.readingClockPaused
                              : AppTokens.readingInk,
                          fontSize: AppTokens.readingClockSize,
                          fontWeight: FontWeight.w300,
                          height: 60 / 52,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        AppStrings.sessionToday(minutes, goal),
                        style: const TextStyle(
                          color: AppTokens.readingMuted,
                          fontSize: 14,
                          height: 20 / 14,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: AppTokens.space8),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space16,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: AppTokens.readingNightSurface,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(
                    note.$1,
                    color: away && !offline
                        ? AppTokens.lamp
                        : AppTokens.readingMuted,
                  ),
                  const SizedBox(width: AppTokens.space12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.$2,
                          style: const TextStyle(
                            color: AppTokens.readingInk,
                            fontSize: 16,
                            height: 22 / 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0,
                          ),
                        ),
                        Text(
                          note.$3,
                          style: const TextStyle(
                            color: AppTokens.readingMuted,
                            fontSize: 12,
                            height: 16 / 12,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space16),
          ] else
            const SizedBox(height: AppTokens.space24),
          Center(
            child: _SessionBook(
              book: book,
              subtitle: AppStrings.sessionBookStart(
                session.startPage ?? 0,
                _time(context, session.startedAt),
              ),
              showRibbon: session.tagId != null,
              dark: true,
            ),
          ),
          const SizedBox(height: AppTokens.space24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReadingQuickAction(
                icon: Symbols.document_scanner_rounded,
                label: AppStrings.ocrCapture,
                action: () => context.push(
                  Uri(
                    path: '/entry/capture',
                    queryParameters: routeContext,
                  ).toString(),
                ),
              ),
              _ReadingQuickAction(
                icon: Symbols.edit_note_rounded,
                label: AppStrings.entriesNote,
                action: () => context.push(
                  Uri(
                    path: '/entry/new',
                    queryParameters: {...routeContext, 'note': '1'},
                  ).toString(),
                ),
              ),
              _ReadingQuickAction(
                icon: Symbols.light_rounded,
                label: AppStrings.readingBrightness,
                action: deviceId == null || live?.online != true
                    ? null
                    : () => _adjustBrightness(deviceId, live!),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            AppTokens.space12,
            AppTokens.space16,
            AppTokens.space12,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTokens.readingInk,
                    side: const BorderSide(color: AppTokens.readingMuted),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space8,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Be Vietnam Pro',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                    ),
                  ),
                  onPressed: _saving
                      ? null
                      : () => _run(() {
                          final repo = ref.read(sessionsRepositoryProvider);
                          return session.isPaused
                              ? repo.resume(session.id)
                              : repo.pause(session.id, PauseReason.manual);
                        }),
                  icon: Icon(
                    session.isPaused
                        ? Symbols.play_arrow_rounded
                        : Symbols.pause_rounded,
                    size: 18,
                  ),
                  label: Text(
                    session.isPaused
                        ? AppStrings.sessionResume
                        : AppStrings.sessionBreakTime,
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.space12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTokens.lamp,
                    foregroundColor: AppTokens.readingNight,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space8,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Be Vietnam Pro',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                    ),
                  ),
                  onPressed: _saving
                      ? null
                      : () => context.push('/read/finish'),
                  icon: const Icon(Symbols.stop_rounded, size: 18),
                  label: const Text(AppStrings.readingEndAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _adjustBrightness(String id, DeviceState state) async {
    var brightness = brightnessToPercent(state.brightness ?? 180).toDouble();
    final value = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${AppStrings.readingBrightness} · ${brightness.round()}%',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Slider(
                  value: brightness,
                  max: 100,
                  onChanged: (value) => change(() => brightness = value),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, brightness.round()),
                  child: const Text(AppStrings.catalogSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || value == null) return;
    await _run(
      () => ref
          .read(mqttServiceProvider)
          .setLight(
            id,
            state.lightMode ?? LightMode.auto,
            brightness: percentToBrightness(value),
          ),
    );
  }
}

class _ReadingQuickAction extends StatelessWidget {
  const _ReadingQuickAction({
    required this.icon,
    required this.label,
    this.action,
  });
  final IconData icon;
  final String label;
  final VoidCallback? action;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filled(
          onPressed: action,
          tooltip: label,
          style: IconButton.styleFrom(
            backgroundColor: AppTokens.readingNightSurface,
            foregroundColor: AppTokens.readingInk,
            minimumSize: const Size.square(AppTokens.readingQuickSize),
            disabledBackgroundColor: AppTokens.readingNightSurface.withValues(
              alpha: .55,
            ),
            disabledForegroundColor: AppTokens.readingMuted.withValues(
              alpha: .55,
            ),
          ),
          icon: Icon(icon),
        ),
        const SizedBox(height: AppTokens.space8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppTokens.readingMuted.withValues(
              alpha: action == null ? .55 : 1,
            ),
            fontSize: 12,
            height: 16 / 12,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
          ),
        ),
      ],
    ),
  );
}

class _StartPageDialog extends StatefulWidget {
  const _StartPageDialog({required this.book});
  final Book book;

  @override
  State<_StartPageDialog> createState() => _StartPageDialogState();
}

class _StartPageDialogState extends State<_StartPageDialog> {
  final _form = GlobalKey<FormState>();
  late final _page = TextEditingController(text: '${widget.book.currentPage}');

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AppStrings.sessionStartPage),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _page,
        keyboardType: TextInputType.number,
        validator: (value) {
          final page = int.tryParse(value?.trim() ?? '');
          final limit = widget.book.draft.pageCount;
          return page == null || page < 0 || (limit != null && page > limit)
              ? AppStrings.sessionInvalidPage
              : null;
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, int.parse(_page.text.trim()));
          }
        },
        child: const Text(AppStrings.nfcStartReading),
      ),
    ],
  );
}
