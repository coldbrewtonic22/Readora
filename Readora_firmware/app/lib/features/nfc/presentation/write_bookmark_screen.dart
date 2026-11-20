import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/services/nfc_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/bookmark_writer.dart';
import '../application/tag_router.dart';

enum _WritePhase { choose, waiting, writing, failed, done }

class WriteBookmarkScreen extends ConsumerStatefulWidget {
  const WriteBookmarkScreen({super.key});

  @override
  ConsumerState<WriteBookmarkScreen> createState() =>
      _WriteBookmarkScreenState();
}

class _WriteBookmarkScreenState extends ConsumerState<WriteBookmarkScreen> {
  final _label = TextEditingController();
  late final NfcService _nfc;
  late final StreamSubscription<void> _progress;
  BookmarkWriteDraft? _draft;
  _WritePhase _phase = _WritePhase.choose;
  bool _running = false;
  bool _loaded = false;
  bool _picked = false;
  bool _showAll = false;
  String? _selectedId, _error, _bookTitle;

  @override
  void initState() {
    super.initState();
    _nfc = ref.read(nfcServiceProvider);
    _progress = _nfc.writing.listen((_) {
      if (mounted && _phase == _WritePhase.waiting) {
        setState(() => _phase = _WritePhase.writing);
      }
    });
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      if (ref.read(firebaseEnabledProvider)) {
        final pending = await ref.read(bookmarkWriterProvider).loadPending();
        if (!mounted) return;
        _draft = pending;
        if (pending != null) _label.text = pending.label;
      }
    } on Exception {
      if (mounted) _error = AppStrings.nfcWriteFailed;
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  void dispose() {
    _label.dispose();
    unawaited(_progress.cancel());
    if (_phase == _WritePhase.waiting) unawaited(_cancelHardware());
    super.dispose();
  }

  Future<bool> _cancelHardware() async {
    try {
      return await _nfc.cancelWrite();
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return true;
    }
  }

  Future<void> _exit() async {
    if (_phase == _WritePhase.waiting && !await _cancelHardware()) return;
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/bookmarks');
    }
  }

  Future<void> _write(String label, Book? book) async {
    if (_running) return;
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      if (!ref.read(firebaseEnabledProvider)) {
        throw const AppException(AppStrings.setupPending);
      }
      final writer = ref.read(bookmarkWriterProvider);
      final draft = await writer.prepare(
        label: label,
        bookId: book?.id,
        bookTitle: book?.title,
      );
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _phase = draft.tagUid == null
            ? _WritePhase.waiting
            : _WritePhase.writing;
      });
      final bookTitle = await writer.complete(draft);
      if (!mounted) return;
      setState(() {
        _bookTitle = bookTitle;
        _phase = _WritePhase.done;
      });
      unawaited(HapticFeedback.mediumImpact());
    } on PlatformException catch (error) {
      if (!mounted) return;
      _fail(switch (error.code) {
        'unavailable' => AppStrings.nfcWriteUnavailable,
        'occupied' => AppStrings.nfcWriteOccupied,
        'unsupported' => AppStrings.nfcWriteUnsupported,
        'not_writable' => AppStrings.nfcWriteLocked,
        'timeout' => AppStrings.nfcTimeoutHint,
        _ => AppStrings.nfcIncompleteWrite,
      });
    } on Exception catch (error) {
      if (!mounted) return;
      _fail(error is AppException ? error.message : AppStrings.nfcRetrySave);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  void _fail(String message) => setState(() {
    _error = message;
    if (_draft != null) _phase = _WritePhase.failed;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tags = ref.watch(ownedBookmarksProvider);
    final defaultLabel = AppStrings.nfcSuggestedName(
      (tags.value?.length ?? 0) + 1,
    );
    final bookState = ref.watch(booksStreamProvider);
    final paper = (bookState.value ?? const <Book>[])
        .where((book) => book.format == BookFormat.paper && book.tagId == null)
        .toList();
    final selectedId = _picked ? _selectedId : paper.firstOrNull?.id;
    final selected = paper.where((book) => book.id == selectedId).firstOrNull;
    final canAdvance =
        _loaded && !_running && (_draft != null || !tags.isLoading);
    final canPop =
        _phase != _WritePhase.writing &&
        (!_running ||
            _phase == _WritePhase.waiting ||
            _phase == _WritePhase.failed);

    return PopScope(
      canPop: canPop,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: bookToolbarHeight(context),
          titleSpacing: 0,
          automaticallyImplyLeading: false,
          leading: canPop
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: _exit,
                  icon: const Icon(Symbols.arrow_back_rounded),
                )
              : const SizedBox.shrink(),
          title: const Text(
            AppStrings.nfcWriteNew,
            style: TextStyle(
              fontSize: AppTokens.nfcTitleSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(
              AppTokens.space16,
              AppTokens.space12,
              AppTokens.space16,
              AppTokens.nfcBottomPadding,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: switch (_phase) {
                _WritePhase.choose => [
                  FilledButton.icon(
                    onPressed: canAdvance
                        ? () {
                            final name = _label.text.trim();
                            _write(
                              name.isEmpty ? defaultLabel : name,
                              selected,
                            );
                          }
                        : null,
                    icon: const Icon(Symbols.chevron_right_rounded),
                    label: Text(
                      _draft == null
                          ? AppStrings.nfcNext
                          : AppStrings.nfcResumeWrite,
                    ),
                  ),
                ],
                _WritePhase.waiting => [
                  OutlinedButton(
                    onPressed: _exit,
                    child: const Text(AppStrings.nfcCancel),
                  ),
                ],
                _WritePhase.writing => [
                  const OutlinedButton(
                    onPressed: null,
                    child: Text(AppStrings.nfcCancel),
                  ),
                ],
                _WritePhase.failed => [
                  FilledButton.icon(
                    onPressed: !_running
                        ? () => _write(_draft!.label, null)
                        : null,
                    icon: const Icon(Symbols.refresh_rounded),
                    label: const Text(AppStrings.retry),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  TextButton(
                    onPressed: _exit,
                    child: const Text(AppStrings.nfcCancel),
                  ),
                ],
                _WritePhase.done => [
                  FilledButton.icon(
                    onPressed: _exit,
                    icon: const Icon(Symbols.check_rounded),
                    label: const Text(AppStrings.nfcDemoDone),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _phase = _WritePhase.choose;
                      _draft = null;
                      _picked = false;
                      _selectedId = null;
                      _label.clear();
                    }),
                    icon: const Icon(Symbols.nfc_rounded),
                    label: const Text(AppStrings.nfcWriteAnother),
                  ),
                ],
              },
            ),
          ),
        ),
        body: _phase == _WritePhase.choose
            ? _choose(
                context,
                defaultLabel,
                paper,
                selectedId,
                bookState.isLoading,
              )
            : _status(
                context,
                (bookState.value ?? const <Book>[])
                    .where((book) => book.id == _draft?.bookId)
                    .firstOrNull,
              ),
      ),
    );
  }

  Widget _choose(
    BuildContext context,
    String defaultLabel,
    List<Book> books,
    String? selectedId,
    bool loading,
  ) {
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space16,
        AppTokens.space8,
        AppTokens.space16,
        AppTokens.space24,
      ),
      children: [
        Text(AppStrings.nfcName, style: _labelStyle(colors.onSurface)),
        const SizedBox(height: AppTokens.space8),
        TextField(
          controller: _label,
          enabled: _loaded && !_running && _draft == null,
          maxLength: 50,
          decoration: InputDecoration(
            hintText: defaultLabel,
            hintStyle: TextStyle(color: colors.onSurface),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space16,
              vertical: 14,
            ),
            counterText: '',
            filled: true,
            fillColor: colors.surfaceContainerHighest,
            border: OutlineInputBorder(
              borderSide: BorderSide.none,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space12),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.space8),
            child: Text(error, style: TextStyle(color: colors.error)),
          ),
        if (_draft case final draft?)
          Text(
            draft.tagUid == null
                ? AppStrings.nfcResumeTap
                : AppStrings.nfcRetrySave,
          )
        else ...[
          Text(
            AppStrings.nfcOptionalBook,
            style: _labelStyle(colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppTokens.space12),
          if (!_loaded || loading) const LinearProgressIndicator(),
          for (final book in (_showAll ? books : books.take(2))) ...[
            _bookOption(context, book, selectedId == book.id),
            const SizedBox(height: AppTokens.space12),
          ],
          _bookOption(context, null, selectedId == null),
          if (!_showAll && books.length > 2)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _showAll = true),
                icon: const Icon(Symbols.search_rounded),
                label: const Text(AppStrings.nfcShowAllPaper),
              ),
            ),
        ],
      ],
    );
  }

  Widget _bookOption(BuildContext context, Book? book, bool selected) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: _running
              ? null
              : () => setState(() {
                  _picked = true;
                  _selectedId = book?.id;
                }),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space4,
              vertical: AppTokens.nfcBookRowPadding,
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Symbols.radio_button_checked_rounded
                      : Symbols.radio_button_unchecked_rounded,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
                const SizedBox(width: AppTokens.space12),
                if (book != null)
                  ExcludeSemantics(
                    child: BookCover(
                      book.draft,
                      width: AppTokens.nfcSmallCoverWidth,
                      height: AppTokens.nfcSmallCoverHeight,
                      readingLayout: true,
                      placeholderColor:
                          book.draft.genreIds.contains('philosophy')
                          ? AppTokens.nfcCoverTeal
                          : null,
                    ),
                  )
                else
                  Container(
                    width: AppTokens.nfcSmallCoverWidth,
                    height: AppTokens.nfcSmallCoverHeight,
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    ),
                    child: Icon(
                      Symbols.bookmark_rounded,
                      color: colors.onSurfaceVariant,
                      size: AppTokens.space16,
                    ),
                  ),
                const SizedBox(width: AppTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book?.title ?? AppStrings.nfcBindLater,
                        style: book == null
                            ? _labelStyle(colors.onSurface)
                            : bookTitleStyle(size: AppTokens.nfcBodySize),
                      ),
                      Text(
                        book == null
                            ? AppStrings.nfcBindLaterDetail
                            : AppStrings.nfcFreePaper(statusLabel(book.status)),
                        style: _caption(colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _status(BuildContext context, Book? selected) {
    final colors = Theme.of(context).colorScheme;
    final failed = _phase == _WritePhase.failed;
    final done = _phase == _WritePhase.done;
    final draft = _draft!;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppTokens.space32,
        done ? AppTokens.nfcSuccessTop : AppTokens.space48,
        AppTokens.space32,
        AppTokens.space24,
      ),
      children: [
        if (done)
          Center(
            child: CircleAvatar(
              radius: AppTokens.space48,
              backgroundColor: colors.primaryContainer,
              child: Icon(
                Symbols.check_circle_rounded,
                fill: 1,
                size: AppTokens.space48,
                color: colors.primary,
              ),
            ),
          )
        else
          Center(child: _PhoneArtwork(phase: _phase)),
        SizedBox(height: done ? AppTokens.space24 : AppTokens.space32),
        Text(
          switch (_phase) {
            _WritePhase.waiting => AppStrings.nfcTapBlank,
            _WritePhase.writing => AppStrings.nfcWriting,
            _WritePhase.failed => AppStrings.nfcWriteErrorTitle,
            _WritePhase.done => AppStrings.nfcWritten(_bookTitle),
            _WritePhase.choose => '',
          },
          textAlign: TextAlign.center,
          style: TextStyle(
            color: failed ? colors.error : colors.onSurface,
            fontSize: AppTokens.nfcTitleSize,
            fontWeight: FontWeight.w600,
            height: 26 / 19,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: AppTokens.space8),
        if (done)
          Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Row(
              children: [
                if (selected != null && _bookTitle == selected.title)
                  Stack(
                    children: [
                      ExcludeSemantics(
                        child: BookCover(
                          selected.draft,
                          width: AppTokens.nfcSmallCoverWidth,
                          height: AppTokens.nfcSmallCoverHeight,
                          readingLayout: true,
                          placeholderColor:
                              selected.draft.genreIds.contains('philosophy')
                              ? AppTokens.nfcCoverTeal
                              : null,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: AppTokens.space4,
                        child: SvgPicture.asset(
                          'assets/figma/nfc-small-ribbon.svg',
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  )
                else
                  Icon(Symbols.nfc_rounded, color: colors.primary),
                const SizedBox(width: AppTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(draft.label, style: _labelStyle(colors.onSurface)),
                      Text(
                        AppStrings.nfcSourceDate(draft.id, AppStrings.nfcSelf),
                        style: _caption(colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Text(
            failed
                ? (_error ?? AppStrings.nfcRetrySave)
                : _phase == _WritePhase.writing
                ? AppStrings.nfcWritingDetail
                : AppStrings.nfcTapDetail(draft.label, draft.bookTitle),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: AppTokens.space16,
              height: 24 / 16,
              letterSpacing: 0,
            ),
          ),
      ],
    );
  }

  TextStyle _labelStyle(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.nfcBodySize,
    fontWeight: FontWeight.w500,
    height: 20 / 14,
    letterSpacing: 0,
  );
  TextStyle _caption(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.space12,
    fontWeight: FontWeight.w500,
    height: 16 / 12,
    letterSpacing: 0,
  );
}

class _PhoneArtwork extends StatelessWidget {
  const _PhoneArtwork({required this.phase});
  final _WritePhase phase;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final failed = phase == _WritePhase.failed;
    return ExcludeSemantics(
      child: SizedBox(
        width: 200,
        height: 220,
        child: Stack(
          children: [
            Positioned(
              left: 88,
              top: 96,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: failed
                      ? AppTokens.nfcDangerSoft
                      : AppTokens.nfcLampSoft,
                  border: Border.all(
                    color: failed ? colors.error : colors.secondary,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Icon(
                  Symbols.nfc_rounded,
                  size: AppTokens.nfcSmallCoverWidth,
                  color: failed ? colors.error : AppTokens.nfcLampInk,
                ),
              ),
            ),
            Positioned(
              left: 24,
              top: 0,
              child: phase == _WritePhase.writing
                  ? SvgPicture.asset('assets/figma/nfc-write-phone.svg')
                  : Container(
                      width: 112,
                      height: 200,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.onSurface, width: 3),
                        borderRadius: BorderRadius.circular(AppTokens.space20),
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Container(
                          margin: const EdgeInsets.only(top: 9),
                          width: 28,
                          height: 6,
                          decoration: BoxDecoration(
                            color: colors.outlineVariant,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
            ),
            if (phase == _WritePhase.waiting) ...[
              Positioned(
                left: 118,
                top: 126,
                child: SvgPicture.asset(
                  'assets/figma/nfc-write-wave-inner.svg',
                ),
              ),
              Positioned(
                left: 106,
                top: 114,
                child: SvgPicture.asset(
                  'assets/figma/nfc-write-wave-outer.svg',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
