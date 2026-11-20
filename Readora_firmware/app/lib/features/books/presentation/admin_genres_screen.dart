import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/domain/book_genres.dart';
import 'package:readora/features/nfc/presentation/admin_orders_screen.dart';
import 'package:readora/app/theme/tokens.dart';

import 'package:readora/features/books/data/genres_repository.dart';

class AdminGenresScreen extends ConsumerWidget {
  const AdminGenresScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebase = ref.watch(firebaseEnabledProvider);
    final repo = firebase ? ref.watch(genresRepositoryProvider) : null;
    final genres = firebase
        ? ref.watch(genresProvider)
        : AsyncValue.data([
            for (final (index, entry) in bookGenres.entries.indexed)
              Genre(entry.key, entry.value, index + 1, true),
          ]);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const AdminTitle(AppStrings.adminGenres)),
      bottomNavigationBar: const AdminNavigationBar(selected: 2),
      body: genres.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(genresProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (items) {
          Future<void> edit(Genre? genre) async {
            if (repo == null) return;
            var name = genre?.name ?? '';
            final saved = await showDialog<String>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text(AppStrings.adminGenreName),
                content: TextFormField(
                  initialValue: name,
                  maxLength: 60,
                  onChanged: (value) => name = value,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      MaterialLocalizations.of(context).cancelButtonLabel,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, name.trim()),
                    child: const Text(AppStrings.catalogSave),
                  ),
                ],
              ),
            );
            if (saved == null || saved.isEmpty || !context.mounted) return;
            await _safe(
              context,
              () => repo.save(
                genre?.id,
                saved,
                genre?.order ?? items.length + 1,
                active: genre?.active ?? true,
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTokens.space16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppStrings.adminGenreCount(items.length)),
                          Text(
                            AppStrings.adminGenresHint,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.space12),
                    FilledButton.tonalIcon(
                      onPressed: repo == null ? null : () => edit(null),
                      icon: const Icon(Symbols.add_rounded),
                      label: const Text(AppStrings.adminGenreAdd),
                    ),
                  ],
                ),
              ),
              if (items.isEmpty && repo != null)
                FilledButton(
                  onPressed: () => _safe(context, repo.seed),
                  child: const Text(AppStrings.adminGenreSeed),
                ),
              Expanded(
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                  ),
                  buildDefaultDragHandles: false,
                  itemCount: items.length,
                  onReorderItem: (oldIndex, newIndex) {
                    if (repo == null) return;
                    final next = items.toList();
                    next.insert(newIndex, next.removeAt(oldIndex));
                    _safe(context, () => repo.reorder(next));
                  },
                  itemBuilder: (context, index) {
                    final genre = items[index];
                    const handle = Icon(Symbols.drag_indicator_rounded);
                    return DecoratedBox(
                      key: ValueKey(genre.id),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: colors.outlineVariant),
                        ),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppTokens.tapTarget + AppTokens.space8,
                        ),
                        child: Row(
                          children: [
                            if (repo == null)
                              handle
                            else
                              ReorderableDragStartListener(
                                index: index,
                                child: handle,
                              ),
                            const SizedBox(width: AppTokens.space8),
                            Text(
                              '${index + 1}'.padLeft(2, '0'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                            const SizedBox(width: AppTokens.space8),
                            Expanded(child: Text(genre.name)),
                            IconButton(
                              onPressed: repo == null
                                  ? null
                                  : () => edit(genre),
                              icon: const Icon(Symbols.edit_rounded),
                              tooltip: AppStrings.entriesEdit,
                            ),
                            Switch(
                              value: genre.active,
                              onChanged: repo == null
                                  ? null
                                  : (value) => _safe(
                                      context,
                                      () => repo.save(
                                        genre.id,
                                        genre.name,
                                        genre.order,
                                        active: value,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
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

  Future<void> _safe(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AppStrings.catalogError)));
      }
    }
  }
}
