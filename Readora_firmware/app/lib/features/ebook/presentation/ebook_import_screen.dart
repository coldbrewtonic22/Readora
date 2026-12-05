import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../data/ebook_repository.dart';
import '../domain/ebook.dart';

class EbookImportScreen extends ConsumerStatefulWidget {
  const EbookImportScreen({super.key});

  @override
  ConsumerState<EbookImportScreen> createState() => _EbookImportScreenState();
}

class _EbookImportScreenState extends ConsumerState<EbookImportScreen> {
  final _title = TextEditingController();
  final _authors = TextEditingController();
  final _form = GlobalKey<FormState>();
  EbookDocument? _file;
  EbookRepository? _repository;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    final candidate = _file;
    if (!_busy && candidate != null) {
      unawaited(_repository!.discard(candidate).catchError((Object _) {}));
    }
    _title.dispose();
    _authors.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final repository = ref.read(ebookRepositoryProvider);
    _repository = repository;
    try {
      final picked = await repository.pick();
      if (picked == null) return;
      if (!mounted) {
        await repository.discard(picked);
        return;
      }
      if (_file case final previous?) await repository.discard(previous);
      if (!mounted) {
        await repository.discard(picked);
        return;
      }
      setState(() {
        _file = picked;
        _title.text = picked.title;
        _authors.text = picked.authors.join(', ');
      });
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.ebookFileError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final file = _file!;
    final books = ref.read(booksRepositoryProvider);
    final repository = _repository!;
    final draft = BookDraft(
      title: _title.text.trim(),
      authors: _authors.text
          .split(',')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .take(20)
          .toList(),
      format: BookFormat.ebook,
      pageCount: file.isPdf ? file.pageCount : null,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    String? id;
    try {
      id = await books.create(draft);
      await repository.attach(id, file, resetPosition: true);
      _file = null;
      if (mounted) context.go('/books/${Uri.encodeComponent(id)}');
    } on Exception {
      if (id != null) {
        // Preserve the created book so the owner can attach the file again.
        if (mounted) context.go('/books/${Uri.encodeComponent(id)}');
      } else if (mounted) {
        setState(() => _error = AppStrings.ebookUnavailable);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      } else if (_file != null) {
        await repository.discard(file);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    final colors = Theme.of(context).colorScheme;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      borderSide: BorderSide.none,
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            file == null ? AppStrings.ebookImport : AppStrings.ebookConfirm,
          ),
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(AppTokens.space16),
            children: [
              if (_busy) const LinearProgressIndicator(),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space16),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (file == null) ...[
                const Text(
                  AppStrings.ebookDeviceFile,
                  style: AppTokens.screenTitle,
                ),
                const SizedBox(height: AppTokens.space16),
                ReadoraPanel(
                  children: [
                    ReadoraPanelItem(
                      title: AppStrings.ebookPick,
                      description: AppStrings.ebookImportHint,
                      onTap: _busy ? null : _pick,
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    BookCover(
                      BookDraft(title: file.title, authors: file.authors),
                      width: AppTokens.nfcSmallCoverWidth,
                      height: AppTokens.nfcSmallCoverHeight,
                      readingLayout: true,
                    ),
                    const SizedBox(width: AppTokens.space8),
                    Expanded(
                      child: ReadoraPanelItem(
                        title: file.title,
                        description: file.type.name.toUpperCase(),
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.ebookPick,
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(Symbols.upload_file_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space16),
                const Text(AppStrings.ebookTitle, style: AppTokens.buttonLabel),
                const SizedBox(height: AppTokens.space8),
                TextFormField(
                  controller: _title,
                  enabled: !_busy,
                  maxLength: 256,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colors.surfaceContainerHighest,
                    border: inputBorder,
                    counterText: '',
                    hintText: AppStrings.ebookTitle,
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? AppStrings.ebookTitle
                      : null,
                ),
                const SizedBox(height: AppTokens.space16),
                const Text(
                  AppStrings.ebookAuthor,
                  style: AppTokens.buttonLabel,
                ),
                const SizedBox(height: AppTokens.space8),
                TextFormField(
                  controller: _authors,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: colors.surfaceContainerHighest,
                    border: inputBorder,
                    hintText: AppStrings.ebookAuthor,
                  ),
                ),
                const SizedBox(height: AppTokens.space16),
                ReadoraPanel(
                  children: const [
                    ReadoraPanelItem(
                      title: AppStrings.ebookDeviceFile,
                      description: AppStrings.ebookDeviceFileHint,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: ReadoraFooter(
          child: FilledButton(
            onPressed: _busy
                ? null
                : file == null
                ? _pick
                : _save,
            child: Text(
              file == null ? AppStrings.ebookPick : AppStrings.communityAddBook,
            ),
          ),
        ),
      ),
    );
  }
}
