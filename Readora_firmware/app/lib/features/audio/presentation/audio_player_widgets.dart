part of 'audio_screens.dart';

class AudioMiniBar extends ConsumerWidget {
  const AudioMiniBar({super.key, required this.book});
  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.watch(audioControllerProvider);
    final player = controller.player;
    final tracks = book.draft.audio?.tracks ?? const <AudioTrack>[];
    if (tracks.isEmpty) return const SizedBox.shrink();
    String location() => '/audio/play/${Uri.encodeComponent(book.id)}';
    return StreamBuilder<PlayerState>(
      stream: player.playerStateStream,
      builder: (context, state) => StreamBuilder<Duration>(
        stream: player.positionStream,
        builder: (context, progress) {
          final index = (player.currentIndex ?? 0).clamp(0, tracks.length - 1);
          final position = progress.data ?? player.position;
          final duration =
              player.duration ?? Duration(seconds: tracks[index].durationSec);
          final playing = state.data?.playing ?? player.playing;
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              0,
              AppTokens.space16,
              AppTokens.space8,
            ),
            child: Material(
              clipBehavior: Clip.antiAlias,
              elevation: 3,
              color: AppTokens.readingNight,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              child: InkWell(
                onTap: () => context.push(location()),
                child: SizedBox(
                  height: AppTokens.readingQuickSize,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          left: AppTokens.space12,
                          right: AppTokens.space4,
                        ),
                        child: Row(
                          children: [
                            BookCover(
                              book.draft,
                              width: 32,
                              height: 48,
                              readingLayout: true,
                            ),
                            const SizedBox(width: AppTokens.space12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    book.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: bookTitleStyle(size: 14)
                                        .copyWith(color: AppTokens.readingInk),
                                  ),
                                  Text(
                                    '${AppStrings.audioTrack} ${index + 1} · ${_stamp(position)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppTokens.readingMuted,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox.square(
                              dimension: AppTokens.tapTarget,
                              child: IconButton.filled(
                                onPressed: () async {
                                  try {
                                    await controller.toggle();
                                  } on Exception catch (error) {
                                    if (context.mounted) {
                                      _audioError(context, error);
                                    }
                                  }
                                },
                                tooltip: playing
                                    ? AppStrings.audioPause
                                    : AppStrings.audioPlay,
                                alignment: Alignment.center,
                                visualDensity: VisualDensity.compact,
                                style: IconButton.styleFrom(
                                  iconSize: AppTokens.space24,
                                  backgroundColor: AppTokens.lamp,
                                  foregroundColor: AppTokens.readingNight,
                                ),
                                icon: Icon(
                                  playing
                                      ? Symbols.pause_rounded
                                      : Symbols.play_arrow_rounded,
                                  fill: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (duration > Duration.zero)
                        LinearProgressIndicator(
                          minHeight: 2,
                          color: AppTokens.lamp,
                          backgroundColor: AppTokens.readingNightSurface,
                          value:
                              (position.inMilliseconds /
                                      duration.inMilliseconds)
                                  .clamp(0, 1),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AudioSegments extends StatelessWidget {
  const _AudioSegments({
    required this.labels,
    required this.index,
    required this.onSelected,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space4),
        child: Row(
          children: [
            for (final (position, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: position == index,
                  button: true,
                  child: Material(
                    shape: const StadiumBorder(),
                    color: position == index
                        ? theme.colorScheme.surface
                        : Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelected(position),
                      customBorder: const StadiumBorder(),
                      child: Center(
                        child: SizedBox(
                          height: AppTokens.space32,
                          child: Center(
                            child: Text(
                              label,
                              style: theme.textTheme.labelLarge,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LibrivoxResult extends StatelessWidget {
  const _LibrivoxResult({
    required this.draft,
    required this.inLibrary,
    required this.onTap,
  });
  final BookDraft draft;
  final bool inLibrary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
        child: Row(
          children: [
            BookCover(draft, width: 40, height: 60, bottomMonogram: true),
            const SizedBox(width: AppTokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    draft.title,
                    style: bookTitleStyle(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    draft.authors.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _catalogDetails(draft),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.space8),
            if (inLibrary)
              SizedBox(
                width: 72,
                child: Text(
                  AppStrings.audioInLibrary,
                  textAlign: TextAlign.right,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    letterSpacing: 0,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              IconButton.filledTonal(
                onPressed: onTap,
                tooltip: AppStrings.audioAdd,
                icon: const Icon(Symbols.add_rounded),
                style: IconButton.styleFrom(
                  fixedSize: const Size.square(AppTokens.tapTarget),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AudioAction extends StatelessWidget {
  const _AudioAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTokens.space8),
        child: Column(
          children: [
            Icon(icon, color: AppTokens.readingInk, size: AppTokens.space24),
            const SizedBox(height: AppTokens.space4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTokens.readingMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AudioSeekBar extends StatelessWidget {
  const _AudioSeekBar({
    required this.value,
    required this.maximum,
    required this.onChanged,
  });
  final double value, maximum;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            padding: EdgeInsets.zero,
            trackShape: const RoundedRectSliderTrackShape(),
            thumbShape: SliderComponentShape.noThumb,
            overlayShape: SliderComponentShape.noOverlay,
            activeTrackColor: AppTokens.lamp,
            inactiveTrackColor: AppTokens.readingNightSurface,
          ),
          child: Slider(max: maximum, value: value, onChanged: onChanged),
        ),
        Positioned(
          left: bounds.maxWidth * value / maximum - 10,
          child: IgnorePointer(
            child: SvgPicture.asset('assets/figma/audio-seek-thumb.svg'),
          ),
        ),
      ],
    ),
  );
}

class _ChapterSheet extends StatefulWidget {
  const _ChapterSheet({
    required this.controller,
    required this.tracks,
    required this.initialTimer,
    required this.onChapter,
    required this.onTimer,
  });
  final AudioController controller;
  final List<AudioTrack> tracks;
  final bool initialTimer;
  final ValueChanged<int> onChapter, onTimer;

  @override
  State<_ChapterSheet> createState() => _ChapterSheetState();
}

class _ChapterSheetState extends State<_ChapterSheet> {
  late int _tab = widget.initialTimer ? 1 : 0;
  static const _rowHeight = 56.0;
  final _timerTick = Stream.periodic(
    const Duration(seconds: 1),
    (tick) => tick,
  );
  late final _scroll = ScrollController(
    initialScrollOffset:
        (_selected - 2).clamp(0, widget.tracks.length - 1) * _rowHeight,
  );

  int get _selected => (widget.controller.player.currentIndex ?? 0).clamp(
    0,
    widget.tracks.length - 1,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = widget.controller;
    final tracks = widget.tracks;
    final selected = _selected;
    return FractionallySizedBox(
      heightFactor: .66,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: AppTokens.space12),
            Container(
              width: AppTokens.space32,
              height: AppTokens.space4,
              decoration: ShapeDecoration(
                color: theme.colorScheme.outlineVariant,
                shape: const StadiumBorder(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.space24,
                AppTokens.space12,
                AppTokens.space24,
                AppTokens.space8,
              ),
              child: _AudioSegments(
                labels: const [AppStrings.audioTrack, AppStrings.audioSleep],
                index: _tab,
                onSelected: (index) => setState(() => _tab = index),
              ),
            ),
            if (_tab == 0) ...[
              Container(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space24,
                  AppTokens.space4,
                  AppTokens.space24,
                  AppTokens.space12,
                ),
                child: Text(
                  AppStrings.audioChapterSummary(tracks.length, selected + 1),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  itemExtent: _rowHeight,
                  itemCount: tracks.length,
                  itemBuilder: (context, index) {
                    final isCurrent = index == selected;
                    return ListTile(
                      leading: SizedBox(
                        width: AppTokens.space24,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: isCurrent
                              ? const Icon(
                                  Symbols.graphic_eq_rounded,
                                  size: AppTokens.space16,
                                  color: AppTokens.nfcLampInk,
                                )
                              : controller.completed(index)
                              ? const Icon(
                                  Symbols.check_rounded,
                                  size: AppTokens.space16,
                                )
                              : Text(
                                  '${index + 1}',
                                  style: theme.textTheme.bodySmall,
                                ),
                        ),
                      ),
                      minLeadingWidth: AppTokens.space24,
                      title: Text(
                        tracks[index].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      selected: isCurrent,
                      selectedColor: AppTokens.nfcLampInk,
                      selectedTileColor: AppTokens.nfcLampSoft,
                      trailing: Text(
                        _stamp(Duration(seconds: tracks[index].durationSec)),
                      ),
                      onTap: () => widget.onChapter(index),
                    );
                  },
                ),
              ),
            ] else
              Expanded(
                child: StreamBuilder<int>(
                  stream: _timerTick,
                  builder: (context, _) {
                    final remaining = controller.sleepRemaining;
                    return ListView(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppTokens.space24,
                            AppTokens.space4,
                            AppTokens.space24,
                            AppTokens.space12,
                          ),
                          child: Text(
                            AppStrings.audioSleepAfter,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        for (final minutes in [0, 15, 30, 45, 60, -1])
                          ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.space24,
                            ),
                            minLeadingWidth: AppTokens.space24,
                            leading: Icon(
                              controller.sleepMinutes == minutes
                                  ? Symbols.radio_button_checked_rounded
                                  : Symbols.radio_button_unchecked_rounded,
                              color: controller.sleepMinutes == minutes
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            title: Text(switch (minutes) {
                              0 => AppStrings.audioOff,
                              -1 => AppStrings.audioEndChapter,
                              _ => AppStrings.sessionMinuteCount(minutes),
                            }),
                            trailing:
                                controller.sleepMinutes == minutes &&
                                    remaining != null &&
                                    remaining > Duration.zero
                                ? Text(
                                    AppStrings.audioSleepRemaining(
                                      minutes == -1
                                          ? _stamp(remaining)
                                          : AppStrings.sessionMinuteCount(
                                              (remaining.inSeconds / 60).ceil(),
                                            ),
                                    ),
                                  )
                                : null,
                            onTap: () => widget.onTimer(minutes),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppTokens.space24,
                            AppTokens.space12,
                            AppTokens.space24,
                            AppTokens.space12,
                          ),
                          child: Text(
                            AppStrings.audioSleepHint,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
