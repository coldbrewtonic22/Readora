import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../entries/data/entries_repository.dart';
import '../application/books_providers.dart';
import '../../sessions/data/sessions_repository.dart';
import '../domain/book.dart';
import 'book_visuals.dart';

class FinishBookScreen extends ConsumerStatefulWidget {
  const FinishBookScreen({required this.id, super.key});
  final String id;
  @override
  ConsumerState<FinishBookScreen> createState() => _FinishBookScreenState();
}

class _FinishBookScreenState extends ConsumerState<FinishBookScreen> {
  final _note = TextEditingController();
  late DateTime _date = ref.read(readingClockProvider)();
  int? _rating;
  bool _busy = false;
  bool _bookInitialized = false;
  bool _noteInitialized = false;
  bool _noteEdited = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(Book book) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(booksRepositoryProvider)
          .finish(book.id, _date, rating: _rating, reflection: _note.text);
      if (!mounted) return;
      final tag = book.status == BookStatus.finished ? null : book.tagId;
      final move =
          tag != null &&
          await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text(AppStrings.finishBookBookmark),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text(AppStrings.onboardingSkip),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(AppStrings.ocrNext),
                    ),
                  ],
                ),
              ) ==
              true;
      if (!mounted) return;
      if (move) {
        context.pushReplacement('/bookmarks/${Uri.encodeComponent(tag)}/bind');
      } else {
        context.pop();
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.finishBookError)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(booksStreamProvider);
    final book = books.value?.where((item) => item.id == widget.id).firstOrNull;
    final journal = ref.watch(entriesStreamProvider);
    if (book != null && !_bookInitialized) {
      _bookInitialized = true;
      _date = book.finishedAt ?? _date;
      _rating = book.rating;
    }
    if (journal.value case final entries? when !_noteInitialized) {
      _noteInitialized = true;
      final finalNotes =
          entries
              .where(
                (entry) =>
                    entry.bookId == widget.id &&
                    entry.draft.noteKind == NoteKind.finalNote,
              )
              .toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final editable =
          finalNotes
              .where((entry) => entry.id == 'final_${widget.id}')
              .firstOrNull ??
          finalNotes.firstOrNull;
      if (editable != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_noteEdited) _note.text = editable.content;
        });
      }
    }
    final completed =
        1 +
        (books.value ?? const <Book>[])
            .where(
              (item) =>
                  item.id != widget.id &&
                  item.status == BookStatus.finished &&
                  item.finishedAt?.year == _date.year,
            )
            .length;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: AppTokens.bookFinishToolbar,
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Symbols.close_rounded),
        ),
      ),
      body: book == null
          ? Center(
              child: books.isLoading
                  ? const CircularProgressIndicator()
                  : const Text(AppStrings.finishBookError),
            )
          : ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                Center(
                  child: BookCover(
                    book.draft,
                    placeholderColor: Theme.of(context).colorScheme.primary,
                    width: AppTokens.nfcCoverWidth,
                    height: AppTokens.nfcCoverHeight,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                Text(
                  AppStrings.finishBook,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppTokens.space12),
                Text(
                  '$completed',
                  textAlign: TextAlign.center,
                  style: bookTitleStyle(size: 28)
                      .copyWith(color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: AppTokens.space4),
                Text(
                  AppStrings.bookYearCount(
                    completed,
                    _date.year,
                    book.title,
                    book.draft.pageCount,
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 14,
                    height: 20 / 14,
                  ),
                ),
                const SizedBox(height: AppTokens.space24),
                const Text(
                  AppStrings.finishBookRating,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var score = 1; score <= 5; score++)
                      IconButton(
                        tooltip: '$score ★',
                        onPressed: () => setState(() => _rating = score),
                        icon: Icon(
                          score <= (_rating ?? 0)
                              ? Symbols.star_rounded
                              : Symbols.star_outline_rounded,
                          fill: score <= (_rating ?? 0) ? 1 : 0,
                          size: 32,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.space16),
                const Text(AppStrings.finishBookReflection),
                const SizedBox(height: AppTokens.space8),
                TextField(
                  controller: _note,
                  onChanged: (_) => _noteEdited = true,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 4000,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    counterText: '',
                    contentPadding: const EdgeInsets.all(AppTokens.space16),
                    border: const OutlineInputBorder(
                      borderSide: BorderSide.none,
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppTokens.radiusSm),
                      ),
                    ),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Symbols.calendar_month_rounded),
                  title: const Text(AppStrings.finishBookDate),
                  trailing: Text(
                    MaterialLocalizations.of(context).formatCompactDate(_date),
                  ),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now(),
                    );
                    if (mounted && date != null) setState(() => _date = date);
                  },
                ),
              ],
            ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => context.pop(),
                  child: const Text(AppStrings.onboardingSkip),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: book == null || _busy ? null : () => _save(book),
                  child: const Text(AppStrings.nfcSave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
