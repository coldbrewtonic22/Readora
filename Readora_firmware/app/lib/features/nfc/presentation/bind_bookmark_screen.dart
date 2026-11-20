import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/tag_router.dart';

class BindBookmarkScreen extends ConsumerStatefulWidget {
  const BindBookmarkScreen({required this.tagId, super.key});

  final String tagId;

  @override
  ConsumerState<BindBookmarkScreen> createState() => _BindBookmarkScreenState();
}

class _BindBookmarkScreenState extends ConsumerState<BindBookmarkScreen> {
  String? _selection;
  String _query = '';
  bool _saving = false;
  String? _error;

  static const _order = [
    BookStatus.reading,
    BookStatus.want,
    BookStatus.finished,
    BookStatus.abandoned,
  ];

  Future<void> _save(String bookId) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(bookmarkActionsProvider).bind(widget.tagId, bookId);
      if (!mounted) return;
      ref.invalidate(tagRouteProvider(widget.tagId));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(AppStrings.nfcBindSaved)));
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _error = error is AppException
              ? error.message
              : AppStrings.nfcWriteFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tag = ref.watch(tagRouteProvider(widget.tagId));
    final route = tag.value;
    final allowed = route is Bound || route is Unbound;
    final books = allowed
        ? ref.watch(booksStreamProvider)
        : const AsyncData(<Book>[]);
    final selected = _selection ?? (route is Bound ? route.book.id : null);
    final paper = (books.value ?? const <Book>[]).where(
      (book) => book.format == BookFormat.paper,
    );
    final query = normalizeVi(_query.trim());
    final visible = paper.where(
      (book) =>
          query.isEmpty ||
          normalizeVi(book.title).contains(query) ||
          book.authors.any((author) => normalizeVi(author).contains(query)),
    );
    final name = switch (route) {
      Bound(:final label) ||
      Unbound(:final label) => label ?? AppStrings.nfcBookmark,
      _ => AppStrings.nfcBookmark,
    };

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: const Text(
          AppStrings.nfcBindTitle,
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
          child: FilledButton.icon(
            onPressed:
                allowed && !_saving && paper.any((book) => book.id == selected)
                ? () => _save(selected!)
                : null,
            icon: _saving
                ? const SizedBox.square(
                    dimension: AppTokens.space16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Symbols.check),
            label: const Text(AppStrings.nfcSave),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space24,
        ),
        children: [
          if (tag.isLoading || books.isLoading)
            const LinearProgressIndicator()
          else if (!allowed || tag.hasError || books.hasError) ...[
            Text(_accessMessage(route), textAlign: TextAlign.center),
            if (tag.hasError || books.hasError)
              TextButton(
                onPressed: () {
                  ref.invalidate(tagRouteProvider(widget.tagId));
                  ref.invalidate(booksStreamProvider);
                },
                child: const Text(AppStrings.retry),
              ),
          ] else ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.nfcRowPadding,
                ),
                child: Row(
                  children: [
                    Icon(
                      Symbols.nfc_rounded,
                      color: colors.primary,
                      size: AppTokens.nfcHeaderIcon,
                    ),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: _label(colors.onSurface)),
                          Text(
                            widget.tagId,
                            style: _caption(colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space8),
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: AppStrings.nfcFindPaper,
                filled: true,
                fillColor: colors.surfaceContainerHighest,
                prefixIcon: const Icon(Symbols.search_rounded),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: AppTokens.tapTarget,
                ),
                constraints: const BoxConstraints(
                  minHeight: AppTokens.tapTarget,
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                ),
              ),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: AppTokens.space8),
                child: Text(error, style: TextStyle(color: colors.error)),
              ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppTokens.space24),
                child: Text(
                  query.isEmpty
                      ? AppStrings.nfcNoPaper
                      : AppStrings.nfcNoMatches,
                  textAlign: TextAlign.center,
                ),
              ),
            for (final status in _order)
              if (visible.any((book) => book.status == status)) ...[
                Padding(
                  padding: const EdgeInsets.only(
                    top: AppTokens.space16,
                    bottom: AppTokens.space8,
                  ),
                  child: Text(
                    statusLabel(status),
                    style: _label(colors.onSurfaceVariant),
                  ),
                ),
                for (final book in visible.where(
                  (book) => book.status == status,
                )) ...[
                  _row(context, book, book.id == selected),
                  const SizedBox(height: AppTokens.space8),
                ],
              ],
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Book book, bool selected) {
    final colors = Theme.of(context).colorScheme;
    final tag = book.tagId;
    final isCurrent = tag == widget.tagId;
    final other = tag == null || isCurrent
        ? null
        : ref.watch(bookmarkDetailsProvider(tag)).value;
    final delivery = other?.orderId == null
        ? null
        : ref.watch(bookmarkOrderStatusProvider(other!.orderId!)).value;
    final assignment = isCurrent
        ? AppStrings.nfcBindCurrent
        : tag == null
        ? null
        : delivery == 'shipped'
        ? AppStrings.nfcBindDelivery(other?.label ?? AppStrings.nfcBookmark)
        : AppStrings.nfcBindReplaces(other?.label);
    return Material(
      color: selected ? colors.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: _saving
              ? null
              : () => setState(() {
                  _selection = book.id;
                  _error = null;
                }),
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
                Stack(
                  children: [
                    BookCover(
                      book.draft,
                      readingLayout: true,
                      placeholderColor:
                          book.draft.genreIds.contains('psychology')
                          ? colors.primary
                          : book.draft.genreIds.contains('philosophy')
                          ? AppTokens.nfcCoverTeal
                          : null,
                      width: AppTokens.nfcSmallCoverWidth,
                      height: AppTokens.nfcSmallCoverHeight,
                    ),
                    if (tag != null)
                      Positioned(
                        top: 0,
                        right: AppTokens.space4,
                        child: SvgPicture.asset(
                          'assets/figma/nfc-small-ribbon.svg',
                          excludeFromSemantics: true,
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: AppTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        style: bookTitleStyle(size: AppTokens.nfcBodySize),
                      ),
                      if (book.authors.isNotEmpty)
                        Text(
                          book.authors.join(', '),
                          style: _caption(colors.onSurfaceVariant),
                        ),
                      if (assignment != null)
                        Text(
                          assignment,
                          style: _caption(
                            isCurrent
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
      ),
    );
  }

  String _accessMessage(TagRoute? route) => switch (route) {
    Foreign() => AppStrings.nfcForeign,
    Revoked() => AppStrings.nfcRevoked,
    _ => AppStrings.nfcBindUnavailable,
  };

  TextStyle _label(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.nfcBodySize,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );

  TextStyle _caption(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.space12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
}
