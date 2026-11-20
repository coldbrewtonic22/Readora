part of 'audio_screens.dart';

class DiscoverAudioScreen extends ConsumerStatefulWidget {
  const DiscoverAudioScreen({super.key});
  @override
  ConsumerState<DiscoverAudioScreen> createState() =>
      _DiscoverAudioScreenState();
}

class _DiscoverAudioScreenState extends ConsumerState<DiscoverAudioScreen> {
  bool _author = false;
  String _query = '';
  Timer? _debounce;
  Future<List<BookDraft>>? _suggestions;
  late Future<AsyncValue<List<BookDraft>>> _results;
  bool _adding = false;

  Future<AsyncValue<List<BookDraft>>> _request() => AsyncValue.guard(() {
    final client = ref.read(librivoxProvider);
    return _query.trim().isEmpty
        ? (_suggestions ??= client.suggestions())
        : client.search(_query, author: _author);
  });

  @override
  void initState() {
    super.initState();
    _results = _request();
  }

  void _search() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        final next = _request();
        setState(() {
          _results = next;
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _add(BookDraft draft) async {
    if (_adding) return;
    final audio = draft.audio!;
    final approved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTokens.space16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: BookCover(
                  draft,
                  width: 96,
                  height: 144,
                  readingLayout: true,
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(draft.title, style: Theme.of(context).textTheme.titleLarge),
              Text(draft.authors.join(', ')),
              Text(_catalogDetails(draft)),
              const SizedBox(height: AppTokens.space8),
              for (final track in audio.tracks.take(3))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Symbols.headphones_rounded),
                  title: Text(track.title),
                  trailing: Text(_stamp(Duration(seconds: track.durationSec))),
                ),
              const Row(
                children: [
                  Icon(Symbols.public_rounded, size: AppTokens.space16),
                  SizedBox(width: AppTokens.space8),
                  Expanded(child: Text(AppStrings.audioCredit)),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(AppStrings.audioAdd),
              ),
            ],
          ),
        ),
      ),
    );
    if (approved != true || !mounted || _adding) return;
    final latest = ref.read(booksStreamProvider).value ?? const <Book>[];
    if (latest.any(
      (book) => book.draft.audio?.librivoxId == audio.librivoxId,
    )) {
      _audioError(context, const AppException(AppStrings.audioInLibrary));
      return;
    }
    setState(() => _adding = true);
    try {
      final id = await ref
          .read(booksRepositoryProvider)
          .create(draft, status: BookStatus.reading);
      if (mounted) context.go('/books/${Uri.encodeComponent(id)}');
    } on Exception catch (error) {
      if (mounted) _audioError(context, error);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = (ref.watch(booksStreamProvider).value ?? const <Book>[])
        .map((book) => book.draft.audio?.librivoxId)
        .nonNulls
        .toSet();
    return Scaffold(
      appBar: _audioAppBar(context, AppStrings.audioTitle),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space16,
        ),
        children: [
          SizedBox(
            height: AppTokens.tapTarget,
            child: SearchBar(
              hintText: AppStrings.audioSearch,
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: AppTokens.space16),
              ),
              leading: const Icon(Symbols.search_rounded),
              onChanged: (value) {
                _query = value;
                _search();
              },
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          _AudioSegments(
            labels: const [AppStrings.audioByTitle, AppStrings.catalogAuthors],
            index: _author ? 1 : 0,
            onSelected: (value) {
              setState(() => _author = value == 1);
              _search();
            },
          ),
          const SizedBox(height: AppTokens.space12),
          FutureBuilder<AsyncValue<List<BookDraft>>>(
            future: _results,
            builder: (context, state) {
              if (state.connectionState == ConnectionState.waiting) {
                return const LinearProgressIndicator();
              }
              if (state.data?.hasError ?? false) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(AppStrings.audioNetworkError),
                    TextButton.icon(
                      onPressed: () {
                        _debounce?.cancel();
                        setState(() {
                          if (_query.trim().isEmpty) _suggestions = null;
                          _results = _request();
                        });
                      },
                      icon: const Icon(Symbols.refresh_rounded),
                      label: const Text(AppStrings.retry),
                    ),
                  ],
                );
              }
              final books = state.data?.value ?? const [];
              if (books.isEmpty) return const Text(AppStrings.entriesNoResults);
              return Column(
                children: [
                  if (_query.trim().isEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppTokens.space8,
                        ),
                        child: Text(
                          AppStrings.audioSuggestions,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  for (final draft in books)
                    _LibrivoxResult(
                      draft: draft,
                      inLibrary: existing.contains(draft.audio?.librivoxId),
                      onTap:
                          _adding || existing.contains(draft.audio?.librivoxId)
                          ? null
                          : () => _add(draft),
                    ),
                ],
              );
            },
          ),
          const Row(
            children: [
              Icon(Symbols.public_rounded, size: AppTokens.space16),
              SizedBox(width: AppTokens.space8),
              Expanded(child: Text(AppStrings.audioCredit)),
            ],
          ),
        ],
      ),
    );
  }
}

String _catalogDetails(BookDraft draft) {
  final tracks = draft.audio!.tracks;
  final duration = tracks.fold(0, (total, track) => total + track.durationSec);
  return [
    if (draft.language case final language? when language.isNotEmpty) language,
    if (duration >= 60) AppStrings.audioDuration(duration),
    AppStrings.audioCount(tracks.length),
  ].join(' · ');
}
