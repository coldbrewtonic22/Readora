import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../../sessions/domain/reading_session.dart';
import '../application/ebook_session.dart';
import '../data/ebook_repository.dart';
import '../domain/ebook.dart';

class EbookReaderScreen extends ConsumerStatefulWidget {
  const EbookReaderScreen({
    super.key,
    required this.bookId,
    this.listen = false,
  });

  final String bookId;
  final bool listen;

  @override
  ConsumerState<EbookReaderScreen> createState() => _EbookReaderScreenState();
}

class _EbookReaderScreenState extends ConsumerState<EbookReaderScreen> {
  EbookRepository? _repository;
  EbookSession? _session;
  EbookDocument? _document;
  Book? _book;
  late final AppLifecycleListener _lifecycle;
  EbookPosition _position = (section: 0, paragraph: 0);
  Future<Uint8List>? _page;
  List<String> _speech = const [];
  bool _busy = true;
  bool _listening = false;
  bool _playing = false;
  bool _missingVoice = false;
  double _size = 1;
  double _rate = 1;
  int _speechGeneration = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_playing) {
          unawaited(_pause().catchError((Object _) {}));
        } else if (!_listening) {
          unawaited(_session?.pause().catchError((Object _) {}));
        }
      },
      onShow: () {
        if (!_listening) {
          unawaited(_session?.resume().catchError((Object _) {}));
        }
      },
    );
    unawaited(_open());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _speechGeneration++;
    if (_listening) unawaited(_repository?.stop().catchError((Object _) {}));
    unawaited(
      _session
          ?.close(_position.section, _position.paragraph, rate: _rate)
          .catchError((Object _) {}),
    );
    super.dispose();
  }

  Future<void> _open() async {
    try {
      _repository = ref.read(ebookRepositoryProvider);
      _book = await ref.read(booksRepositoryProvider).getById(widget.bookId);
      if (!mounted) return;
      final book = _book;
      if (book == null || book.format != BookFormat.ebook) {
        throw const AppException(AppStrings.ebookUnavailable);
      }
      _session = ref.read(ebookSessionFactoryProvider)(book);
      final document = await _repository!.open(book.id);
      if (!mounted) return;
      if (document != null) await _loadDocument(document);
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.ebookFileError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadDocument(EbookDocument document) async {
    final position = await _repository!.readPosition(widget.bookId);
    if (!mounted) return;
    final section = position.section.clamp(0, document.length - 1);
    final paragraph = document.isPdf
        ? position.paragraph
        : position.paragraph.clamp(
            0,
            (document.sections[section].paragraphs.length - 1).clamp(
              0,
              1 << 30,
            ),
          );
    setState(() {
      _document = document;
      _position = (section: section, paragraph: paragraph);
      _error = null;
      _refreshPage();
    });
    if (widget.listen) {
      await _enterListening();
      return;
    }
    await _session!.begin(SessionKind.read, section, paragraph);
  }

  void _refreshPage() {
    final document = _document;
    _page = document != null && document.isPdf
        ? _repository!.render(document, _position.section)
        : null;
  }

  Future<void> _action(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _missingVoice = false;
    });
    try {
      await work();
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.ebookUnavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _relink() => _action(() async {
    final repository = _repository!;
    final candidate = await repository.pick();
    if (candidate == null) return;
    try {
      if (!mounted) return;
      final replace = await repository.wouldReplace(widget.bookId, candidate);
      if (!mounted) return;
      if (replace) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text(AppStrings.ebookRelink),
            content: const Text(AppStrings.ebookReplace),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(AppStrings.v2Cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(AppStrings.v2Confirm),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      final document = await repository.attach(
        widget.bookId,
        candidate,
        resetPosition: replace,
      );
      if (mounted) await _loadDocument(document);
    } finally {
      await repository.discard(candidate);
    }
  });

  Future<void> _move(int section, int paragraph) async {
    if (!mounted) return;
    setState(() {
      final changedSection = section != _position.section;
      _position = (section: section, paragraph: paragraph);
      if (changedSection) _refreshPage();
    });
    await _repository!.savePosition(widget.bookId, _position);
  }

  Future<void> _enterListening() async {
    final repository = _repository!;
    final speech = await repository.text(_document!, _position.section);
    if (!mounted) return;
    if (speech.isEmpty) throw const AppException(AppStrings.ebookNoText);
    if (!await repository.prepareVoice()) {
      if (mounted) setState(() => _missingVoice = true);
      throw const AppException(AppStrings.ebookNoVoice);
    }
    if (!mounted) return;
    await _session!.begin(
      SessionKind.listen,
      _position.section,
      _position.paragraph,
    );
    if (!mounted) return;
    setState(() {
      _speech = speech;
      _listening = true;
    });
    await _move(
      _position.section,
      _position.paragraph.clamp(0, speech.length - 1),
    );
    if (mounted) _play();
  }

  void _play() {
    final generation = ++_speechGeneration;
    setState(() => _playing = true);
    unawaited(_runSpeech(generation));
  }

  Future<void> _runSpeech(int generation) async {
    try {
      while (mounted && _playing && generation == _speechGeneration) {
        final completed = await _repository!.speak(
          _speech[_position.paragraph],
          _rate,
        );
        if (!mounted || generation != _speechGeneration) return;
        if (!completed) {
          throw const AppException(AppStrings.ebookUnavailable);
        }
        final next = _position.paragraph + 1;
        if (next < _speech.length) {
          await _move(_position.section, next);
          continue;
        }
        final section = _position.section + 1;
        if (section >= _document!.length) break;
        final text = await _repository!.text(_document!, section);
        if (!mounted || generation != _speechGeneration) return;
        if (text.isEmpty) break;
        _speech = text;
        await _move(section, 0);
      }
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.ebookUnavailable);
    }
    if (mounted && generation == _speechGeneration) {
      setState(() => _playing = false);
      await _session!.pause().catchError((Object _) {});
    }
  }

  Future<void> _pause() async {
    _speechGeneration++;
    if (mounted) setState(() => _playing = false);
    await _repository!.stop();
    await _session!.pause();
  }

  Future<void> _returnToReading() => _action(() async {
    await _pause();
    await _session!.begin(
      SessionKind.read,
      _position.section,
      _position.paragraph,
    );
    if (mounted) setState(() => _listening = false);
  });

  Future<void> _stepSpeech(int offset) => _action(() async {
    final resume = _playing;
    await _pause();
    final section = _position.section;
    final index = _position.paragraph + offset;
    if (index >= 0 && index < _speech.length) {
      await _move(section, index);
    } else {
      final adjacent = section + offset;
      if (adjacent >= 0 && adjacent < _document!.length) {
        final speech = await _repository!.text(_document!, adjacent);
        if (speech.isEmpty) throw const AppException(AppStrings.ebookNoText);
        _speech = speech;
        await _move(adjacent, offset < 0 ? speech.length - 1 : 0);
      }
    }
    if (resume && mounted) {
      await _session!.resume();
      if (mounted) _play();
    }
  });

  Future<void> _contents() async {
    final document = _document!;
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView.builder(
        itemCount: document.length,
        itemBuilder: (context, index) => ListTile(
          title: Text(_sectionName(document, index)),
          selected: index == _position.section,
          onTap: () => Navigator.pop(context, index),
        ),
      ),
    );
    if (mounted && selected != null) {
      await _action(() => _move(selected, 0));
    }
  }

  String _sectionName(EbookDocument document, int section) {
    if (document.isPdf) {
      return AppStrings.ebookPage(section + 1, document.length);
    }
    final title = document.sections[section].title;
    return title.isEmpty ? AppStrings.ebookChapter(section + 1) : title;
  }

  @override
  Widget build(BuildContext context) {
    if (!_listening) return _screen(context);
    final theme = AppTheme.dark;
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: AppTokens.readingNight,
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: AppTokens.readingNight,
        ),
      ),
      child: Builder(builder: _screen),
    );
  }

  Widget _screen(BuildContext context) {
    final document = _document;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _listening
              ? AppStrings.ebookListenTitle
              : _book?.title ?? AppStrings.ebookRead,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.space16),
              child: Text(error, style: TextStyle(color: colors.error)),
            ),
          if (_missingVoice)
            OutlinedButton(
              onPressed: () => _action(_repository!.voiceSettings),
              child: const Text(AppStrings.ebookInstallVoice),
            ),
          if (document == null && !_busy && _book != null) ...[
            const Text(AppStrings.ebookMissing),
            FilledButton(
              onPressed: _relink,
              child: const Text(AppStrings.ebookRelink),
            ),
          ],
          if (document != null && _listening) _listenView(document),
          if (document != null && !_listening) ...[
            Wrap(
              spacing: AppTokens.space8,
              children: [
                TextButton(
                  onPressed: _busy ? null : _contents,
                  child: const Text(AppStrings.ebookContents),
                ),
                if (!document.isPdf)
                  TextButton(
                    onPressed: () =>
                        setState(() => _size = _size >= 1.5 ? 1 : _size + 0.25),
                    child: const Text(AppStrings.ebookFont),
                  ),
              ],
            ),
            const SizedBox(height: AppTokens.space16),
            Text(
              _sectionName(document, _position.section),
              style: document.isPdf
                  ? AppTokens.panelTitle
                  : bookTitleStyle(size: 30),
            ),
            const Divider(height: AppTokens.space24),
            if (document.isPdf)
              FutureBuilder<Uint8List>(
                key: ValueKey(_position.section),
                future: _page,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text(AppStrings.ebookFileError);
                  }
                  if (snapshot.data case final image?) {
                    return ReadoraPanel(
                      children: [
                        InteractiveViewer(
                          child: Image.memory(image, fit: BoxFit.contain),
                        ),
                      ],
                    );
                  }
                  return const Center(child: CircularProgressIndicator());
                },
              )
            else ...[
              Text(
                document.sections[_position.section].paragraphs[_position
                    .paragraph],
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontSize: AppTokens.quoteItalic.fontSize! * _size,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: AppTokens.space16),
              Text(
                AppStrings.ebookParagraph(
                  _position.paragraph + 1,
                  document.sections[_position.section].paragraphs.length,
                ),
              ),
            ],
            _pageNavigation(document),
          ],
        ],
      ),
      bottomNavigationBar: document == null
          ? null
          : ReadoraFooter(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: _listening
                        ? FilledButton.styleFrom(
                            backgroundColor: AppTokens.lamp,
                            foregroundColor: AppTokens.readingNight,
                          )
                        : null,
                    onPressed: _busy
                        ? null
                        : _listening
                        ? () => _action(() async {
                            if (_playing) {
                              await _pause();
                            } else {
                              await _session!.resume();
                              if (mounted) _play();
                            }
                          })
                        : () => _action(_enterListening),
                    child: Text(
                      _listening
                          ? _playing
                                ? AppStrings.ebookPause
                                : AppStrings.ebookResume
                          : AppStrings.ebookListenHere,
                    ),
                  ),
                  if (_listening) ...[
                    const SizedBox(height: AppTokens.space12),
                    OutlinedButton(
                      onPressed: _busy ? null : _returnToReading,
                      child: const Text(AppStrings.ebookReadHere),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _listenView(EbookDocument document) {
    final book = _book!;
    return Column(
      children: [
        Center(
          child: BookCover(
            book.draft,
            width: 120,
            height: 180,
            readingLayout: true,
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        Text(
          book.title,
          style: bookTitleStyle(size: 30),
          textAlign: TextAlign.center,
        ),
        Text(book.authors.join(', '), textAlign: TextAlign.center),
        const SizedBox(height: AppTokens.space16),
        Card(
          color: AppTokens.readingNightSurface,
          child: ListTile(
            title: Text(
              '${_sectionName(document, _position.section)} · ${AppStrings.ebookParagraph(_position.paragraph + 1, _speech.length)}',
            ),
            subtitle: const Text(AppStrings.ebookSystemVoice),
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _stepSpeech(-1),
                child: const Text(AppStrings.ebookPrevious),
              ),
            ),
            const SizedBox(width: AppTokens.space8),
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _stepSpeech(1),
                child: const Text(AppStrings.ebookNext),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space16),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () =>
                    setState(() => _rate = _rate >= 1.75 ? 0.75 : _rate + 0.25),
          child: Text(AppStrings.ebookRate(_rate)),
        ),
      ],
    );
  }

  Widget _pageNavigation(EbookDocument document) {
    final section = _position.section;
    final paragraph = _position.paragraph;
    final count = document.isPdf
        ? 1
        : document.sections[section].paragraphs.length;
    final previous = section > 0 || paragraph > 0;
    final next = section < document.length - 1 || paragraph < count - 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: document.isPdf
              ? AppStrings.ebookPreviousPage
              : AppStrings.ebookPrevious,
          icon: const Icon(Symbols.arrow_back),
          onPressed: _busy || !previous
              ? null
              : () => _action(() {
                  if (paragraph > 0 && !document.isPdf) {
                    return _move(section, paragraph - 1);
                  }
                  if (section == 0) return _move(section, 0);
                  final last = document.isPdf
                      ? 0
                      : document.sections[section - 1].paragraphs.length - 1;
                  return _move(section - 1, last);
                }),
        ),
        IconButton(
          tooltip: document.isPdf
              ? AppStrings.ebookNextPage
              : AppStrings.ebookNext,
          icon: const Icon(Symbols.arrow_forward),
          onPressed: _busy || !next
              ? null
              : () => _action(
                  () => paragraph < count - 1
                      ? _move(section, paragraph + 1)
                      : _move(section + 1, 0),
                ),
        ),
      ],
    );
  }
}
