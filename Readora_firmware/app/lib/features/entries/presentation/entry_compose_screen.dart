part of 'entries_screens.dart';

class EntryComposeScreen extends ConsumerStatefulWidget {
  const EntryComposeScreen({
    this.previous,
    this.bookId,
    this.note = false,
    this.ocrText,
    this.audioRef,
    this.inSheet = false,
    this.onReplay,
    super.key,
  });
  final Entry? previous;
  final String? bookId, ocrText;
  final EntryAudioRef? audioRef;
  final bool note, inSheet;
  final VoidCallback? onReplay;

  @override
  ConsumerState<EntryComposeScreen> createState() => _EntryComposeScreenState();
}

class _EntryComposeScreenState extends ConsumerState<EntryComposeScreen> {
  late EntryType _selected =
      widget.previous?.type ?? (widget.note ? EntryType.note : EntryType.quote);
  late String? _bookId = widget.previous?.bookId ?? widget.bookId;
  late final _body = TextEditingController(
    text: widget.previous?.content ?? widget.ocrText,
  );
  late final _page = TextEditingController(
    text: widget.previous?.page?.toString(),
  );
  late final _comment = TextEditingController(
    text: widget.previous?.reflection,
  );
  late final _tags = TextEditingController(
    text: widget.previous?.tags.join(', '),
  );
  late NoteKind _noteKind = widget.previous?.draft.noteKind ?? NoteKind.during;
  bool _saving = false;

  @override
  void dispose() {
    _body.dispose();
    _page.dispose();
    _comment.dispose();
    _tags.dispose();
    super.dispose();
  }

  Future<void> _save(Book? book) async {
    if (_saving) return;
    final previous = widget.previous;
    final target = book?.id ?? previous?.bookId;
    final pageText = _page.text.trim();
    final page = int.tryParse(pageText);
    if (target == null || (page == null && pageText.isNotEmpty)) {
      _error(context, const AppException(AppStrings.entriesInvalid));
      return;
    }
    final active = ref.read(activeSessionProvider).value;
    final draft = EntryDraft(
      bookId: target,
      type: _selected,
      noteKind: _selected == EntryType.note ? _noteKind : null,
      audioRef: previous?.draft.audioRef ?? widget.audioRef,
      content: _body.text,
      reflection: _comment.text,
      tags: _tags.text.split(','),
      page: page,
      sessionId:
          previous?.draft.sessionId ??
          (active?.bookId == target ? active?.id : null),
      source:
          previous?.draft.source ??
          (widget.audioRef != null
              ? EntrySource.audio
              : widget.ocrText == null
              ? EntrySource.manual
              : EntrySource.ocr),
    );
    setState(() => _saving = true);
    try {
      final repo = ref.read(entriesRepositoryProvider);
      final queue = ref.read(libraryOutboxProvider);
      if (previous == null &&
          queue != null &&
          book != null &&
          draft.source != EntrySource.audio) {
        await queueEntry(queue, repo, draft, book);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(AppStrings.librarySavedLocally)),
          );
        }
      } else if (previous == null) {
        await repo.create(draft);
      } else {
        await repo.update(
          Entry(
            id: previous.id,
            draft: draft,
            bookTitle: previous.bookTitle,
            bookAuthors: previous.bookAuthors,
            bookFormat: previous.bookFormat,
            createdAt: previous.createdAt,
            updatedAt: previous.updatedAt,
            favorite: previous.favorite,

            tags: draft.tags,
          ),
        );
      }
      if (mounted) {
        if (widget.inSheet) {
          Navigator.pop(context);
        } else if (context.canPop()) {
          context.pop();
        } else {
          context.go('/entries');
        }
      }
    } on Exception catch (error) {
      if (mounted) _error(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(booksStreamProvider).value ?? const <Book>[];
    final active = ref.watch(activeSessionProvider).value;
    final id = _bookId ?? active?.bookId;
    final book = books.where((item) => item.id == id).firstOrNull;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final mark = widget.audioRef ?? widget.previous?.draft.audioRef;
    final audio = mark != null;
    final isQuote = _selected == EntryType.quote;
    final editingFinal = widget.previous?.draft.noteKind == NoteKind.finalNote;
    final onSave = _saving ? null : () => _save(book);
    final save = SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onSave,
        icon: Icon(
          widget.audioRef == null
              ? Symbols.check_rounded
              : Symbols.bookmark_add_rounded,
          size: 18,
        ),
        label: Text(
          widget.audioRef != null
              ? AppStrings.entriesSaveMark
              : isQuote
              ? AppStrings.entriesSaveQuote
              : AppStrings.entriesSaveNote,
        ),
      ),
    );
    final segments = Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final type in EntryType.values)
            Expanded(
              child: Semantics(
                selected: _selected == type,
                button: true,
                child: Material(
                  color: _selected == type
                      ? colors.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: _saving || editingFinal
                        ? null
                        : () => setState(() => _selected = type),
                    child: SizedBox(
                      height: 32,
                      child: Center(
                        child: Text(
                          _type(type),
                          style: _entryLabel.copyWith(
                            color: _selected == type
                                ? colors.onSurface
                                : colors.onSurfaceVariant,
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
    );
    final attached = active != null && active.bookId == id;
    final elapsed = attached
        ? active.elapsedAt(ref.watch(readingClockProvider)())
        : null;
    final fields = [
      if (widget.inSheet) ...[
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 12, bottom: 16),
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: colors.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const Text(AppStrings.entriesAudioTitle, style: _entryTitle),
        const SizedBox(height: 16),
      ],
      if (audio) ...[
        Row(
          children: [
            Flexible(
              flex: 12,
              child: _AudioMark(
                bookId: id ?? '',
                mark: mark,
                interactive: false,
              ),
            ),
            if (widget.onReplay != null) ...[
              const SizedBox(width: 4),
              Expanded(
                flex: 10,
                child: TextButton.icon(
                  onPressed: _saving ? null : widget.onReplay,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                  ),
                  icon: const Icon(Symbols.replay_10_rounded, size: 16),
                  label: const Text(AppStrings.entriesReplay),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
      ],
      segments,
      const SizedBox(height: 16),
      if (!audio) ...[
        _EntryPanel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          onTap: widget.previous == null && books.isNotEmpty && !_saving
              ? () => _chooseBook(books)
              : null,
          child: Row(
            children: [
              if (book != null)
                BookCover(
                  book.draft,
                  width: 32,
                  height: 48,
                  readingLayout: true,
                )
              else
                SizedBox(
                  width: 32,
                  height: 48,
                  child: Icon(
                    Symbols.menu_book_rounded,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book?.title ??
                          widget.previous?.bookTitle ??
                          AppStrings.entriesChooseBook,
                      style: bookTitleStyle(size: 14),
                    ),
                    if (elapsed != null)
                      Text(
                        AppStrings.entriesActiveSession(_duration(elapsed)),
                        style: _entryCaption(colors.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              if (widget.previous == null) ...[
                const SizedBox(width: 8),
                Icon(
                  Symbols.keyboard_arrow_down_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      Row(
        children: [
          Expanded(
            child: Text(
              audio && isQuote ? AppStrings.entriesHeard : _type(_selected),
              style: _entryLabel,
            ),
          ),
          if (editingFinal)
            const _NoteBadge(NoteKind.finalNote)
          else if (!isQuote && !audio)
            PopupMenuButton<NoteKind>(
              tooltip: AppStrings.entriesNoteKind,
              initialValue: _noteKind,
              onSelected: (kind) => setState(() => _noteKind = kind),
              itemBuilder: (_) => [
                for (final kind in [NoteKind.during, NoteKind.sessionEnd])
                  PopupMenuItem(value: kind, child: Text(_noteKindLabel(kind))),
              ],
              child: _NoteBadge(_noteKind),
            ),
        ],
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _body,
        minLines: widget.ocrText != null ? 4 : (isQuote && !audio ? 2 : 3),
        maxLines: widget.ocrText != null ? 10 : 8,
        maxLength: 10000,
        decoration: _entryField(
          colors,
          hint: audio ? AppStrings.entriesAudioContentHint : null,
          minHeight: 100,
        ),
        style: isQuote && !audio
            ? AppTokens.quoteItalic
            : const TextStyle(fontSize: 16, height: 24 / 16),
      ),
      if (widget.ocrText != null && isQuote) ...[
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Symbols.document_scanner_rounded,
              size: 16,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                AppStrings.entriesOcrHint,
                style: _entryCaption(colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ],
      if (!audio && book?.format != BookFormat.audio) ...[
        const SizedBox(height: 16),
        const Text(AppStrings.entriesPage, style: _entryLabel),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 120,
            child: TextField(
              controller: _page,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: _entryField(colors),
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),

      Text(
        audio
            ? AppStrings.entriesReflectionShort
            : AppStrings.entriesReflection,
        style: _entryLabel,
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _comment,
        minLines: 3,
        maxLines: 6,
        maxLength: 4000,
        decoration: _entryField(
          colors,
          hint: audio ? AppStrings.entriesAudioReflectionHint : null,
        ),
        style: const TextStyle(fontSize: 16, height: 24 / 16),
      ),
      const Text(AppStrings.entryTagLabel, style: _entryLabel),
      const SizedBox(height: 8),
      TextField(
        controller: _tags,
        decoration: _entryField(colors, hint: AppStrings.entryTagHint),
      ),
      if (audio) ...[
        const SizedBox(height: 16),
        Text(
          AppStrings.entriesAudioBlank(_markTime(mark)),
          style: _entryCaption(colors.onSurfaceVariant),
        ),
      ],
    ];
    if (widget.inSheet) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 28),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24,
            0,
            24,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...fields, const SizedBox(height: 16), save],
          ),
        ),
      );
    }
    return Scaffold(
      appBar: _entryHeader(context, AppStrings.entriesNew),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: fields,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: save,
        ),
      ),
    );
  }

  Future<void> _chooseBook(List<Book> books) async {
    final book = await showModalBottomSheet<Book>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: books.length,
          itemBuilder: (context, index) {
            final book = books[index];
            return ListTile(
              title: Text(book.title),
              subtitle: Text(book.authors.join(', ')),
              onTap: () => Navigator.pop(context, book),
            );
          },
        ),
      ),
    );
    if (book != null && mounted) setState(() => _bookId = book.id);
  }
}
