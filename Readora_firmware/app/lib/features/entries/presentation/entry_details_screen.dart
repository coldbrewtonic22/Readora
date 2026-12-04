part of 'entries_screens.dart';

class EntryDetailsScreen extends ConsumerWidget {
  const EntryDetailsScreen({required this.id, super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(entriesStreamProvider);
    final entry = value.value?.where((item) => item.id == id).firstOrNull;
    final title = entry == null ? AppStrings.notebook : _type(entry.type);
    final colors = Theme.of(context).colorScheme;
    final book = entry == null
        ? null
        : ref
              .watch(booksStreamProvider)
              .value
              ?.where((book) => book.id == entry.bookId)
              .firstOrNull;
    return Scaffold(
      appBar: _entryHeader(context, title),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text(AppStrings.entriesError)),
        data: (_) {
          if (entry == null) {
            return const Center(child: Text(AppStrings.entriesEmpty));
          }
          if (entry.pendingSync) {
            return ListView(
              padding: const EdgeInsets.all(AppTokens.space16),
              children: [
                Text(entry.bookTitle),
                SelectableText(entry.content),
                PendingLibraryActions(id: entry.id, failed: entry.syncFailed),
              ],
            );
          }
          final mark = entry.draft.audioRef;
          final quickMark = mark != null && entry.content.trim().isEmpty;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: [
              if (!quickMark && entry.type == EntryType.quote) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Symbols.format_quote_rounded,
                    fill: 1,
                    size: 48,
                    color: colors.primaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
              ] else if (entry.type == EntryType.note) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: _NoteBadge(entry.draft.noteKind),
                ),
                const SizedBox(height: 12),
              ],
              SelectableText(
                quickMark
                    ? AppStrings.entriesMarked(_markTime(mark))
                    : entry.content,
                style: entry.type == EntryType.quote && !quickMark
                    ? AppTokens.quoteItalic
                    : const TextStyle(fontSize: 16, height: 24 / 16),
              ),
              const SizedBox(height: 16),
              Text(
                _metadata(entry, includeDate: false),
                style: _entryLabel.copyWith(color: colors.onSurfaceVariant),
              ),
              if (mark != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _AudioMark(bookId: entry.bookId, mark: mark),
                ),
              ],
              if (entry.reflection case final reflection?
                  when reflection.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Reflection(reflection),
              ],
              if (entry.tags.isNotEmpty) _EntryLabels(entry.tags),
              if (!quickMark)
                OutlinedButton.icon(
                  onPressed: () => context.push(
                    '/community/share',
                    extra: CommunityContent(
                      kind: entry.type == EntryType.quote
                          ? CommunityPostKind.quote
                          : CommunityPostKind.reflection,
                      title: entry.bookTitle,
                      authors: entry.bookAuthors,
                      text: entry.content,
                      book: book,
                    ),
                  ),
                  icon: const Icon(Symbols.group),
                  label: const Text(AppStrings.communityShare),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _EntryAction(
                    icon: Symbols.edit_rounded,
                    label: AppStrings.entriesEdit,
                    action: () => context.push('/entry/new', extra: entry),
                  ),
                  _EntryAction(
                    icon: Symbols.content_copy_rounded,
                    label: AppStrings.entriesCopy,
                    action: () => _copy(context, entry.content),
                  ),
                  _EntryAction(
                    icon: Symbols.share_rounded,
                    label: AppStrings.entriesShare,
                    action: () => _share(context, entry),
                  ),
                  _EntryAction(
                    icon: Symbols.delete_rounded,
                    label: AppStrings.entriesDelete,
                    color: colors.error,
                    action: () => _delete(context, ref, entry),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                horizontalTitleGap: 12,
                leading: _EntryCover(
                  entry.bookTitle,
                  book: book,
                  width: 32,
                  height: 48,
                  color: AppTokens.nfcCoverBrown,
                ),
                title: Text(entry.bookTitle, style: bookTitleStyle(size: 14)),
                subtitle: Text(
                  [
                    entry.bookAuthors.join(', '),
                    if (book != null) statusLabel(book.status),
                  ].where((part) => part.isNotEmpty).join(' · '),
                  style: _entryCaption(colors.onSurfaceVariant),
                ),
                trailing: const Icon(Symbols.chevron_right_rounded),
                onTap: () => _openBook(context, entry.bookId),
              ),
              if (entry.draft.sessionId != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(AppStrings.entriesRelatedSession),
                  subtitle: Text(
                    _entryDate(entry.createdAt),
                    style: _entryCaption(colors.onSurfaceVariant),
                  ),
                  leading: const SizedBox(
                    width: 24,
                    child: Icon(Symbols.history_rounded),
                  ),
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () => context.push('/read/history'),
                ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.entriesCreated(
                        _entryDate(entry.createdAt),
                        switch (entry.draft.source) {
                          EntrySource.manual => AppStrings.entriesSourceManual,
                          EntrySource.ocr => AppStrings.entriesSourceOcr,
                          EntrySource.audio => AppStrings.entriesSourceAudio,
                        },
                      ),
                      style: _entryCaption(colors.onSurfaceVariant),
                    ),
                  ),
                  IconButton(
                    tooltip: entry.favorite
                        ? AppStrings.entriesRemoveFavorite
                        : AppStrings.entriesAddFavorite,
                    onPressed: () async {
                      try {
                        await ref
                            .read(entriesRepositoryProvider)
                            .setFavorite(entry.id, !entry.favorite);
                      } on Exception catch (error) {
                        if (context.mounted) _error(context, error);
                      }
                    },
                    icon: Icon(
                      Symbols.star_rounded,
                      fill: entry.favorite ? 1 : 0,
                      size: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _copy(BuildContext context, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(AppStrings.entriesCopied)));
    }
  }

  Future<void> _share(BuildContext context, Entry entry) async {
    final text = [
      if (entry.content.isNotEmpty) entry.content,
      if (entry.draft.audioRef case final mark?) _markTime(mark),
      if (entry.reflection case final reflection? when reflection.isNotEmpty)
        reflection,
      _metadata(entry, includeDate: false),
    ].join('\n\n');
    try {
      await const MethodChannel('readora/share')
          .invokeMethod<void>('shareText', text);
    } on PlatformException catch (error) {
      if (context.mounted) _error(context, error);
    } on MissingPluginException {
      if (context.mounted) await _copy(context, text);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Entry entry) async {
    final accept = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.entriesDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(AppStrings.entriesDelete),
          ),
        ],
      ),
    );
    if (accept != true || !context.mounted) return;
    try {
      await ref.read(entriesRepositoryProvider).delete(entry.id);
      if (context.mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/entries');
        }
      }
    } on Exception catch (error) {
      if (context.mounted) _error(context, error);
    }
  }
}
