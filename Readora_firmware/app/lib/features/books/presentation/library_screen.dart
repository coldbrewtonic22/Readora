import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../application/books_providers.dart';
import '../../../core/strings/app_strings.dart';
import '../domain/book.dart';
import '../domain/book_genres.dart';
import 'book_visuals.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  static const _statuses = [
    BookStatus.reading,
    BookStatus.want,
    BookStatus.finished,
    BookStatus.abandoned,
  ];
  BookStatus _status = BookStatus.reading;
  BookFormat? _format;
  String? _genre;
  bool _authorSort = false;
  bool _asGrid = true;
  bool _searching = false;
  String _query = '';

  Future<void> _add(String route) async {
    final saved = await context.push<BookStatus>(route);
    if (mounted && saved != null) {
      setState(() {
        _status = saved;
        _format = null;
        _genre = null;
        _query = '';
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(booksStreamProvider);
    final books = state.value ?? const <Book>[];
    final profile = ref.watch(currentUserProvider).value;
    final initials = (profile?.displayName ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .map((word) => word.characters.first.toUpperCase())
        .take(2)
        .join();
    final colors = Theme.of(context).colorScheme;
    final query = normalizeVi(_query.trim());
    final visible = books.where((book) {
      return book.status == _status &&
          (_format == null || book.format == _format) &&
          (_genre == null || book.draft.genreIds.contains(_genre)) &&
          (query.isEmpty ||
              normalizeVi(book.title).contains(query) ||
              book.authors.any((name) => normalizeVi(name).contains(query)));
    }).toList();
    if (!_authorSort) {
      visible.sort(
        (a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(1900)).compareTo(
          a.updatedAt ?? a.createdAt ?? DateTime(1900),
        ),
      );
    }
    if (_authorSort) {
      visible.sort((left, right) {
        final order = normalizeVi(left.authors.firstOrNull ?? '')
            .compareTo(normalizeVi(right.authors.firstOrNull ?? ''));
        return order == 0
            ? normalizeVi(left.title).compareTo(normalizeVi(right.title))
            : order;
      });
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 16,
        title: _searching
            ? TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration.collapsed(
                  hintText: 'Tìm trong thư viện',
                ),
              )
            : const Text(
                'Thư viện',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Đóng tìm kiếm' : 'Tìm trong thư viện',
            onPressed: () => context.push('/search'),
            icon: Icon(_searching ? Symbols.close : Symbols.search),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16, left: 4),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: initials.isEmpty
                  ? const Icon(Symbols.person, size: 18)
                  : Text(
                      initials,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add-book',
        tooltip: addBook,
        elevation: 5,
        highlightElevation: 0,
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onPressed: () => _add('/books/add'),
        child: const Icon(Symbols.add),
      ),
      body: Column(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            child: SizedBox(
              height: 45,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final status in _statuses)
                    Padding(
                      padding: EdgeInsets.only(
                        right: status == _statuses.last ? 0 : 16,
                      ),
                      child: Semantics(
                        selected: status == _status,
                        child: InkWell(
                          onTap: () => setState(() => _status = status),
                          child: IntrinsicWidth(
                            child: Column(
                              mainAxisSize: MainAxisSize.max,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    '${statusLabel(status)} ${books.where((book) => book.status == status).length}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      letterSpacing: 0,
                                      height: 20 / 14,
                                      fontWeight: FontWeight.w500,
                                      color: status == _status
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (status == _status)
                                  Container(
                                    height: 3,
                                    decoration: BoxDecoration(
                                      color: colors.primary,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(3),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final format in BookFormat.values)
                  _filterChip(
                    formatLabel(format),
                    _format == format,
                    () => setState(
                      () => _format = _format == format ? null : format,
                    ),
                  ),
                for (final entry in bookGenres.entries)
                  _filterChip(
                    entry.value,
                    _genre == entry.key,
                    () => setState(
                      () => _genre = _genre == entry.key ? null : entry.key,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
            child: Row(
              children: [
                Expanded(
                  child: _sortButton(
                    Symbols.sort,
                    'Cập nhật gần nhất',
                    _authorSort,
                    () => setState(() => _authorSort = false),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 24, 0),
                  child: _sortButton(
                    Symbols.group,
                    'Tác giả',
                    !_authorSort,
                    () => context.push('/authors'),
                  ),
                ),

                IconButton(
                  tooltip: _asGrid ? 'Xem dạng danh sách' : 'Xem dạng lưới',
                  onPressed: () => setState(() => _asGrid = !_asGrid),
                  icon: Icon(
                    _asGrid ? Symbols.view_list : Symbols.grid_view,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: state.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(booksStreamProvider),
                  child: const Text('Không tải được thư viện. Thử lại'),
                ),
              ),
              data: (_) {
                if (visible.isEmpty) {
                  return LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        box.maxHeight < 320 ? 16 : 64,
                        24,
                        80,
                      ),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: colors.primaryContainer,
                            child: Icon(
                              Symbols.auto_stories,
                              size: 48,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            query.isEmpty
                                ? emptyLibrary
                                : 'Không tìm thấy sách',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (query.isEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Quét mã ISBN sau bìa sách để thêm nhanh.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                letterSpacing: 0,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.primary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                              ),
                              onPressed: () => _add('/books/scan'),
                              icon: const Icon(
                                Symbols.qr_code_scanner,
                                size: 20,
                              ),
                              label: const Text(scanIsbn),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }
                if (!_asGrid) {
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final book = visible[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: BookCover(
                          book.draft,
                          width: 40,
                          height: 60,
                          readingLayout: true,
                        ),
                        title: Text(book.title, style: bookTitleStyle()),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(book.authors.join(', ')),
                            if (book.pendingSync)
                              Text(
                                book.syncFailed
                                    ? AppStrings.librarySyncFailed
                                    : AppStrings.librarySyncPending,
                              ),
                            const SizedBox(height: 4),
                            LinearProgressIndicator(
                              value: book.draft.pageCount == null
                                  ? 0
                                  : book.currentPage / book.draft.pageCount!,
                              minHeight: 4,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              book.format == BookFormat.audio
                                  ? AppStrings.audioTitle
                                  : AppStrings.bookPages(
                                      book.currentPage,
                                      book.draft.pageCount,
                                      0,
                                    ),
                            ),
                          ],
                        ),
                        onTap: () => context.push('/books/${book.id}'),
                      );
                    },
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 20,
                    childAspectRatio: .51,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final book = visible[index];
                    return InkWell(
                      onTap: () => context.push('/books/${book.id}'),
                      child: LayoutBuilder(
                        builder: (context, box) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BookCover(
                              book.draft,
                              width: box.maxWidth,
                              height: box.maxWidth * 1.5,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              book.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: bookTitleStyle(size: 14),
                            ),
                            Text(
                              book.pendingSync
                                  ? (book.syncFailed
                                        ? AppStrings.librarySyncFailed
                                        : AppStrings.librarySyncPending)
                                  : book.authors.join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String title, bool selected, VoidCallback onTap) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sortButton(
    IconData icon,
    String title,
    bool selected,
    VoidCallback onTap,
  ) {
    final colors = Theme.of(context).colorScheme;
    final ink = selected ? colors.primary : colors.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: ink),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                title,
                style: TextStyle(fontSize: 14, color: ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
