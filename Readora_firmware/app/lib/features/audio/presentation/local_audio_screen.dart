part of 'audio_screens.dart';

class LocalAudioScreen extends ConsumerStatefulWidget {
  const LocalAudioScreen({super.key, this.existingBookId});
  final String? existingBookId;

  @override
  ConsumerState<LocalAudioScreen> createState() => _LocalAudioScreenState();
}

class _LocalAudioScreenState extends ConsumerState<LocalAudioScreen> {
  late final _importer = ref.read(localAudioImporterProvider);
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _files = <({PlatformFile file, String name, int seconds})>[];
  final _genres = <String>{};
  int _step = 1;
  bool _busy = false, _picking = false;
  int _copied = 0;

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    super.dispose();
  }

  Future<void> _pick(Book? existing) async {
    if (_picking || _busy) return;
    setState(() => _picking = true);
    try {
      final chosen = await _importer.pick();
      if (chosen.isEmpty || !mounted) return;
      final tracks = existing?.draft.audio?.tracks;
      if ((tracks != null && chosen.length != tracks.length) ||
          chosen.length > 500) {
        throw const AppException(AppStrings.audioRelinkCount);
      }
      final files = <({PlatformFile file, String name, int seconds})>[];
      for (final file in chosen) {
        if (!mounted) return;
        files.add((
          file: file,
          name: file.name.replaceFirst(RegExp(r'\.[^.]+$'), ''),
          seconds: await _importer.duration(file),
        ));
      }
      if (!mounted) return;
      setState(() {
        _files
          ..clear()
          ..addAll(files);
        _step = 2;
      });
    } on Exception catch (error) {
      if (mounted) _audioError(context, error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _rename(int index) async {
    final row = _files[index];
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        var name = row.name;
        return AlertDialog(
          title: const Text(AppStrings.audioRenameTrack),
          content: TextFormField(
            initialValue: name,
            autofocus: true,
            onChanged: (value) => name = value,
            onFieldSubmitted: (value) => Navigator.pop(context, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(AppStrings.nfcCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, name),
              child: const Text(AppStrings.nfcSave),
            ),
          ],
        );
      },
    );
    if (!mounted || value == null || value.trim().isEmpty) return;
    setState(
      () => _files[index] = (
        file: row.file,
        name: value.trim(),
        seconds: row.seconds,
      ),
    );
  }

  Future<void> _save(Book? existing) async {
    if (_busy || _files.isEmpty) return;
    final owner = ref.read(activeAccountIdProvider);
    if (owner == null) return;
    final title = _title.text.trim();
    if (existing == null && title.isEmpty) {
      _audioError(context, const AppException(AppStrings.catalogInvalid));
      return;
    }
    final author = _author.text.trim();
    final genres = _genres.toList();
    setState(() {
      _busy = true;
      _copied = 0;
    });
    AudioBookData? copied;
    var saved = false;
    try {
      copied = await _importer.copy(
        _files.map((row) => row.file).toList(),
        existing?.draft.audio?.tracks.map((track) => track.title).toList() ??
            _files.map((row) => row.name).toList(),
        onProgress: (completed, _) {
          if (mounted) setState(() => _copied = completed);
        },
      );
      if (!mounted || ref.read(activeAccountIdProvider) != owner) return;
      if (existing != null) {
        await ref
            .read(audioProgressRepositoryProvider)
            .attachLocal(existing.id, copied);
        saved = true;
        if (mounted) context.pop(true);
      } else {
        final id = await ref
            .read(booksRepositoryProvider)
            .create(
              BookDraft(
                title: title,
                authors: [if (author.isNotEmpty) author],
                format: BookFormat.audio,
                audio: copied,
                genreIds: genres,
                source: BookSource.localAudio,
              ),
              status: BookStatus.reading,
            );
        saved = true;
        if (mounted) context.go('/books/${Uri.encodeComponent(id)}');
      }
    } on Exception catch (error) {
      if (mounted) _audioError(context, error);
    } finally {
      if (!saved && copied != null) unawaited(_importer.discard(copied));
      if (mounted) setState(() => _busy = false);
    }
  }

  void _exit() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/library');
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.existingBookId;
    final library = id != null ? ref.watch(booksStreamProvider) : null;
    final existing = library?.value?.where((book) => book.id == id).firstOrNull;
    final relinking = existing != null;
    if (id != null &&
        (existing == null || existing.draft.audio?.source != 'local')) {
      return Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _exit),
          title: const Text(AppStrings.audioRelink),
        ),
        body: Center(
          child: library!.isLoading
              ? const CircularProgressIndicator()
              : const Text(AppStrings.audioUnavailable),
        ),
      );
    }
    final genres = ref.watch(genresProvider).value;
    final options = genres == null || genres.isEmpty
        ? bookGenres
        : {
            for (final genre in genres)
              if (genre.active) genre.id: genre.name,
          };
    final colors = Theme.of(context).colorScheme;
    final totalBytes = _files.fold<int>(
      0,
      (sum, row) => sum + (row.file.lengthSync() ?? 0),
    );
    final duration = _files.fold<int>(0, (sum, row) => sum + row.seconds);
    final action = _step == 2
        ? relinking
              ? AppStrings.audioRelinkSave
              : AppStrings.audioImportNext
        : AppStrings.audioSaveLocal;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: AppTokens.readingAppBarHeight,
          titleSpacing: 0,
          titleTextStyle: _audioAppBarStyle(context),
          leading: BackButton(
            onPressed: _busy
                ? () {}
                : () {
                    if (_step > 1) {
                      setState(() => _step--);
                    } else {
                      _exit();
                    }
                  },
          ),
          title: Text(
            relinking ? AppStrings.audioRelink : AppStrings.audioLocal,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            AppTokens.space8,
            AppTokens.space16,
            AppTokens.space16,
          ),
          children: [
            if (!relinking)
              Row(
                children: [
                  for (var index = 1; index <= 3; index++) ...[
                    Container(
                      width: AppTokens.space24,
                      height: AppTokens.space4,
                      decoration: BoxDecoration(
                        color: index <= _step
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppTokens.space4),
                      ),
                    ),
                    const SizedBox(width: AppTokens.space8),
                  ],
                  Expanded(
                    child: Text(
                      AppStrings.audioImportStep(_step, switch (_step) {
                        1 => AppStrings.audioImportChoose,
                        2 => AppStrings.audioImportArrange,
                        _ => AppStrings.audioImportDetails,
                      }),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: AppTokens.space16),
            if (_step == 1) ...[
              Container(
                padding: const EdgeInsets.all(AppTokens.space24),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: colors.primaryContainer,
                      child: Icon(
                        Symbols.library_music_rounded,
                        size: 40,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space12),
                    Text(
                      existing?.title ?? AppStrings.audioChooseFiles,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppTokens.space8),
                    Text(
                      relinking
                          ? AppStrings.audioRelinkHint
                          : AppStrings.audioPickHint,
                      textAlign: TextAlign.center,
                    ),
                    if (existing != null)
                      Text(
                        AppStrings.audioCount(
                          existing.draft.audio!.tracks.length,
                        ),
                      ),
                    const SizedBox(height: AppTokens.space12),
                    FilledButton.icon(
                      icon: const Icon(Symbols.library_music_rounded),
                      label: const Text(AppStrings.audioImportChoose),
                      onPressed: _picking ? null : () => _pick(existing),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              const Row(
                children: [
                  Icon(Symbols.library_music_rounded, size: AppTokens.space16),
                  SizedBox(width: AppTokens.space8),
                  Text(AppStrings.audioLocalSource),
                ],
              ),
              const SizedBox(height: AppTokens.space16),
              const Text(AppStrings.audioLocalHint),
            ],
            if (_step == 2) ...[
              Text(
                [
                  AppStrings.audioImportSize(_files.length, totalBytes),
                  if (duration > 0) AppStrings.audioDuration(duration),
                  AppStrings.audioImportReorderHint,
                ].join(' · '),
              ),
              if (totalBytes > 500 * 1024 * 1024)
                const Text(AppStrings.audioLargeFile),
              const SizedBox(height: AppTokens.space16),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _files.length,
                buildDefaultDragHandles: false,
                onReorderItem: (oldIndex, newIndex) {
                  if (_busy) return;
                  setState(
                    () => _files.insert(newIndex, _files.removeAt(oldIndex)),
                  );
                },
                itemBuilder: (context, index) {
                  final row = _files[index];
                  return Column(
                    key: ObjectKey(row.file),
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: ReorderableDragStartListener(
                          enabled: !_busy,
                          index: index,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Symbols.drag_indicator_rounded),
                              Text('${index + 1}'),
                            ],
                          ),
                        ),
                        title: Text(
                          relinking
                              ? existing.draft.audio!.tracks[index].title
                              : row.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          row.file.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (row.seconds > 0)
                              Text(_stamp(Duration(seconds: row.seconds))),
                            if (!relinking)
                              IconButton(
                                icon: const Icon(Symbols.edit_rounded),
                                tooltip: AppStrings.audioRenameTrack,
                                onPressed: _busy ? null : () => _rename(index),
                              ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                  );
                },
              ),
            ],
            if (_step == 3) ...[
              TextField(
                controller: _title,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: AppStrings.catalogTitle,
                ),
              ),
              const SizedBox(height: AppTokens.space8),
              TextField(
                controller: _author,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: AppStrings.catalogAuthors,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              Wrap(
                spacing: AppTokens.space8,
                children: [
                  for (final option in options.entries)
                    FilterChip(
                      label: Text(option.value),
                      selected: _genres.contains(option.key),
                      onSelected: _busy
                          ? null
                          : (selected) => setState(() {
                              if (!selected) {
                                _genres.remove(option.key);
                              } else if (_genres.length < 20) {
                                _genres.add(option.key);
                              }
                            }),
                    ),
                ],
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: AppTokens.space16),
              LinearProgressIndicator(value: _copied / _files.length),
              Text(AppStrings.audioCopyProgress(_copied, _files.length)),
            ],
          ],
        ),
        bottomNavigationBar: _step == 1
            ? null
            : SafeArea(
                minimum: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space12,
                  AppTokens.space16,
                  AppTokens.space16,
                ),
                child: FilledButton.icon(
                  icon: const Icon(Symbols.chevron_right_rounded),
                  label: Text(action),
                  onPressed: _busy || _picking
                      ? null
                      : () {
                          if (_step == 2 && !relinking) {
                            setState(() => _step = 3);
                          } else {
                            unawaited(_save(existing));
                          }
                        },
                ),
              ),
      ),
    );
  }
}
