import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/features/books/data/genres_repository.dart'
    show genresProvider;

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/isbn.dart';
import '../../auth/application/auth_providers.dart';
import '../../offline/application/library_outbox.dart';
import '../application/books_providers.dart';
import '../data/books_repository.dart';

import 'package:readora/features/lookup/data/book_lookup.dart';

import '../domain/book.dart';
import '../domain/book_genres.dart';
import 'book_visuals.dart';

class BookFormScreen extends ConsumerStatefulWidget {
  const BookFormScreen({super.key, this.draft, this.previous});
  final Book? previous;
  final BookDraft? draft;

  @override
  ConsumerState<BookFormScreen> createState() => _BookFormScreenState();
}

class _BookFormScreenState extends ConsumerState<BookFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late final List<String> _authors;
  late final Set<String> _genres;
  late BookFormat _format;
  BookStatus _status = BookStatus.want;
  bool _saving = false;
  bool _datesChanged = false;
  DateTime? _start, _end;
  bool get _terminal =>
      _status == BookStatus.finished || _status == BookStatus.abandoned;
  BookDraft get _initial =>
      widget.previous?.draft ?? widget.draft ?? const BookDraft(title: '');

  @override
  void initState() {
    super.initState();
    _authors = _initial.authors.toList();
    _genres = _initial.genreIds.toSet();
    _format = _initial.format;
    _status = widget.previous?.status ?? BookStatus.want;
    _start = widget.previous?.startedAt;
    _end = widget.previous?.finishedAt ?? widget.previous?.abandonedAt;
    _fields = {
      for (final entry in <String, String?>{
        'Tên sách': _initial.title,
        'Tên gốc': _initial.originalTitle,
        'ISBN': _initial.isbn13,
        'Số trang': _initial.pageCount?.toString(),
        'Năm': _initial.publishedYear?.toString(),
        'Nhà xuất bản': _initial.publisher,
        'Mô tả': _initial.description,
      }.entries)
        entry.key: TextEditingController(text: entry.value),
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _value(String name) {
    final text = _fields[name]!.text.trim();
    return text.isEmpty ? null : text;
  }

  BookDraft _draft() => BookDraft(
    title: _value('Tên sách') ?? '',
    originalTitle: _value('Tên gốc'),
    authors: List.of(_authors),
    isbn13: normalizeIsbn(_value('ISBN') ?? ''),
    coverUrl: _initial.coverUrl,
    pageCount: int.tryParse(_value('Số trang') ?? ''),
    publishedYear: int.tryParse(_value('Năm') ?? ''),
    publisher: _value('Nhà xuất bản'),
    description: _value('Mô tả'),
    language: _initial.language,
    genreIds: _genres.toList(),
    format: _format,
    source: _initial.source,
    audio: _initial.audio,
    readingDates: _datesChanged
        ? (status: _status, start: _start, end: _end)
        : null,
  );

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final draft = _draft();
      final uid = ref.read(currentUidProvider);
      final lookup = ref.read(bookLookupServiceProvider);
      final previous = widget.previous;
      final queue = ref.read(libraryOutboxProvider);
      final books = ref.read(booksRepositoryProvider);
      if (previous == null &&
          queue != null &&
          books is FirestoreBooksRepository) {
        if (draft.isbn13 case final isbn?) {
          final visible = ref.read(booksStreamProvider).value ?? const [];
          if (visible.any((book) => book.isbn13 == isbn)) {
            throw const AppException(AppStrings.duplicateBook);
          }
        }
        final synced = await saveBookWithOutbox(queue, books, draft, _status);
        if (!synced && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(AppStrings.librarySavedLocally)),
          );
        }
      } else if (previous == null) {
        await books.create(draft, status: _status);
      } else {
        await ref
            .read(booksRepositoryProvider)
            .updateMetadata(previous.id, draft);
      }
      if (uid != null) unawaited(_cache(lookup, draft, uid));
      if (mounted) context.pop(_status);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppException
                  ? error.message
                  : 'Chưa lưu được sách. Hãy thử lại.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cache(
    BookLookupService service,
    BookDraft draft,
    String uid,
  ) async {
    try {
      await service.cacheToCatalog(draft, uid);
    } on Exception catch (error) {
      debugPrint('Catalog cache failed: ${error.runtimeType}');
    }
  }

  Future<void> _pickReadingDate({required bool start}) async {
    final now = DateTime.now();
    final selected = start ? _start : _end;
    final first = DateTime(1900);
    final date = await showDatePicker(
      context: context,
      initialDate:
          selected == null || selected.isAfter(now) || selected.isBefore(first)
          ? now
          : selected,
      firstDate: first,
      lastDate: now,
    );
    if (!mounted || date == null) return;
    setState(() {
      _datesChanged = true;
      if (start) {
        _start = date;
      } else {
        _end = date;
      }
    });
  }

  Widget _readingDateField(
    String label,
    DateTime? date, {
    required bool start,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Symbols.calendar_today_rounded),
      title: Text(label),
      trailing: Text(
        date == null
            ? AppStrings.bookChooseReadingDate
            : MaterialLocalizations.of(context).formatCompactDate(date),
        style: TextStyle(color: Theme.of(context).colorScheme.primary),
      ),
      onTap: () => _pickReadingDate(start: start),
    );
  }

  Future<void> _addAuthor() async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Thêm tác giả'),
        content: TextField(
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Tên tác giả'),
          onChanged: (value) => name = value.trim(),
          onSubmitted: (_) => dialog.pop(name),
        ),
        actions: [
          TextButton(onPressed: () => dialog.pop(), child: const Text('Huỷ')),
          FilledButton(
            onPressed: () => dialog.pop(name),
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
    if (mounted &&
        result != null &&
        result.isNotEmpty &&
        !_authors.contains(result)) {
      setState(() => _authors.add(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final changes = ref.watch(genresProvider).value;
    final genreOptions = changes == null || changes.isEmpty
        ? bookGenres
        : {
            for (final item in changes)
              if (item.active) item.id: item.name,
          };
    final colors = Theme.of(context).colorScheme;
    final source = sourceLabel(_initial.source);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: const Text(
          'Thông tin sách',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Symbols.check, size: 20),
            label: Text(_saving ? 'Đang lưu…' : 'Lưu sách'),
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (source != null) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Symbols.check_circle,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Điền sẵn từ $source',
                          style: TextStyle(
                            fontSize: 12,
                            height: 16 / 12,
                            fontWeight: FontWeight.w500,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCover(
                  _draft(),
                  width: 72,
                  height: 108,
                  readingLayout: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    children: [
                      _field(
                        'Tên sách',
                        hint: 'Bắt buộc',
                        maxLength: 256,
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Nhập tên sách'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      _field('Tên gốc', maxLength: 256),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _label('Tác giả'),
            Wrap(
              spacing: 8,
              runSpacing: 2,
              children: [
                for (final author in _authors)
                  FilterChip(
                    label: Text(author),
                    selected: true,
                    showCheckmark: true,
                    selectedColor: colors.primaryContainer,
                    shape: const StadiumBorder(),
                    side: BorderSide.none,
                    onSelected: (_) => setState(() => _authors.remove(author)),
                  ),
                if (_authors.length < 20) _pill('+ Thêm', false, _addAuthor),
              ],
            ),
            const SizedBox(height: 16),
            _field(
              'ISBN',
              hint: 'ISBN-10 hoặc ISBN-13',
              maxLength: 24,
              validator: (value) =>
                  value != null &&
                      value.trim().isNotEmpty &&
                      normalizeIsbn(value) == null
                  ? 'ISBN không hợp lệ'
                  : null,
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    'Số trang',
                    numeric: true,
                    validator: (value) => _validInt(value, 1, 100000),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    'Năm',
                    numeric: true,
                    validator: (value) =>
                        _validInt(value, 1, DateTime.now().year + 1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _field('Nhà xuất bản', maxLength: 256),
            const SizedBox(height: 12),
            if (widget.previous == null) ...[
              _label('Định dạng'),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      for (final format in BookFormat.values)
                        Expanded(
                          child: InkWell(
                            onTap: format == BookFormat.audio
                                ? null
                                : () => setState(() => _format = format),
                            borderRadius: BorderRadius.circular(99),
                            child: Container(
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _format == format
                                    ? colors.surface
                                    : null,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                formatLabel(format),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: format == BookFormat.audio
                                      ? colors.onSurfaceVariant
                                      : colors.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _label('Thể loại'),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in genreOptions.entries)
                  _pill(
                    entry.value,
                    _genres.contains(entry.key),
                    () => setState(() {
                      if (!_genres.remove(entry.key)) _genres.add(entry.key);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _label(AppStrings.bookReadingStatus),
            Wrap(
              spacing: AppTokens.space8,
              children: [
                for (final status in BookStatus.values)
                  _pill(statusLabel(status), _status == status, () {
                    if (_status == status) return;
                    setState(() {
                      _status = status;
                      _end = null;
                      _datesChanged = true;
                    });
                  }),
              ],
            ),
            _readingDateField(AppStrings.bookReadingStart, _start, start: true),
            if (_terminal)
              _readingDateField(AppStrings.bookReadingEnd, _end, start: false),
            const SizedBox(height: AppTokens.space8),
            _field('Mô tả', maxLines: 3, maxLength: 12000),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
      ),
    ),
  );

  Widget _field(
    String label, {
    String? hint,
    bool numeric = false,
    int maxLines = 1,
    int? maxLength,
    String? Function(String?)? validator,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextFormField(
          controller: _fields[label],
          validator: validator,
          onChanged: label == 'Tên sách' ? (_) => setState(() {}) : null,
          keyboardType: numeric
              ? TextInputType.number
              : (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
          textInputAction: maxLines == 1 ? TextInputAction.next : null,
          maxLines: maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            isDense: true,
            filled: true,
            fillColor: colors.surfaceContainerHighest,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 15,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
          style: const TextStyle(fontSize: 16, height: 22 / 16),
        ),
      ],
    );
  }

  Widget _pill(String title, bool selected, VoidCallback? action) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(99);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: radius,
        child: InkWell(
          onTap: action,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: selected ? colors.primary : colors.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _validInt(String? value, int min, int max) {
    if (value == null || value.trim().isEmpty) return null;
    final number = int.tryParse(value.trim());
    return number != null && number >= min && number <= max
        ? null
        : 'Nhập số từ $min đến $max';
  }
}
