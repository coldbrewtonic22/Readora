import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../application/books_providers.dart';
import '../domain/book.dart';
import 'book_visuals.dart';

class AuthorsScreen extends ConsumerStatefulWidget {
  const AuthorsScreen({this.author, super.key});
  final String? author;
  @override
  ConsumerState<AuthorsScreen> createState() => _AuthorsScreenState();
}

class _AuthorsScreenState extends ConsumerState<AuthorsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final selected = widget.author;
    final value = ref.watch(booksStreamProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: Text(
          selected ?? AppStrings.catalogAuthors,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text(AppStrings.entriesError)),
        data: (books) {
          final grouped = <String, List<Book>>{};
          for (final book in books) {
            for (final author in book.authors.toSet()) {
              (grouped[author] ??= []).add(book);
            }
          }
          final authors =
              grouped.keys
                  .where((author) => normalizeVi(author).contains(_query))
                  .toList()
                ..sort((a, b) => normalizeVi(a).compareTo(normalizeVi(b)));
          if (selected != null) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (final book in grouped[selected] ?? const <Book>[])
                  ListTile(
                    leading: BookCover(book.draft, width: 40, height: 60),
                    title: Text(book.title),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () =>
                        context.push('/books/${Uri.encodeComponent(book.id)}'),
                  ),
              ],
            );
          }
          String initial(String author) {
            final key = normalizeVi(author).trim();
            return key.isEmpty ? '#' : key.characters.first.toUpperCase();
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              SearchBar(
                elevation: const WidgetStatePropertyAll(0),
                constraints: const BoxConstraints(minHeight: 48),
                backgroundColor: WidgetStatePropertyAll(
                  Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                hintText: AppStrings.authorsSearch,
                leading: const Icon(Symbols.search_rounded),
                onChanged: (value) =>
                    setState(() => _query = normalizeVi(value.trim())),
              ),
              const SizedBox(height: AppTokens.space12),
              Text(
                '${AppStrings.authorCount(authors.length)} · ${AppStrings.authorBooks(books.length)}',
              ),
              for (final (index, author) in authors.indexed) ...[
                if (index == 0 ||
                    initial(authors[index - 1]) != initial(author))
                  Text(
                    initial(author),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    radius: 20,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    foregroundColor: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                    child: Text(
                      author
                          .trim()
                          .split(RegExp(r'\s+'))
                          .where((part) => part.isNotEmpty)
                          .take(2)
                          .map((part) => part.characters.first.toUpperCase())
                          .join(),
                    ),
                  ),
                  title: Text(
                    author,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    AppStrings.authorBooks(grouped[author]!.length),
                  ),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () => context.push(
                    Uri(
                      path: '/authors/books',
                      queryParameters: {'author': author},
                    ).toString(),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
