part of 'entries_screens.dart';

String _type(EntryType type) =>
    type == EntryType.quote ? AppStrings.entriesQuote : AppStrings.entriesNote;

enum _SearchScope { all, quote, note, title, author }

class EntriesScreen extends ConsumerStatefulWidget {
  const EntriesScreen({this.search = false, super.key});
  final bool search;

  @override
  ConsumerState<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends ConsumerState<EntriesScreen> {
  _SearchScope _scope = _SearchScope.all;
  String? _bookId;
  BookFormat? _format;
  String? _genreId;
  DateTimeRange? _dates;
  bool _onlyFavorites = false;
  EntrySearchQuery _query = EntrySearchQuery('');
  final _search = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _runSearch(String value) {
    _changeQuery(value, immediate: true);
    unawaited(ref.read(recentSearchesProvider.notifier).record(value));
  }

  void _changeQuery(String value, {bool immediate = false}) {
    _debounce?.cancel();
    if (immediate || value.trim().isEmpty) {
      setState(() => _query = EntrySearchQuery(value));
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() => _query = EntrySearchQuery(value));
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final journal = ref.watch(entriesStreamProvider);
    final books = ref.watch(booksStreamProvider).value ?? const <Book>[];
    final lookup = {for (final book in books) book.id: book};
    final profile = ref.watch(currentUserProvider).value;
    final initials = profile?.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: widget.search ? 0 : 16,
        automaticallyImplyLeading: widget.search,
        title: widget.search
            ? Padding(
                padding: const EdgeInsets.only(right: 16),
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: AppStrings.entriesSearch,
                    prefixIcon: const Icon(Symbols.search_rounded),
                    suffixIcon: IconButton(
                      tooltip: AppStrings.entriesClearSearch,
                      icon: const Icon(Symbols.close_rounded, size: 18),
                      onPressed: () {
                        _search.clear();
                        _changeQuery('', immediate: true);
                      },
                    ),
                    filled: true,
                    fillColor: colors.surfaceContainerHighest,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppTokens.radiusPill),
                      ),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: _changeQuery,
                  onSubmitted: _runSearch,
                ),
              )
            : const Text(
                AppStrings.notebook,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
              ),
        actions: widget.search
            ? null
            : [
                IconButton(
                  tooltip: AppStrings.entriesSearch,
                  onPressed: () => context.push('/search'),
                  icon: const Icon(Symbols.search_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    tooltip: AppStrings.entriesProfile,
                    onPressed: () => context.push('/profile'),
                    icon: CircleAvatar(
                      radius: 16,
                      backgroundColor: colors.primaryContainer,
                      foregroundColor: colors.primary,
                      child: initials == null || initials.isEmpty
                          ? const Icon(Symbols.person_rounded, size: 16)
                          : Text(
                              initials,
                              style: _entryCaption(colors.primary),
                            ),
                    ),
                  ),
                ),
              ],
      ),
      body: journal.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(entriesStreamProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (all) => _results(context, all, books, lookup),
      ),
    );
  }

  Widget _results(
    BuildContext context,
    List<Entry> all,
    List<Book> books,
    Map<String, Book> lookup,
  ) {
    final colors = Theme.of(context).colorScheme;
    if (!widget.search && all.isEmpty) {
      return const _NotebookEmpty();
    }
    final query = _query;
    final scores = <String, int>{};
    final shown = all
        .where((entry) {
          if ((_bookId != null && entry.bookId != _bookId) ||
              (_onlyFavorites && !entry.favorite) ||
              (_format != null && entry.bookFormat != _format!.name) ||
              (_genreId != null &&
                  !(lookup[entry.bookId]?.draft.genreIds.contains(_genreId) ??
                      false))) {
            return false;
          }
          if (_dates case final dates?) {
            final created = DateUtils.dateOnly(entry.createdAt.toLocal());
            if (created.isBefore(dates.start) || created.isAfter(dates.end)) {
              return false;
            }
          }
          return switch (_scope) {
            _SearchScope.quote => entry.type == EntryType.quote,
            _SearchScope.note => entry.type == EntryType.note,
            _SearchScope.all => true,
            _ => false,
          };
        })
        .where((entry) {
          if (!widget.search) return true;
          final score = query.score(_entrySearchText(entry));
          if (score == null) return false;
          scores[entry.id] = score;
          return true;
        })
        .toList();
    if (widget.search) {
      shown.sort((a, b) {
        final score = scores[b.id]!.compareTo(scores[a.id]!);

        return score == 0 ? b.createdAt.compareTo(a.createdAt) : score;
      });
    }
    final matchingBooks = !widget.search
        ? const <Book>[]
        : books.where((book) {
            if ((_bookId != null && book.id != _bookId) ||
                (_format != null && book.format != _format) ||
                (_genreId != null && !book.draft.genreIds.contains(_genreId))) {
              return false;
            }
            if (_dates case final dates?) {
              final at = book.createdAt;
              if (at == null) return false;
              final created = DateUtils.dateOnly(at.toLocal());
              if (created.isBefore(dates.start) || created.isAfter(dates.end)) {
                return false;
              }
            }
            return switch (_scope) {
              _SearchScope.all =>
                query.score(
                      '${book.title} ${book.draft.originalTitle ?? ''} ${book.authors.join(' ')}',
                    ) !=
                    null,
              _SearchScope.title =>
                query.score(
                      '${book.title} ${book.draft.originalTitle ?? ''}',
                    ) !=
                    null,
              _SearchScope.author =>
                query.score(book.authors.join(' ')) != null,
              _ => false,
            };
          }).toList();
    final scopes = widget.search
        ? _SearchScope.values
        : const [_SearchScope.all, _SearchScope.quote, _SearchScope.note];
    final chips = [
      for (final scope in scopes)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: _EntryChip(
            label: switch (scope) {
              _SearchScope.all => AppStrings.adminUserAll,
              _SearchScope.quote => AppStrings.entriesQuote,
              _SearchScope.note => AppStrings.entriesNote,
              _SearchScope.title => AppStrings.entriesBookTitle,
              _SearchScope.author => AppStrings.entriesAuthor,
            },
            selected: scope == _scope,
            onTap: () => setState(() => _scope = scope),
          ),
        ),
    ];
    final count = shown.length + matchingBooks.length;
    final hasFilters =
        _bookId != null ||
        _format != null ||
        _genreId != null ||
        _dates != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: chips),
          ),
        ),
        if (widget.search && query.isEmpty)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                if (ref.watch(recentSearchesProvider).value case final recent?
                    when recent.isNotEmpty) ...[
                  Text(
                    AppStrings.entriesRecent,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final value in recent)
                    ListTile(
                      leading: const Icon(Symbols.history_rounded),
                      title: Text(value),
                      onTap: () {
                        _search.text = value;
                        _runSearch(value);
                      },
                    ),
                ],
              ],
            ),
          )
        else if (widget.search && count == 0 && !hasFilters)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(40, 96, 40, 24),
              children: [
                _EntryEmptyState(
                  icon: Symbols.search_off_rounded,
                  title: AppStrings.entriesNothingFound(query.source),
                  message: AppStrings.entriesSearchHint,
                ),
              ],
            ),
          )
        else
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.search
                            ? AppStrings.entriesResults(count)
                            : '${AppStrings.entriesCount(count)} · ${AppStrings.entriesNewest}',
                        style: _entryCaption(colors.onSurfaceVariant),
                      ),
                    ),
                    if (widget.search)
                      TextButton.icon(
                        onPressed: () => _filters(books),
                        icon: Icon(
                          hasFilters
                              ? Symbols.filter_alt_rounded
                              : Symbols.tune_rounded,
                          size: 18,
                        ),
                        label: const Text(AppStrings.entriesFilters),
                      )
                    else
                      PopupMenuButton<String>(
                        tooltip: AppStrings.entriesFilters,
                        constraints: const BoxConstraints(maxWidth: 280),
                        onSelected: (value) => setState(() {
                          if (value == _favoriteMenu) {
                            _onlyFavorites = !_onlyFavorites;
                          } else {
                            _bookId = value.isEmpty ? null : value;
                          }
                        }),
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: '',
                            child: Text(AppStrings.entriesAllBooks),
                          ),
                          for (final book in books)
                            PopupMenuItem(
                              value: book.id,
                              child: Text(book.title),
                            ),
                          CheckedPopupMenuItem(
                            value: _favoriteMenu,
                            checked: _onlyFavorites,
                            child: const Text(AppStrings.entriesFavorites),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem(
                            child: const Text(AppStrings.ocrCapture),
                            onTap: () => context.push('/entry/capture'),
                          ),
                          PopupMenuItem(
                            child: const Text(AppStrings.entriesNew),
                            onTap: () => context.push('/entry/new'),
                          ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Row(
                            children: [
                              if (_onlyFavorites)
                                const Icon(Symbols.star_rounded, size: 16),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 132,
                                ),
                                child: Text(
                                  lookup[_bookId]?.title ??
                                      AppStrings.entriesAllBooks,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Icon(
                                Symbols.keyboard_arrow_down_rounded,
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (count == 0)
                  _EntryEmptyState(
                    icon: widget.search
                        ? Symbols.search_off_rounded
                        : Symbols.edit_note_rounded,
                    title: widget.search
                        ? AppStrings.entriesNothingFound(query.source)
                        : AppStrings.entriesEmpty,
                    message: widget.search ? AppStrings.entriesSearchHint : '',
                  ),
                if (!widget.search)
                  for (final entry in shown)
                    _EntryCard(entry, date: ref.read(readingClockProvider)())
                else ...[
                  for (final type in EntryType.values)
                    if (shown.where((entry) => entry.type == type).toList()
                        case final group when group.isNotEmpty) ...[
                      _EntryGroup(_type(type), group.length),
                      for (final entry in group)
                        _EntryCard(
                          entry,
                          book: lookup[entry.bookId],
                          query: query,
                          rememberSearch: () => unawaited(
                            ref
                                .read(recentSearchesProvider.notifier)
                                .record(query.source),
                          ),
                        ),
                    ],
                  if (matchingBooks.isNotEmpty) ...[
                    _EntryGroup(AppStrings.entriesBook, matchingBooks.length),
                    for (final book in matchingBooks)
                      _EntryPanel(
                        onTap: () {
                          unawaited(
                            ref
                                .read(recentSearchesProvider.notifier)
                                .record(query.source),
                          );
                          _openBook(context, book.id);
                        },
                        child: Row(
                          children: [
                            BookCover(
                              book.draft,
                              width: 32,
                              height: 48,
                              readingLayout: true,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _highlighted(
                                    query,
                                    book.title,
                                    bookTitleStyle(size: 14),
                                  ),
                                  _highlighted(
                                    query,
                                    book.authors.join(', '),
                                    _entryCaption(colors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (count > 0 &&
                      _scope == _SearchScope.all &&
                      matchingBooks.isEmpty &&
                      shown.every((entry) => entry.type == EntryType.quote))
                    Text(
                      AppStrings.entriesOtherNoMatches,
                      style: _entryCaption(colors.onSurfaceVariant),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _filters(List<Book> books) async {
    final genreChanges = ref.read(genresProvider).value;
    final genreNames = genreChanges == null || genreChanges.isEmpty
        ? bookGenres
        : {
            for (final genre in genreChanges)
              if (genre.active) genre.id: genre.name,
          };
    final result =
        await showModalBottomSheet<
          (String?, BookFormat?, String?, DateTimeRange?)
        >(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (sheetContext) {
            var book = _bookId;

            var format = _format;
            var genre = _genreId;
            var dates = _dates;
            return StatefulBuilder(
              builder: (context, update) {
                return SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          AppStrings.entriesFilters,
                          style: _entryHeading,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          initialValue: books.any((item) => item.id == book)
                              ? book
                              : '',
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: AppStrings.entriesBook,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text(AppStrings.entriesAllBooks),
                            ),
                            for (final item in books)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              update(() => book = value == '' ? null : value),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: format?.name ?? '',
                          decoration: const InputDecoration(
                            labelText: AppStrings.entriesFormat,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text(AppStrings.adminUserAll),
                            ),
                            for (final item in BookFormat.values)
                              DropdownMenuItem(
                                value: item.name,
                                child: Text(formatLabel(item)),
                              ),
                          ],
                          onChanged: (value) => update(
                            () => format = BookFormat.values
                                .where((item) => item.name == value)
                                .firstOrNull,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: genreNames.containsKey(genre)
                              ? genre
                              : '',
                          decoration: const InputDecoration(
                            labelText: AppStrings.entriesGenre,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text(AppStrings.adminUserAll),
                            ),
                            for (final item in genreNames.entries)
                              DropdownMenuItem(
                                value: item.key,
                                child: Text(item.value),
                              ),
                          ],
                          onChanged: (value) =>
                              update(() => genre = value == '' ? null : value),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          icon: const Icon(Symbols.calendar_month_rounded),
                          label: Text(
                            dates == null
                                ? AppStrings.entriesDateRange
                                : '${_entryDate(dates!.start)} – ${_entryDate(dates!.end)}',
                          ),
                          onPressed: () async {
                            final picked = await showDateRangePicker(
                              context: context,
                              initialDateRange: dates,
                              firstDate: DateTime(1900),
                              lastDate: DateTime.now(),
                            );
                            if (context.mounted && picked != null) {
                              update(() => dates = picked);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => Navigator.pop(sheetContext, (
                            book,
                            format,
                            genre,
                            dates,
                          )),
                          child: const Text(AppStrings.entriesApplyFilters),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(sheetContext, (
                            null,
                            null,
                            null,
                            null,
                          )),
                          child: const Text(AppStrings.entriesClearFilters),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
    if (!mounted || result == null) return;
    final (book, format, genre, dates) = result;
    setState(() {
      _bookId = book;
      _format = format;
      _genreId = genre;
      _dates = dates;
    });
  }
}

const _favoriteMenu = ':favorites';

class _EntryChip extends StatelessWidget {
  const _EntryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = selected ? colors.primary : colors.onSurface;
    return Semantics(
      selected: selected,
      child: Material(
        shape: const StadiumBorder(),
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: EdgeInsets.only(left: selected ? 12 : 16, right: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Symbols.check_rounded, size: 14, color: ink),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      color: ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EntryGroup extends StatelessWidget {
  const _EntryGroup(this.title, this.count);
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text('$title · $count', style: _entryHeading),
  );
}

class _NotebookEmpty extends StatelessWidget {
  const _NotebookEmpty();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(40, 124, 40, 24),
    children: [
      const _EntryEmptyState(
        icon: Symbols.auto_stories_rounded,
        title: AppStrings.entriesNotebookEmpty,
        message: AppStrings.entriesNotebookEmptyHint,
      ),
      const SizedBox(height: 12),
      Center(
        child: FilledButton.tonalIcon(
          onPressed: () => context.push('/entry/capture'),
          icon: const Icon(Symbols.photo_camera_rounded, size: 18),
          label: const Text(AppStrings.ocrCapture),
        ),
      ),
      const SizedBox(height: 36),
      Center(
        child: TextButton.icon(
          onPressed: () => context.push('/entry/new'),
          icon: const Icon(Symbols.edit_rounded, size: 18),
          label: const Text(AppStrings.ocrManual),
        ),
      ),
    ],
  );
}

class _EntryEmptyState extends StatelessWidget {
  const _EntryEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });
  final IconData icon;
  final String title, message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.primary,
          child: Icon(icon, size: 48),
        ),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: _entryHeading),
        if (message.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 20 / 14,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard(
    this.entry, {
    this.book,
    this.query,
    this.date,
    this.rememberSearch,
  });
  final VoidCallback? rememberSearch;
  final Entry entry;
  final Book? book;
  final EntrySearchQuery? query;
  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final quote = entry.type == EntryType.quote;
    final mark = entry.draft.audioRef;
    final quickMark = mark != null && entry.content.trim().isEmpty;
    final search = query;
    final contentStyle = quote && !quickMark
        ? AppTokens.quoteItalic
        : const TextStyle(fontSize: 16, height: 24 / 16);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _EntryPanel(
        padding: search != null
            ? const EdgeInsets.fromLTRB(16, 12, 16, 12)
            : const EdgeInsets.all(16),
        onTap: () {
          rememberSearch?.call();
          context.push('/entries/${Uri.encodeComponent(entry.id)}');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.pendingSync)
              Text(
                entry.syncFailed
                    ? AppStrings.librarySyncFailed
                    : AppStrings.librarySyncPending,
              ),
            if (search != null) ...[
              Row(
                children: [
                  _EntryCover(
                    entry.bookTitle,
                    book: book,
                    width: 32,
                    height: 48,
                    color: AppTokens.nfcCoverBrown,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _highlighted(
                          search,
                          entry.bookTitle,
                          bookTitleStyle(size: 14),
                        ),
                        if (entry.page case final page?)
                          Text(
                            AppStrings.entriesShortPage(page),
                            style: _entryCaption(colors.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ] else if (!quickMark) ...[
              if (quote)
                Icon(
                  Symbols.format_quote_rounded,
                  size: 48,
                  fill: 1,
                  color: colors.primaryContainer,
                )
              else
                _NoteBadge(entry.draft.noteKind),
              const SizedBox(height: 8),
            ],
            if (quickMark)
              Text(
                AppStrings.entriesMarked(_markTime(mark)),
                style: contentStyle.copyWith(color: colors.onSurfaceVariant),
              )
            else if (search != null)
              _highlighted(search, entry.content, contentStyle, maxLines: 5)
            else
              Text(
                entry.content,
                style: contentStyle,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            if (entry.reflection case final reflection?
                when reflection.isNotEmpty) ...[
              const SizedBox(height: 8),
              if (search != null)
                _highlighted(
                  search,
                  '${AppStrings.entriesReflectionShort}: $reflection',
                  _entryCaption(colors.onSurfaceVariant),
                  maxLines: 3,
                )
              else
                _Reflection(reflection, compact: true),
            ],
            if (entry.tags.isNotEmpty) _EntryLabels(entry.tags),
            if (search == null && !quickMark) ...[
              const SizedBox(height: 8),
              Text(
                _metadata(entry, now: date),
                style: _entryCaption(colors.onSurfaceVariant),
              ),
            ],
            if (mark != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _AudioMark(bookId: entry.bookId, mark: mark),
                  if (quickMark)
                    Text(
                      _metadata(entry, now: date),
                      style: _entryCaption(colors.onSurfaceVariant),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
