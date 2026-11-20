import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/utils/vi_normalizer.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/nfc/presentation/admin_orders_screen.dart';
import 'package:readora/features/lookup/data/catalog_repository.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_visuals.dart';

class AdminCatalogScreen extends ConsumerStatefulWidget {
  const AdminCatalogScreen({super.key});
  @override
  ConsumerState<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends ConsumerState<AdminCatalogScreen> {
  bool _verified = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(catalogProvider);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const AdminTitle(AppStrings.nfcAdminCatalog, main: true),
      ),
      bottomNavigationBar: const AdminNavigationBar(selected: 2),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(catalogProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (catalog) {
          final rows = catalog.where((book) {
            final draft = book.draft;
            return book.verified == _verified &&
                normalizeVi(
                  '${draft.title} ${draft.authors.join(' ')} ${book.isbn}',
                ).contains(_query);
          }).toList();
          final unverified = catalog.where((book) => !book.verified).length;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: SearchBar(
                  leading: const Icon(Symbols.search_rounded),
                  hintText: AppStrings.catalogSearch,
                  onChanged: (value) =>
                      setState(() => _query = normalizeVi(value.trim())),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                ),
                child: Wrap(
                  spacing: AppTokens.space8,
                  children: [
                    ChoiceChip(
                      selected: !_verified,
                      label: Text(
                        '${AppStrings.catalogUnverified} ($unverified)',
                      ),
                      onSelected: (_) => setState(() => _verified = false),
                    ),
                    ChoiceChip(
                      selected: _verified,
                      label: const Text(AppStrings.catalogVerified),
                      onSelected: (_) => setState(() => _verified = true),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Text(
                  AppStrings.catalogCount(catalog.length, unverified),
                ),
              ),
              Expanded(
                child: rows.isEmpty
                    ? const Center(child: Text(AppStrings.entriesNoResults))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space16,
                        ),
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
                          final book = rows[index];
                          final draft = book.draft;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: BookCover(
                              draft,
                              width: AppTokens.nfcSmallCoverWidth,
                              height: AppTokens.nfcSmallCoverHeight,
                            ),
                            title: Text(draft.title),
                            subtitle: Text(
                              '${draft.authors.join(', ')}\n${book.isbn} · ${_origin(book.source)}',
                            ),
                            isThreeLine: true,
                            trailing: Icon(
                              book.verified
                                  ? Symbols.verified_rounded
                                  : Symbols.priority_high_rounded,
                            ),
                            onTap: () =>
                                context.push('/admin/catalog/${book.isbn}'),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminCatalogEditScreen extends ConsumerWidget {
  const AdminCatalogEditScreen({required this.isbn, super.key});
  final String isbn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      appBar: AppBar(title: const AdminTitle(AppStrings.catalogEdit)),
      bottomNavigationBar: const AdminNavigationBar(selected: 2),
      body: catalog.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text(AppStrings.catalogError)),
        data: (records) {
          final book = records.where((row) => row.isbn == isbn).firstOrNull;
          return book == null
              ? const Center(child: Text(AppStrings.entriesNoResults))
              : _CatalogForm(key: ValueKey(isbn), book: book);
        },
      ),
    );
  }
}

class _CatalogForm extends ConsumerStatefulWidget {
  const _CatalogForm({required this.book, super.key});
  final CatalogBook book;
  @override
  ConsumerState<_CatalogForm> createState() => _CatalogFormState();
}

class _CatalogFormState extends ConsumerState<_CatalogForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.book.draft.title);
  late final _original = TextEditingController(
    text: widget.book.draft.originalTitle,
  );
  late final _authors = TextEditingController(
    text: widget.book.draft.authors.join(', '),
  );
  late final _pages = TextEditingController(
    text: widget.book.draft.pageCount?.toString(),
  );
  late final _publisher = TextEditingController(
    text: widget.book.draft.publisher,
  );
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in [
      _title,
      _original,
      _authors,
      _pages,
      _publisher,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _action({bool verify = false, bool delete = false}) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || _busy || !ref.read(isAdminProvider)) return;
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text(AppStrings.catalogDeleteConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text(AppStrings.catalogDelete),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    } else if (!_form.currentState!.validate()) {
      return;
    }
    setState(() => _busy = true);
    final repo = ref.read(catalogRepositoryProvider);
    try {
      if (delete) {
        await repo.delete(widget.book.isbn);
      } else {
        await repo.save(
          widget.book,
          BookDraft(
            title: _title.text,
            originalTitle: _original.text,
            authors: _authors.text
                .split(',')
                .map((value) => value.trim())
                .where((value) => value.isNotEmpty)
                .take(20)
                .toList(),
            pageCount: int.tryParse(_pages.text.trim()),
            publisher: _publisher.text,
          ),
          uid,
          verify: verify,
        );
      }
      if (mounted && context.canPop()) context.pop();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppStrings.catalogError)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.book.draft;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: BookCover(
                draft,
                width: AppTokens.nfcSmallCoverWidth,
                height: AppTokens.nfcSmallCoverHeight,
              ),
              title: Text(draft.title, style: bookTitleStyle()),
              subtitle: Text(
                '${_origin(widget.book.source)}\n${widget.book.verified ? AppStrings.catalogVerified : AppStrings.catalogUnverified}',
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          _field(AppStrings.catalogTitle, _title, required: true),
          Row(
            children: [
              Expanded(child: _field(AppStrings.catalogOriginal, _original)),
              const SizedBox(width: AppTokens.space8),
              Expanded(child: _field(AppStrings.catalogAuthors, _authors)),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: AppStrings.catalogIsbn,
                  ),
                  child: Text(widget.book.isbn),
                ),
              ),
              const SizedBox(width: AppTokens.space8),
              Expanded(
                child: _field(AppStrings.catalogPages, _pages, numeric: true),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space8),
          _field(AppStrings.catalogPublisher, _publisher),
          if (!widget.book.verified)
            FilledButton.icon(
              onPressed: _busy ? null : () => _action(verify: true),
              icon: const Icon(Symbols.check_rounded),
              label: const Text(AppStrings.catalogVerify),
            ),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _busy ? null : _action,
                  child: const Text(AppStrings.catalogSave),
                ),
              ),
              const SizedBox(width: AppTokens.space8),
              OutlinedButton(
                onPressed: _busy ? null : () => _action(delete: true),
                child: const Text(AppStrings.catalogDelete),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = false,
    bool numeric = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppTokens.space12),
    child: TextFormField(
      controller: controller,
      keyboardType: numeric ? TextInputType.number : null,
      decoration: InputDecoration(labelText: label),
      validator: (input) {
        final value = input?.trim() ?? '';
        if (required && value.isEmpty) return AppStrings.catalogInvalid;
        if (numeric && value.isNotEmpty) {
          final page = int.tryParse(value);
          if (page == null || page < 1 || page > 100000) {
            return AppStrings.catalogInvalid;
          }
        }
        return null;
      },
    ),
  );
}

String _origin(String origin) => switch (origin) {
  'google_books' => 'Google Books',
  'open_library' => 'OpenLibrary',
  _ => AppStrings.sessionManualSource,
};
