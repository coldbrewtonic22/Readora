import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/tag_orders.dart';
import '../domain/tag_order_draft.dart';

class CreateTagOrderScreen extends ConsumerStatefulWidget {
  const CreateTagOrderScreen({super.key});

  @override
  ConsumerState<CreateTagOrderScreen> createState() =>
      _CreateTagOrderScreenState();
}

class _CreateTagOrderScreenState extends ConsumerState<CreateTagOrderScreen> {
  final _bookIds = <String>{};
  final _scroll = ScrollController();
  late final TextEditingController _name;
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _note = TextEditingController();
  int _blank = 0;
  bool _attempted = false;
  bool _sending = false;
  String? _requestId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: ref.read(currentUserProvider).value?.displayName,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  TagOrderDraft _draft(Set<String> selected) => TagOrderDraft(
    bookIds: selected.toList(growable: false),
    extraBlank: _blank,
    contactName: _name.text,
    phone: _phone.text,
    address: _address.text,
    note: _note.text,
  );

  Future<void> _submit(TagOrderDraft draft) async {
    if (_sending) return;
    if (_bookIds.length != draft.bookIds.length) {
      setState(() {
        _bookIds.retainAll(draft.bookIds);
        _error = AppStrings.nfcOrderBooksChanged;
      });
      if (_scroll.hasClients) await _scrollTo(_scroll.position.maxScrollExtent);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _attempted = true;
      _error = null;
    });
    if (draft.selectionError != null) {
      await _scrollTo(0);
      return;
    }
    if (draft.error != null) {
      if (_scroll.hasClients) await _scrollTo(_scroll.position.maxScrollExtent);
      return;
    }

    setState(() => _sending = true);
    try {
      final id = _requestId ??= ref.read(newTagOrderIdProvider)();
      await ref.read(submitTagOrderProvider)(id, draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.nfcOrderSubmitted)),
      );
      context.pushReplacement('/bookmarks/orders');
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppException
              ? error.message
              : AppStrings.nfcOrderSendError,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _scrollTo(double offset) async {
    if (_scroll.hasClients) {
      await _scroll.animateTo(
        offset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final state = ref.watch(booksStreamProvider);
    final books = (state.value ?? const <Book>[]).where(
      (book) => book.format == BookFormat.paper && book.tagId == null,
    );
    final selected = books
        .where((book) => _bookIds.contains(book.id))
        .map((book) => book.id)
        .toSet();
    final draft = _draft(selected);

    return PopScope(
      canPop: !_sending,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: bookToolbarHeight(context),
          titleSpacing: 0,
          title: const Text(
            AppStrings.nfcOrderNew,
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
              onPressed: _sending ? null : () => _submit(_draft(selected)),
              icon: _sending
                  ? const SizedBox.square(
                      dimension: AppTokens.space16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Symbols.check_rounded),
              label: Text(
                _sending ? AppStrings.working : AppStrings.nfcSendOrder,
              ),
            ),
          ),
        ),
        body: ListView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            AppTokens.space8,
            AppTokens.space16,
            AppTokens.nfcRecipientScrollPadding,
          ),
          children: [
            Text(
              AppStrings.nfcOrderIntro,
              style: _body(colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppTokens.space12),
            const Text(AppStrings.nfcOrderChoosePaper, style: _section),
            const SizedBox(height: AppTokens.space12),
            if (_attempted && draft.selectionError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space8),
                child: Text(draft.selectionError!, style: _body(colors.error)),
              ),
            if (state.isLoading) const LinearProgressIndicator(),
            if (state.hasError)
              TextButton(
                onPressed: () => ref.invalidate(booksStreamProvider),
                child: const Text(AppStrings.retry),
              ),
            for (final book in books) ...[
              _bookRow(context, book, selected),
              const SizedBox(height: AppTokens.space12),
            ],
            if (!state.isLoading && !state.hasError && books.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space12),
                child: Text(
                  AppStrings.nfcOrderNoEligible,
                  style: _body(colors.onSurfaceVariant),
                ),
              ),
            Text(
              AppStrings.nfcOrderAssignedHidden,
              style: _caption(colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppTokens.space16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(AppStrings.nfcExtraBlank, style: _fieldTitle),
                      Text(
                        AppStrings.nfcExtraBlankHint,
                        style: _caption(colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                _counterButton(context, increase: false),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                  ),
                  child: Text('$_blank', style: _section),
                ),
                _counterButton(context, increase: true),
              ],
            ),
            const SizedBox(height: AppTokens.space12),
            _info(
              Symbols.bookmark_rounded,
              AppStrings.nfcOrderTotal(draft.total, selected.length, _blank),
              background: colors.surfaceContainerHighest,
              ink: colors.onSurface,
              iconColor: colors.primary,
            ),
            const SizedBox(height: AppTokens.space32),
            const Text(AppStrings.nfcOrderRecipient, style: _section),
            const SizedBox(height: AppTokens.space12),
            _input(
              context,
              _name,
              AppStrings.nfcOrderContactName,
              error: _attempted ? draft.nameError : null,
              limit: TagOrderDraft.nameLimit,
              capitalization: TextCapitalization.words,
            ),
            _input(
              context,
              _phone,
              AppStrings.nfcOrderContactPhone,
              error: _attempted ? draft.phoneError : null,
              keyboard: TextInputType.phone,
            ),
            _input(
              context,
              _address,
              AppStrings.nfcOrderAddress,
              error: _attempted ? draft.addressError : null,
              limit: TagOrderDraft.addressLimit,
              lines: 2,
              capitalization: TextCapitalization.sentences,
            ),
            _input(
              context,
              _note,
              AppStrings.nfcOrderOptionalNote,
              error: _attempted ? draft.noteError : null,
              limit: TagOrderDraft.noteLimit,
              capitalization: TextCapitalization.sentences,
            ),
            if (_error case final error?) ...[
              Text(error, style: _body(colors.error)),
              const SizedBox(height: AppTokens.space12),
            ],
            _info(
              Symbols.local_shipping_rounded,
              AppStrings.nfcOrderNoPayment,
              background: AppTokens.nfcLampSoft,
              ink: AppTokens.nfcLampInk,
              iconColor: AppTokens.nfcLampInk,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bookRow(BuildContext context, Book book, Set<String> selected) {
    final colors = Theme.of(context).colorScheme;
    final checked = selected.contains(book.id);
    final canToggle =
        !_sending && (checked || selected.length < TagOrderDraft.maxBooks);
    void toggle() => setState(() {
      if (!_bookIds.remove(book.id)) _bookIds.add(book.id);
      _error = null;
    });
    return Semantics(
      checked: checked,
      label: book.title,
      excludeSemantics: true,
      enabled: canToggle,
      onTap: canToggle ? toggle : null,
      child: Material(
        color: checked ? colors.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: canToggle ? toggle : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
            child: Row(
              children: [
                SizedBox(
                  width: AppTokens.space48,
                  child: Icon(
                    checked
                        ? Symbols.check_box_rounded
                        : Symbols.check_box_outline_blank_rounded,
                    fill: checked ? 1 : 0,
                    color: checked ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: AppTokens.space8),
                BookCover(
                  book.draft,
                  readingLayout: true,
                  placeholderColor: book.draft.genreIds.contains('psychology')
                      ? colors.primary
                      : book.draft.genreIds.contains('philosophy')
                      ? AppTokens.nfcCoverTeal
                      : null,
                  width: AppTokens.nfcSmallCoverWidth,
                  height: AppTokens.nfcSmallCoverHeight,
                ),
                const SizedBox(width: AppTokens.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.title,
                        style: bookTitleStyle(size: AppTokens.nfcBodySize),
                      ),
                      Text(
                        statusLabel(book.status),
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

  Widget _counterButton(BuildContext context, {required bool increase}) {
    final colors = Theme.of(context).colorScheme;
    final allowed = increase ? _blank < TagOrderDraft.maxBlank : _blank > 0;
    return IconButton.filledTonal(
      tooltip: increase ? AppStrings.nfcAddBlank : AppStrings.nfcRemoveBlank,
      onPressed: allowed && !_sending
          ? () => setState(() {
              _blank += increase ? 1 : -1;
              _error = null;
            })
          : null,
      icon: Icon(increase ? Symbols.add_rounded : Symbols.remove_rounded),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppTokens.tapTarget),
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.primary,
      ),
    );
  }

  Widget _input(
    BuildContext context,
    TextEditingController controller,
    String label, {
    String? error,
    int? limit,
    int lines = 1,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: _body(colors.onSurface)
                .copyWith(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: AppTokens.space8),
          Semantics(
            label: label,
            child: TextField(
              controller: controller,
              enabled: !_sending,
              maxLines: lines,
              maxLength: limit,
              keyboardType: keyboard,
              textCapitalization: capitalization,
              onChanged: (_) {
                if (_attempted || _error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                errorText: error,
                counterText: '',
                filled: true,
                fillColor: colors.surfaceContainerHighest,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                  vertical: AppTokens.radiusMd,
                ),
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(
    IconData icon,
    String text, {
    required Color background,
    required Color ink,
    required Color iconColor,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space12,
          vertical: AppTokens.nfcRowPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: AppTokens.nfcHeaderIcon),
            const SizedBox(width: AppTokens.space8),
            Expanded(child: Text(text, style: _body(ink))),
          ],
        ),
      ),
    );
  }
}

const _section = TextStyle(
  fontSize: AppTokens.space16,
  fontWeight: FontWeight.w600,
  height: 22 / 16,
  letterSpacing: 0,
);
const _fieldTitle = TextStyle(
  fontSize: AppTokens.space16,
  height: 24 / 16,
  letterSpacing: 0,
);
TextStyle _body(Color color) => TextStyle(
  color: color,
  fontSize: AppTokens.nfcBodySize,
  height: 20 / 14,
  letterSpacing: 0,
);
TextStyle _caption(Color color) => TextStyle(
  color: color,
  fontSize: AppTokens.space12,
  height: 16 / 12,
  fontWeight: FontWeight.w500,
  letterSpacing: 0,
);
