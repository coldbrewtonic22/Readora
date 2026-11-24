part of 'audio_screens.dart';

class AudioPlayerScreen extends ConsumerStatefulWidget {
  const AudioPlayerScreen({
    required this.bookId,
    this.track,
    this.positionSec,
    this.autoplay = false,
    super.key,
  });
  final String bookId;
  final int? track, positionSec;
  final bool autoplay;
  @override
  ConsumerState<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends ConsumerState<AudioPlayerScreen> {
  Future<AsyncValue<void>>? _open;
  String? _id;
  bool _playbackFailed = false, _starting = false, _hasTracks = false;
  StreamSubscription<PlayerException>? _playbackErrors;
  late final AudioController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ref.read(audioControllerProvider);
    _playbackErrors = _controller.player.errorStream.listen((_) {
      if (mounted) setState(() => _playbackFailed = true);
    });
  }

  @override
  void dispose() {
    unawaited(_playbackErrors?.cancel());
    super.dispose();
  }

  Future<AsyncValue<void>> _load(AudioController controller, Book book) =>
      AsyncValue.guard(() async {
        try {
          await controller.open(book);
        } on AppException catch (error) {
          if (error.message == AppStrings.audioNoContent && mounted) {
            _audioError(context, error);
          }
          rethrow;
        }
        final index = widget.track;
        final position = widget.positionSec;
        if (index != null &&
            position != null &&
            index >= 0 &&
            position >= 0 &&
            index < (book.draft.audio?.tracks.length ?? 0)) {
          await controller.seekTo(Duration(seconds: position), index: index);
          if (widget.autoplay) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && ModalRoute.of(context)?.isCurrent == true) {
                unawaited(
                  _act(() => _startPlayback(controller, ensurePlaying: true)),
                );
              }
            });
          }
        }
      });

  Future<void> _startPlayback(
    AudioController controller, {
    bool ensurePlaying = false,
  }) async {
    if (_starting ||
        (ensurePlaying &&
            controller.player.playing &&
            controller.player.processingState != ProcessingState.completed)) {
      return;
    }
    final owner = ref.read(activeAccountIdProvider);
    if (owner == null) return;
    _starting = true;
    try {
      final previous = ref.read(activeSessionProvider).value;
      if (previous?.kind == SessionKind.read) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text(AppStrings.audioFinishReadingFirst),
            content: Text(previous!.bookTitle),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text(AppStrings.nfcCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text(AppStrings.sessionFinish),
              ),
            ],
          ),
        );
        if (confirmed != true ||
            !mounted ||
            ref.read(activeAccountIdProvider) != owner) {
          return;
        }
        final saved = await context.push<bool>(
          Uri(
            path: '/read/finish',
            queryParameters: {'switch': '1', 'session': previous!.id},
          ).toString(),
        );
        if (saved != true ||
            !mounted ||
            ref.read(activeAccountIdProvider) != owner) {
          return;
        }
        await controller.playAfterReading(previous.id);
      } else {
        await controller.toggle();
      }
    } finally {
      _starting = false;
    }
  }

  Future<void> _relink(Book book) async {
    final saved = await context.push<bool>(
      Uri(path: '/audio/local', queryParameters: {'book': book.id}).toString(),
    );
    if (saved != true || !mounted) return;
    await _act(() async {
      final fresh = await ref.read(booksRepositoryProvider).getById(book.id);
      if (!mounted || fresh == null) return;
      setState(() => _open = _load(_controller, fresh));
    });
  }

  Future<void> _act(Future<void> Function() act) async {
    try {
      await act();
      if (mounted) setState(() {});
    } on Exception catch (error) {
      if (mounted) _audioError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(booksStreamProvider);
    final book = library.value
        ?.where((row) => row.id == widget.bookId)
        .firstOrNull;
    final controller = ref.watch(audioControllerProvider);
    final player = controller.player;
    final audio = book?.draft.audio;
    final hasTracks = audio?.tracks.isNotEmpty ?? false;
    if (book != null && (_id != book.id || _hasTracks != hasTracks)) {
      _id = book.id;
      _hasTracks = hasTracks;
      _playbackFailed = false;
      _open = _load(controller, book);
    }
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && controller.book != null) {
          unawaited(controller.flushPosition());
        }
      },
      child: Scaffold(
        backgroundColor: AppTokens.readingNight,
        appBar: AppBar(
          backgroundColor: AppTokens.readingNight,
          foregroundColor: AppTokens.readingInk,
          centerTitle: true,
          toolbarHeight: AppTokens.readingAppBarHeight,
          title: const Text(
            AppStrings.audioListening,
            style: TextStyle(color: AppTokens.readingMuted, fontSize: 14),
          ),
          leading: IconButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                if (controller.book != null) {
                  unawaited(controller.flushPosition());
                }
                context.go('/library');
              }
            },
            icon: const Icon(Symbols.expand_more_rounded),
          ),
          actions: [
            if (audio != null)
              PopupMenuButton<void>(
                icon: const Icon(Symbols.more_vert_rounded),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    onTap: () => _act(() async {
                      await controller.stop();
                      if (context.mounted) {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/library');
                        }
                      }
                    }),
                    child: const Text(AppStrings.audioStop),
                  ),
                ],
              ),
          ],
        ),
        body: FutureBuilder<AsyncValue<void>>(
          future: _open,
          builder: (context, snapshot) {
            if (library.isLoading ||
                snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppTokens.lamp),
              );
            }
            if (book == null ||
                audio == null ||
                audio.tracks.isEmpty ||
                (snapshot.data?.hasError ?? false)) {
              final error = snapshot.data?.error;
              final missing =
                  error is AppException &&
                  error.message == AppStrings.audioFileMissing;
              if (missing &&
                  book != null &&
                  audio != null &&
                  audio.tracks.isNotEmpty) {
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(AppTokens.space16),
                        children: [
                          const SizedBox(height: AppTokens.space8),
                          Center(
                            child: Opacity(
                              opacity: .45,
                              child: BookCover(
                                book.draft,
                                width: 120,
                                height: 180,
                                audioLayout: true,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTokens.space24),
                          Text(
                            book.title,
                            textAlign: TextAlign.center,
                            style: bookTitleStyle().copyWith(
                              color: AppTokens.readingInk,
                            ),
                          ),
                          Text(
                            audio
                                .tracks[audio.currentTrack.clamp(
                                  0,
                                  audio.tracks.length - 1,
                                )]
                                .title,
                            textAlign: TextAlign.center,
                          ).coloredText(),
                          const SizedBox(height: AppTokens.space32),
                          const Center(
                            child: CircleAvatar(
                              radius: 44,
                              backgroundColor: AppTokens.readingNightSurface,
                              child: Icon(
                                Symbols.library_music_rounded,
                                size: 40,
                                color: AppTokens.readingMuted,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppTokens.space12),
                          Text(
                            AppStrings.audioRelinkTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: AppTokens.readingInk),
                          ),
                          const SizedBox(height: AppTokens.space12),
                          const Text(
                            AppStrings.audioRelinkHint,
                            textAlign: TextAlign.center,
                          ).coloredText(),
                        ],
                      ),
                    ),
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(
                        AppTokens.space16,
                        0,
                        AppTokens.space16,
                        AppTokens.space16,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTokens.lamp,
                            foregroundColor: AppTokens.readingNight,
                          ),
                          onPressed: () => _relink(book),
                          icon: const Icon(Symbols.library_music_rounded),
                          label: const Text(AppStrings.audioRelink),
                        ),
                      ),
                    ),
                  ],
                );
              }
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppTokens.space24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        book != null && !hasTracks
                            ? AppStrings.audioNoContent
                            : AppStrings.audioUnavailable,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTokens.readingInk),
                      ),
                      const SizedBox(height: AppTokens.space12),
                      if (book != null && hasTracks)
                        OutlinedButton.icon(
                          onPressed: () {
                            final next = _load(controller, book);
                            setState(() {
                              _open = next;
                            });
                          },
                          icon: const Icon(Symbols.refresh_rounded),
                          label: const Text(AppStrings.retry),
                        ),
                    ],
                  ),
                ),
              );
            }
            return StreamBuilder<PlayerState>(
              stream: player.playerStateStream,
              builder: (context, playback) => StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (context, progress) {
                  final processing = playback.data?.processingState;
                  final buffering =
                      processing == ProcessingState.loading ||
                      processing == ProcessingState.buffering;
                  final playing =
                      (playback.data?.playing ?? player.playing) &&
                      processing != ProcessingState.completed;
                  final position = progress.data ?? player.position;
                  final index = (player.currentIndex ?? 0).clamp(
                    0,
                    audio.tracks.length - 1,
                  );
                  final track = audio.tracks[index];
                  final duration =
                      player.duration ?? Duration(seconds: track.durationSec);
                  final maximum = duration.inMilliseconds > 0
                      ? duration.inMilliseconds.toDouble()
                      : 1.0;
                  return ListView(
                    padding: const EdgeInsets.all(AppTokens.space16),
                    children: [
                      const SizedBox(height: AppTokens.space8),
                      Center(
                        child: BookCover(
                          book.draft,
                          width: 120,
                          height: 180,
                          audioLayout: true,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space24),
                      Text(
                        book.title,
                        textAlign: TextAlign.center,
                        style: bookTitleStyle().copyWith(
                          color: AppTokens.readingInk,
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (playing) ...[
                            const Icon(
                              Symbols.graphic_eq_rounded,
                              color: AppTokens.lamp,
                              size: AppTokens.space16,
                            ),
                            const SizedBox(width: AppTokens.space8),
                          ],
                          Flexible(
                            child: Text(
                              track.title,
                              textAlign: TextAlign.center,
                            ).coloredText(),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space24),
                      if (_playbackFailed)
                        Card(
                          color: AppTokens.nfcDangerSoft,
                          child: ListTile(
                            title: Text(
                              AppStrings.audioUnavailable,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: AppStrings.retry,
                              onPressed: () => _act(() async {
                                await controller.retry();
                                if (mounted) {
                                  setState(() => _playbackFailed = false);
                                }
                              }),
                              icon: const Icon(Symbols.refresh_rounded),
                            ),
                          ),
                        ),
                      const SizedBox(height: AppTokens.space24),
                      _AudioSeekBar(
                        maximum: maximum,
                        value: position.inMilliseconds.toDouble().clamp(
                          0,
                          maximum,
                        ),
                        onChanged: duration == Duration.zero
                            ? null
                            : (value) => _act(
                                () => controller.seekTo(
                                  Duration(milliseconds: value.round()),
                                ),
                              ),
                      ),
                      const SizedBox(height: AppTokens.space12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(_stamp(position)),
                          Text(_stamp(duration)),
                        ],
                      ).coloredText(),
                      const SizedBox(height: AppTokens.space32),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _playerIcon(
                            Symbols.skip_previous_rounded,
                            () => _act(() => controller.selectTrack(index - 1)),
                          ),
                          _playerIcon(
                            Symbols.replay_10_rounded,
                            () => _act(() => controller.seekBy(-10)),
                          ),
                          IconButton.filled(
                            iconSize: AppTokens.space32,
                            style: IconButton.styleFrom(
                              backgroundColor: AppTokens.lamp,
                              foregroundColor: AppTokens.readingNight,
                              minimumSize: const Size.square(72),
                            ),
                            tooltip: playing
                                ? AppStrings.audioPause
                                : AppStrings.audioPlay,
                            onPressed: buffering
                                ? null
                                : () => _act(() => _startPlayback(controller)),
                            icon: buffering
                                ? const SizedBox.square(
                                    dimension: AppTokens.space24,
                                    child: CircularProgressIndicator(
                                      color: AppTokens.lamp,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    playing
                                        ? Symbols.pause_rounded
                                        : Symbols.play_arrow_rounded,
                                    fill: 1,
                                  ),
                          ),
                          _playerIcon(
                            Symbols.forward_30_rounded,
                            () => _act(() => controller.seekBy(30)),
                          ),
                          _playerIcon(
                            Symbols.skip_next_rounded,
                            () => _act(() => controller.selectTrack(index + 1)),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space24),
                      const SizedBox(height: AppTokens.space12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _AudioAction(
                            icon: Symbols.speed_rounded,
                            label: '${player.speed}×',
                            onPressed: () => _speed(controller),
                          ),
                          _AudioAction(
                            icon: Symbols.bedtime_rounded,
                            label: AppStrings.audioSleep,
                            onPressed: () => _chapters(controller, sleep: true),
                          ),
                          _AudioAction(
                            icon: Symbols.queue_music_rounded,
                            label: AppStrings.audioTrack,
                            onPressed: () => _chapters(controller),
                          ),
                          _AudioAction(
                            icon: Symbols.bookmark_add_rounded,
                            label: AppStrings.audioBookmark,
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              showDragHandle: false,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .surface,
                              builder: (_) => EntryComposeScreen(
                                bookId: book.id,
                                audioRef: EntryAudioRef(
                                  index,
                                  track.title,
                                  position.inSeconds,
                                ),
                                inSheet: true,
                                onReplay: () => _act(() async {
                                  await controller.seekTo(
                                    Duration(
                                      seconds: (position.inSeconds - 10).clamp(
                                        0,
                                        position.inSeconds,
                                      ),
                                    ),
                                    index: index,
                                  );
                                  if (!player.playing) {
                                    await _startPlayback(controller);
                                  }
                                }),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _speed(AudioController controller) async {
    final speed = await showModalBottomSheet<double>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final value in [0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
              ListTile(
                title: Text('$value×'),
                trailing: Icon(
                  controller.player.speed == value
                      ? Symbols.radio_button_checked_rounded
                      : Symbols.radio_button_unchecked_rounded,
                ),
                selected: controller.player.speed == value,
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (speed != null && mounted) await _act(() => controller.setSpeed(speed));
  }

  Future<void> _chapters(
    AudioController controller, {
    bool sleep = false,
  }) async {
    final target = controller.book;
    final tracks = target?.draft.audio?.tracks;
    if (tracks == null || tracks.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      barrierColor: Colors.black.withValues(alpha: .32),
      builder: (context) => _ChapterSheet(
        controller: controller,
        tracks: tracks,
        initialTimer: sleep,
        onChapter: (index) {
          Navigator.pop(context);
          if (identical(target, controller.book)) {
            unawaited(_act(() => controller.selectTrack(index)));
          }
        },
        onTimer: (minutes) {
          if (identical(target, controller.book)) {
            controller.sleepAfter(
              minutes > 0 ? Duration(minutes: minutes) : null,
              chapter: minutes == -1,
            );
          }
          Navigator.pop(context);
        },
      ),
    );
  }

  Widget _playerIcon(IconData icon, VoidCallback onPressed) => IconButton(
    color: AppTokens.readingInk,
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

extension on Widget {
  Widget coloredText() => DefaultTextStyle.merge(
    style: const TextStyle(color: AppTokens.readingMuted),
    child: this,
  );
}

AppBar _audioAppBar(BuildContext context, String title) => AppBar(
  toolbarHeight: AppTokens.readingAppBarHeight,
  titleSpacing: 0,
  titleTextStyle: _audioAppBarStyle(context),
  title: Text(title),
);

TextStyle? _audioAppBarStyle(BuildContext context) =>
    Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontSize: 19, fontWeight: FontWeight.w600);

String _stamp(Duration duration) =>
    '${duration.inMinutes}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

void _audioError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is AppException ? error.message : AppStrings.audioUnavailable,
        ),
      ),
    );

Future<void> promptAudioCompletion(
  BuildContext context,
  Ref ref,
  Book book,
  String owner,
) async {
  final router = GoRouter.of(context);
  final current =
      ref
          .read(booksStreamProvider)
          .value
          ?.where((row) => row.id == book.id)
          .firstOrNull ??
      book;
  if (current.status == BookStatus.finished) return;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text(AppStrings.audioReachedEnd),
      content: const Text(AppStrings.audioFinishQuestion),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text(AppStrings.audioLater),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text(AppStrings.audioFinishConfirm),
        ),
      ],
    ),
  );
  if (confirmed != true ||
      !ref.mounted ||
      ref.read(activeAccountIdProvider) != owner) {
    return;
  }
  unawaited(router.push<void>('/books/${Uri.encodeComponent(book.id)}/finish'));
}
