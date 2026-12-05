import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../../core/errors/app_exception.dart';
import '../../audio/application/audio_controller.dart';
import '../../entries/data/entries_repository.dart';
import '../../ebook/data/ebook_repository.dart';
import '../../ebook/domain/ebook.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import '../../offline/application/library_outbox.dart';
import '../../offline/presentation/pending_library_actions.dart';
import '../application/books_providers.dart';
import '../data/books_repository.dart';
import '../domain/book.dart';
import '../domain/book_genres.dart';
import 'book_visuals.dart';
import '../../social/domain/community.dart';

final _ebookDetailsProvider = FutureProvider.autoDispose
    .family<(EbookDocument?, EbookPosition), String>((ref, id) async {
      final repository = ref.watch(ebookRepositoryProvider);
      final document = await repository.open(id);
      return (document, await repository.readPosition(id));
    });

class BookOverviewScreen extends ConsumerStatefulWidget {
  const BookOverviewScreen({super.key, required this.bookId});
  final String bookId;
  @override
  ConsumerState<BookOverviewScreen> createState() => _BookOverviewScreenState();
}

class _BookOverviewScreenState extends ConsumerState<BookOverviewScreen> {
  int _tab = 0;
  bool _deleting = false;

  Future<void> _editReadingStatus(Book book) async {
    final selection = await showDialog<(BookStatus, DateTime?, DateTime?)>(
      context: context,
      builder: (_) => _ReadingStatusDialog(book: book),
    );
    if (!mounted || selection == null) return;
    try {
      await ref
          .read(booksRepositoryProvider)
          .updateReadingStatus(
            book.id,
            selection.$1,
            selection.$2,
            selection.$3,
          );
    } on Exception {
      if (mounted) _showBookMessage(AppStrings.bookStatusError);
    }
  }

  Future<void> _deleteBook(Book book) async {
    if (_deleting) return;
    _deleting = true;
    try {
      if (!book.deleting) {
        if (!await _confirmDeletion(AppStrings.bookDeleteAction, book.title) ||
            !mounted) {
          return;
        }
        if (!await _confirmDeletion(
              AppStrings.bookDeleteAgain,
              AppStrings.bookDeletePrompt,
            ) ||
            !mounted) {
          return;
        }
      }
      if (ref.read(openedAudioBookProvider)?.id == book.id) {
        await ref.read(audioControllerProvider).stop();
      }
      if (!mounted) return;
      final repository = ref.read(booksRepositoryProvider);
      final queue = ref.read(libraryOutboxProvider);
      if (queue != null && repository is FirestoreBooksRepository) {
        await queue.deleteBook(
          book,
          (clearPending) =>
              repository.delete(book.id, onMarkedForDeletion: clearPending),
        );
      } else {
        await repository.delete(book.id);
      }
      if (mounted) {
        ref.invalidate(booksStreamProvider);
        context.go('/library');
      }
    } on Exception catch (error) {
      if (mounted) {
        _showBookMessage(
          error is AppException ? error.message : AppStrings.bookDeleteError,
        );
      }
    } finally {
      _deleting = false;
    }
  }

  Future<bool> _confirmDeletion(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text(AppStrings.nfcCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text(AppStrings.bookDeleteAction),
            ),
          ],
        ),
      ) ??
      false;

  void _showBookMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  ScrollController? _chapters;

  @override
  void dispose() {
    _chapters?.dispose();
    super.dispose();
  }

  Future<void> _openEbook(Book book, {bool listen = false}) async {
    await context.push(
      '/ebook/${Uri.encodeComponent(book.id)}${listen ? '?listen=1' : ''}',
    );
    if (mounted) ref.invalidate(_ebookDetailsProvider(book.id));
  }

  IconButton _backToLibrary(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    icon: const Icon(Symbols.arrow_back_rounded),
    onPressed: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/library');
      }
    },
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final books = ref.watch(booksStreamProvider);
    final book = books.value?.where((b) => b.id == widget.bookId).firstOrNull;
    final sessions =
        ref
            .watch(sessionHistoryProvider)
            .value
            ?.where((s) => s.bookId == widget.bookId)
            .toList() ??
        <ReadingSession>[];
    final entries =
        ref
            .watch(entriesStreamProvider)
            .value
            ?.where((e) => e.bookId == widget.bookId)
            .toList() ??
        <Entry>[];
    final active = ref.watch(activeSessionProvider).value;
    if (book != null && book.pendingSync) {
      return Scaffold(
        appBar: AppBar(
          leading: _backToLibrary(context),
          title: Text(book.title),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: BookCover(book.draft, width: 72, height: 108),
            ),
            Text(book.authors.join(', ')),
            PendingLibraryActions(id: book.id, failed: book.syncFailed),
          ],
        ),
      );
    }
    final ebook = book?.format == BookFormat.ebook && book?.deleting == false;
    return Scaffold(
      appBar: AppBar(
        title: ebook ? const Text(AppStrings.ebookDetails) : null,
        toolbarHeight: bookToolbarHeight(context),
        leading: _backToLibrary(context),
        actions: [
          if (book != null)
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'share') {
                  await context.push(
                    '/community/share',
                    extra: CommunityContent.book(book),
                  );
                } else if (value == 'status') {
                  await _editReadingStatus(book);
                } else if (value == 'delete') {
                  await _deleteBook(book);
                } else {
                  await context.push(
                    value == 'edit'
                        ? '/books/edit'
                        : '/books/${book.id}/finish',
                    extra: value == 'edit' ? book : null,
                  );
                }
              },
              itemBuilder: (_) => [
                if (!book.deleting) ...[
                  const PopupMenuItem(
                    value: 'share',
                    child: Text(AppStrings.communityShare),
                  ),
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text(AppStrings.bookEdit),
                  ),
                  const PopupMenuItem(
                    value: 'status',
                    child: Text(AppStrings.bookReadingStatus),
                  ),
                ],
                const PopupMenuItem(
                  value: 'delete',
                  child: Text(AppStrings.bookDeleteAction),
                ),
                if (!book.deleting)
                  PopupMenuItem(
                    value: 'finish',
                    child: Text(
                      book.status == BookStatus.finished
                          ? AppStrings.finishBookEdit
                          : AppStrings.finishBookAction,
                    ),
                  ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: ebook && book != null
          ? ReadoraFooter(
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _openEbook(book),
                      child: const Text(AppStrings.ebookRead),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () => _openEbook(book, listen: true),
                      child: const Text(AppStrings.ebookListen),
                    ),
                  ),
                ],
              ),
            )
          : null,
      body: books.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(booksStreamProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (_) {
          if (book == null) {
            return const Center(child: Text(AppStrings.bookMissing));
          }
          if (book.deleting) {
            return Center(
              child: TextButton(
                onPressed: () => _deleteBook(book),
                child: const Text(AppStrings.bookDeletePending),
              ),
            );
          }
          final draft = book.draft;
          final audio = draft.audio;
          final isAudio = book.format == BookFormat.audio;
          if (audio != null) {
            _chapters ??= ScrollController(
              keepScrollOffset: false,
              initialScrollOffset:
                  ((audio.currentTrack - 1).clamp(0, audio.tracks.length)) *
                  56.0,
            );
          }
          final pages = draft.pageCount;
          final progress = pages == null || pages == 0
              ? 0.0
              : (book.currentPage / pages).clamp(0.0, 1.0);
          final seconds = sessions.fold<int>(0, (sum, s) => sum + s.activeSec);
          final readPages = sessions.fold<int>(
            0,
            (sum, s) =>
                sum +
                ((s.endPage ?? s.startPage ?? 0) - (s.startPage ?? 0)).clamp(
                  0,
                  100000,
                ),
          );
          final totalAudio =
              audio?.tracks.fold<int>(0, (sum, t) => sum + t.durationSec) ?? 0;
          final listened = audio == null
              ? 0
              : audio.tracks
                        .take(audio.currentTrack)
                        .fold<int>(0, (sum, t) => sum + t.durationSec) +
                    audio.positionSec;
          final remaining = (totalAudio - listened).clamp(0, totalAudio);
          final percent = totalAudio == 0
              ? 0
              : (listened * 100 / totalAudio).clamp(0, 100).round();
          final genre = draft.genreIds
              .map((id) => bookGenres[id])
              .whereType<String>()
              .firstOrNull;
          final running = active?.bookId == book.id;
          return ListView(
            key: PageStorageKey(('book-overview', book.id)),
            primary: false,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              if (ebook)
                _EbookOverview(book: book)
              else ...[
                _BookHeading(book: book, genre: genre),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isAudio
                            ? AppStrings.bookAudioRemaining(
                                percent,
                                remaining ~/ 3600,
                                (remaining % 3600) ~/ 60,
                              )
                            : AppStrings.bookPages(
                                book.currentPage,
                                pages,
                                (progress * 100).round(),
                              ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!isAudio)
                      Flexible(
                        child: TextButton(
                          onPressed: () => _page(book),
                          child: const Text(
                            AppStrings.bookUpdatePage,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: isAudio
                      ? (totalAudio == 0
                            ? 0
                            : (listened / totalAudio).clamp(0.0, 1.0))
                      : progress,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                  backgroundColor: colors.surfaceContainerHighest,
                ),
                const SizedBox(height: 6),
                Text(
                  isAudio && audio != null
                      ? AppStrings.bookAudioPosition(
                          audio.currentTrack + 1,
                          _time(audio.positionSec),
                          audio.playbackSpeed,
                        )
                      : AppStrings.bookStarted(
                          book.createdAt == null ? '—' : _date(book.createdAt!),
                          book.lastSessionAt == null
                              ? '—'
                              : _date(book.lastSessionAt!),
                        ),
                  style: TextStyle(
                    fontSize: 12,
                    height: 16 / 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                if (isAudio) ...[
                  const SizedBox(height: 16),
                  Text(
                    audio?.source == 'local'
                        ? AppStrings.audioLocalHint
                        : AppStrings.audioCredit,
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.space16),
                FilledButton.icon(
                  onPressed: () => context.push(
                    isAudio ? '/audio/play/${book.id}' : '/read',
                    extra: isAudio ? null : book,
                  ),
                  icon: Icon(
                    isAudio
                        ? Symbols.headphones_rounded
                        : Symbols.timer_rounded,
                    size: 20,
                  ),
                  label: Text(
                    isAudio
                        ? AppStrings.audioContinue
                        : running
                        ? AppStrings.bookOpenSession(
                            _time(
                              active!.elapsedAt(
                                ref.read(readingClockProvider)(),
                              ),
                            ),
                          )
                        : AppStrings.nfcStartReading,
                  ),
                ),
              ],
              if (!isAudio && !ebook) ...[
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _metric(
                      context,
                      Symbols.timer_rounded,
                      AppStrings.bookHours(seconds / 3600),
                      AppStrings.bookTotalHours,
                    ),
                    const SizedBox(width: 8),
                    _metric(
                      context,
                      Symbols.speed_rounded,
                      seconds == 0
                          ? '—'
                          : '${(readPages * 3600 / seconds).round()}',
                      AppStrings.bookPagesPerHour,
                    ),
                    const SizedBox(width: 8),
                    _metric(
                      context,
                      Symbols.menu_book_rounded,
                      pages == null
                          ? '—'
                          : '${(pages - book.currentPage).clamp(0, pages)}',
                      AppStrings.bookRemainingPages,
                    ),
                  ],
                ),
                if (book.tagId != null) ...[
                  const SizedBox(height: 16),
                  _panel(
                    context,
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Symbols.nfc_rounded, color: colors.primary),
                      title: const Text(AppStrings.nfcBookmark),
                      subtitle: Text(book.tagId!),
                      trailing: const Icon(Symbols.chevron_right_rounded),
                      onTap: () =>
                          context.push('/bookmarks/${book.tagId}/bind'),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final (index, label) in [
                    AppStrings.notebook,
                    isAudio
                        ? AppStrings.bookListeningSessions
                        : AppStrings.sessionHistory,
                    if (isAudio) AppStrings.audioTrack,
                  ].indexed)
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          setState(() => _tab = index);
                          if (index == 2 && audio != null) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              final chapters = _chapters;
                              if (!mounted ||
                                  chapters == null ||
                                  !chapters.hasClients) {
                                return;
                              }
                              chapters.jumpTo(
                                ((audio.currentTrack - 1).clamp(
                                          0,
                                          audio.tracks.length,
                                        ) *
                                        56.0)
                                    .clamp(
                                      0.0,
                                      chapters.position.maxScrollExtent,
                                    ),
                              );
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                width: _tab == index ? 3 : 1,
                                color: _tab == index
                                    ? colors.primary
                                    : colors.outlineVariant,
                              ),
                            ),
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _tab == index
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (_tab == 0) ...[
                if (entries.isEmpty) const Text(AppStrings.entriesEmpty),
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _panel(
                      context,
                      InkWell(
                        onTap: () => context.push('/entries/${entry.id}'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.content.isEmpty
                                  ? AppStrings.entriesMarked(
                                      AppStrings.bookChapter(
                                        entry.draft.audioRef?.trackIndex ?? 0,
                                      ),
                                    )
                                  : entry.content,
                              style: entry.type == EntryType.quote
                                  ? AppTokens.quoteItalic
                                  : null,
                            ),
                            if (entry.reflection case final text?) Text(text),
                          ],
                        ),
                      ),
                    ),
                  ),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space4,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          context.push('/entry/new?book=${book.id}&note=1'),
                      icon: const Icon(Symbols.edit_note_rounded),
                      label: const Text(AppStrings.entriesNote),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          context.push('/entry/capture?book=${book.id}'),
                      icon: const Icon(Symbols.photo_camera_rounded),
                      label: const Text(AppStrings.ocrCapture),
                    ),
                  ],
                ),
              ] else if (_tab == 1) ...[
                if (sessions.isEmpty) const Text(AppStrings.bookNoSessions),
                for (final s in sessions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      isAudio
                          ? Symbols.headphones_rounded
                          : Symbols.auto_stories_rounded,
                    ),
                    title: Text(_date(s.startedAt)),
                    subtitle: Text(_time(s.activeSec)),
                    onTap: () => context.push('/read/history'),
                  ),
              ] else if (audio != null) ...[
                SizedBox(
                  height: 320,
                  child: ListView(
                    key: ValueKey('chapters-${book.id}'),
                    controller: _chapters,
                    padding: const EdgeInsets.only(bottom: 264),
                    children: [
                      for (final (index, track) in audio.tracks.indexed)
                        ListTile(
                          minTileHeight: 56,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                          ),
                          tileColor: index == audio.currentTrack
                              ? AppTokens.nfcLampSoft
                              : null,
                          leading: Icon(
                            index < audio.currentTrack
                                ? Symbols.check_rounded
                                : index == audio.currentTrack
                                ? Symbols.graphic_eq_rounded
                                : Symbols.play_arrow_rounded,
                            size: 18,
                          ),
                          title: Text(track.title),
                          trailing: Text(_time(track.durationSec)),
                          onTap: () => context.push(
                            '/audio/play/${book.id}?track=$index&at=0',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (draft.description case final description?
                  when description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(description),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _page(Book book) async {
    final controller = TextEditingController(text: '${book.currentPage}');
    String? error;
    final page = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text(AppStrings.bookUpdatePage),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(errorText: error),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(AppStrings.onboardingSkip),
            ),
            FilledButton(
              onPressed: () {
                final p = int.tryParse(controller.text);
                if (p == null ||
                    p < 0 ||
                    (book.draft.pageCount != null &&
                        p > book.draft.pageCount!)) {
                  update(() => error = AppStrings.sessionInvalidPage);
                  return;
                }
                Navigator.pop(context, p);
              },
              child: const Text(AppStrings.nfcSave),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (page == null) return;
    try {
      await ref.read(booksRepositoryProvider).updatePage(book.id, page);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.finishBookError)),
        );
      }
    }
  }

  Widget _metric(BuildContext c, IconData icon, String value, String label) =>
      Expanded(
        child: _panel(
          c,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: Theme.of(c).colorScheme.primary),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  color: Theme.of(c).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
  Widget _panel(BuildContext c, Widget child) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Theme.of(c).colorScheme.surface,
      border: Border.all(color: Theme.of(c).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
    ),
    child: Material(color: Colors.transparent, child: child),
  );
  String _time(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _ReadingStatusDialog extends StatefulWidget {
  const _ReadingStatusDialog({required this.book});
  final Book book;

  @override
  State<_ReadingStatusDialog> createState() => _ReadingStatusDialogState();
}

class _ReadingStatusDialogState extends State<_ReadingStatusDialog> {
  late BookStatus _status = widget.book.status;
  late DateTime? _start = widget.book.startedAt;
  late DateTime? _end = widget.book.finishedAt ?? widget.book.abandonedAt;
  bool get _terminal =>
      _status == BookStatus.finished || _status == BookStatus.abandoned;

  Future<void> _choose({required bool start}) async {
    final now = DateTime.now();
    final initial = start ? _start : _end;
    final day = await showDatePicker(
      context: context,
      initialDate:
          initial != null && !initial.isAfter(now) && initial.year >= 1900
          ? initial
          : now,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (mounted && day != null) {
      setState(() {
        if (start) {
          _start = day;
        } else {
          _end = day;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    return AlertDialog(
      title: const Text(AppStrings.bookReadingStatus),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<BookStatus>(
              value: _status,
              isExpanded: true,
              items: [
                for (final status in BookStatus.values)
                  DropdownMenuItem(
                    value: status,
                    child: Text(statusLabel(status)),
                  ),
              ],
              onChanged: (status) {
                if (status != null) {
                  setState(() {
                    if (_status != status) _end = null;
                    _status = status;
                  });
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => _choose(start: true),
              title: const Text(AppStrings.bookReadingStart),
              subtitle: _start == null
                  ? null
                  : Text(local.formatCompactDate(_start!)),
            ),
            if (_terminal)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => _choose(start: false),
                title: const Text(AppStrings.bookReadingEnd),
                subtitle: _end == null
                    ? null
                    : Text(local.formatCompactDate(_end!)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(AppStrings.nfcCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_status, _start, _end)),
          child: const Text(AppStrings.catalogSave),
        ),
      ],
    );
  }
}

class _BookHeading extends StatelessWidget {
  const _BookHeading({required this.book, required this.genre});

  final Book book;
  final String? genre;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final draft = book.draft;
    final isAudio = book.format == BookFormat.audio;
    return LayoutBuilder(
      builder: (context, constraints) {
        final standardTitle = bookTitleStyle(size: 30);
        final compactTitle = bookTitleStyle(size: 24);
        final painter =
            TextPainter(
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              text: TextSpan(text: book.title, style: standardTitle),
              maxLines: 4,
            )..layout(
              maxWidth: (constraints.maxWidth - 120 - AppTokens.space16).clamp(
                0.0,
                double.infinity,
              ),
            );
        final compact = painter.didExceedMaxLines;
        final titleStyle = compact ? compactTitle : standardTitle;
        final coverWidth = compact ? AppTokens.nfcCoverWidth : 120.0;
        final coverHeight = compact ? AppTokens.nfcCoverHeight : 180.0;
        painter.text = TextSpan(text: book.title, style: titleStyle);
        painter.layout(
          maxWidth: (constraints.maxWidth - coverWidth - AppTokens.space16)
              .clamp(0.0, double.infinity),
        );
        final stack = painter.didExceedMaxLines;
        painter.dispose();
        final cover = Stack(
          children: [
            BookCover(
              draft,
              width: coverWidth,
              height: coverHeight,
              placeholderColor: isAudio
                  ? AppTokens.readingCoverAudio
                  : draft.genreIds.contains('history')
                  ? AppTokens.readingCoverHistory
                  : AppTokens.readingCoverLiterature,
            ),
            if (book.tagId != null)
              Positioned(
                top: 0,
                right: 8,
                child: SvgPicture.asset(
                  'assets/figma/book-detail-ribbon.svg',
                  excludeFromSemantics: true,
                ),
              ),
            if (isAudio)
              Positioned(
                right: 4,
                bottom: 4,
                child: CircleAvatar(
                  radius: 12,
                  backgroundColor: AppTokens.readingNight,
                  child: Icon(
                    Symbols.headphones_rounded,
                    size: 16,
                    color: AppTokens.lamp,
                  ),
                ),
              ),
          ],
        );
        final metadata = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(book.title, style: titleStyle),
            if (draft.originalTitle case final title?
                when title.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontSize: 14,
                  height: 20 / 14,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            if (book.authors.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space4),
              Text(
                book.authors.join(', '),
                style: const TextStyle(fontSize: 16, height: 24 / 16),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              [?genre, formatLabel(book.format)].join(' · '),
              style: TextStyle(
                fontSize: 12,
                height: 16 / 12,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(AppTokens.radiusPill),
              ),
              child: Text(
                '✓ ${statusLabel(book.status)}',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (book.rating case final rating?)
              Text(
                '★' * rating,
                style: TextStyle(color: colors.primary, fontSize: 20),
              ),
          ],
        );
        return stack
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  cover,
                  const SizedBox(height: AppTokens.space12),
                  metadata,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  cover,
                  const SizedBox(width: AppTokens.space16),
                  Expanded(child: metadata),
                ],
              );
      },
    );
  }
}

class _EbookOverview extends ConsumerWidget {
  const _EbookOverview({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final file = ref.watch(_ebookDetailsProvider(book.id));
    final details = file.value;
    final document = details?.$1;
    final position = details?.$2;
    final type = document?.type.name.toUpperCase();
    final title = document == null || document.length == 0 || position == null
        ? null
        : document.isPdf
        ? AppStrings.ebookPage(
            position.section.clamp(0, document.length - 1) + 1,
            document.length,
          )
        : document
              .sections[position.section.clamp(0, document.length - 1)]
              .title;
    final fraction =
        document == null || document.length == 0 || position == null
        ? 0.0
        : ((document.isPdf ? position.section + 1 : position.section) /
                  document.length)
              .clamp(0.0, 1.0);
    final path = document == null
        ? null
        : Uri.file(document.path).pathSegments.last;
    final subtitle = [...book.authors, ?type].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: BookCover(
            book.draft,
            width: 120,
            height: 180,
            readingLayout: true,
          ),
        ),
        const SizedBox(height: AppTokens.space8),
        Text(
          book.title,
          style: bookTitleStyle(size: 30),
          textAlign: TextAlign.center,
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: AppTokens.space4),
          Text(
            subtitle,
            style: AppTokens.bodySmall.copyWith(color: colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppTokens.space16),
        if (file.isLoading) const LinearProgressIndicator(),
        if (title != null) ...[
          ReadoraPanel(
            children: [
              if (title.isNotEmpty) ...[
                Text(title, style: AppTokens.panelTitle),
                const SizedBox(height: AppTokens.space4),
              ],
              Text(
                AppStrings.ebookLastPosition,
                style: AppTokens.bodySmall.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              LinearProgressIndicator(
                value: fraction,
                backgroundColor: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTokens.radiusPill),
              ),
              const SizedBox(height: AppTokens.space4),
              Text(
                AppStrings.ebookProgress((fraction * 100).floor()),
                style: AppTokens.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space16),
        ],
        Text(AppStrings.ebookFile, style: AppTokens.panelTitle),
        const SizedBox(height: AppTokens.space4),
        if (!file.isLoading || path != null)
          Text(
            path != null
                ? '$path · ${AppStrings.ebookOnDevice}'
                : file.hasError
                ? AppStrings.ebookFileError
                : AppStrings.ebookMissing,
            style: AppTokens.bodySmall.copyWith(color: colors.onSurfaceVariant),
          ),
      ],
    );
  }
}
