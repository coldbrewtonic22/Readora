import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/features/lookup/data/book_lookup.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../domain/book.dart';
import 'book_visuals.dart';

class AddBookScreen extends ConsumerStatefulWidget {
  const AddBookScreen({super.key});

  @override
  ConsumerState<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends ConsumerState<AddBookScreen> {
  final _input = TextEditingController();
  Timer? _debounce;
  List<BookDraft>? _results;
  int _request = 0;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onQuery(String value, {bool immediate = false}) {
    _debounce?.cancel();
    final request = ++_request;
    final query = value.trim();
    setState(() {
      _loading = query.length >= 2;
      _error = null;
      _results = null;
    });
    if (query.length < 2) return;
    if (immediate) {
      unawaited(_search(query, request));
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 450),
        () => _search(query, request),
      );
    }
  }

  Future<void> _search(String query, int request) async {
    final lookup = ref.read(bookLookupServiceProvider);
    try {
      var results = await lookup.search('intitle:$query');
      if (!mounted || request != _request) return;
      if (results.isEmpty) {
        results = await lookup.search('inauthor:$query');
      }
      if (!mounted || request != _request) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } on AppException catch (error) {
      final needsKey =
          !lookup.hasGoogleBooksApiKey &&
          (error.code == '429' || error.code == '403');
      _showError(
        request,
        needsKey
            ? '${error.message}\n${AppStrings.googleBooksApiKeySetup}'
            : error.message,
      );
    } on Exception {
      _showError(request, AppStrings.bookLookupUnavailable);
    }
  }

  void _showError(int request, String message) {
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  Future<void> _next(String path, {BookDraft? draft}) async {
    final status = await context.push<BookStatus>(path, extra: draft);
    if (mounted && status != null) context.pop(status);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final results = _results;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: const Text(
          addBook,
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _option(
            Symbols.upload_file,
            AppStrings.ebookImport,
            AppStrings.ebookImportHint,
            () => context.push('/ebook/import'),
          ),
          const SizedBox(height: AppTokens.space8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _option(
                  Symbols.qr_code_scanner,
                  scanIsbn,
                  'Nhanh nhất',
                  () => _next('/books/scan'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _option(
                  Symbols.search,
                  'Tìm theo tên',
                  'Google Books',
                  () => FocusScope.of(context).requestFocus(_searchFocus),
                  selected: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _option(
                  Symbols.edit,
                  'Nhập tay',
                  'Tự điền thông tin',
                  () => _next('/books/form'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _option(
                  Symbols.headphones,
                  'Sách nói',
                  'LibriVox hoặc file',
                  _audioOptions,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _input,
            focusNode: _searchFocus,
            textInputAction: TextInputAction.search,
            onChanged: _onQuery,
            onSubmitted: (value) => _onQuery(value, immediate: true),
            decoration: InputDecoration(
              hintText: AppStrings.bookLookupSearchHint,
              prefixIcon: const Icon(Symbols.search, size: 21),
              suffixIcon: _input.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xoá tìm kiếm',
                      icon: const Icon(Symbols.close, size: 20),
                      onPressed: () {
                        _input.clear();
                        _onQuery('');
                      },
                    ),
              filled: true,
              fillColor: colors.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (_loading) const LinearProgressIndicator(),
          if (_error case final message?) ...[
            Text(message),
            TextButton(
              onPressed: () => _onQuery(_input.text, immediate: true),
              child: const Text(AppStrings.retry),
            ),
          ],
          if (results?.isEmpty == true)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Không tìm thấy sách'),
            ),
          if (results?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${results!.length} kết quả từ Google Books',
                style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
              ),
            ),
          if (results != null)
            for (final draft in results)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    BookCover(
                      draft,
                      width: 40,
                      height: 60,
                      readingLayout: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            draft.title,
                            style: bookTitleStyle(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (draft.authors.isNotEmpty)
                            Text(
                              draft.authors.join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          Text(
                            [
                              if (draft.publishedYear != null)
                                '${draft.publishedYear}',
                              if (draft.publisher?.isNotEmpty == true)
                                draft.publisher!,
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Thêm ${draft.title}',
                      onPressed: () => _next('/books/form', draft: draft),
                      icon: const Icon(Symbols.add),
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          Text(
            'Không thấy sách? Quét mã ISBN hoặc nhập tay — dữ liệu sẽ được lưu vào danh mục chung.',
            style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  final _searchFocus = FocusNode();

  Widget _option(
    IconData icon,
    String title,
    String hint,
    VoidCallback action, {
    bool selected = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(14);
    return Material(
      color: selected ? colors.primaryContainer : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? BorderSide.none
            : BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: action,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: colors.primary, size: 24),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (selected)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 16,
                            height: 22 / 16,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      )
                    else
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          height: 22 / 16,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    Text(
                      hint,
                      style: TextStyle(
                        fontSize: 12,
                        height: 16 / 12,
                        fontWeight: FontWeight.w500,
                        color: selected
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _audioOptions() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheet) => SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(24, 0, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              AppStrings.bookAudioOptions,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            _audioOption(
              sheet,
              Symbols.travel_explore_rounded,
              AppStrings.audioDiscover,
              AppStrings.bookLibrivoxDetail,
              '/audio/discover',
            ),
            const SizedBox(height: 12),
            _audioOption(
              sheet,
              Symbols.library_music_rounded,
              AppStrings.audioLocal,
              AppStrings.bookLocalDetail,
              '/audio/local',
            ),
          ],
        ),
      ),
    );
  }

  Widget _audioOption(
    BuildContext sheet,
    IconData icon,
    String title,
    String detail,
    String route,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      color: colors.surface,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.pop(sheet);
          context.push(route);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.primary,
                child: Icon(icon, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Symbols.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
