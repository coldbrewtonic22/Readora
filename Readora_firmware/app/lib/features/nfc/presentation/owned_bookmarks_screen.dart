import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../books/application/books_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/tag_router.dart';
import '../application/tag_orders.dart';
import '../domain/bookmark_tag.dart';
import '../domain/tag_order.dart';

enum _BookmarkAction { bind, rename, revoke, restore }

class OwnedBookmarksScreen extends ConsumerStatefulWidget {
  const OwnedBookmarksScreen({super.key});

  @override
  ConsumerState<OwnedBookmarksScreen> createState() =>
      _OwnedBookmarksScreenState();
}

class _OwnedBookmarksScreenState extends ConsumerState<OwnedBookmarksScreen> {
  String? _working;

  Future<void> _handle(BookmarkTag tag, _BookmarkAction action) async {
    if (_working != null) return;
    if (action == _BookmarkAction.bind) {
      await context.push<void>(
        '/bookmarks/${Uri.encodeComponent(tag.id)}/bind',
      );
      return;
    }

    String? label;
    if (action == _BookmarkAction.rename) {
      label = await showDialog<String>(
        context: context,
        builder: (_) => _RenameDialog(initial: tag.label ?? ''),
      );
      if (label == null || !mounted) return;
    } else if (action == _BookmarkAction.revoke) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text(AppStrings.nfcRevokeTitle),
          content: Text(AppStrings.nfcRevokeDescription(_labelFor(tag))),
          actions: [
            TextButton(
              onPressed: () => dialog.pop(false),
              child: const Text(AppStrings.nfcCancel),
            ),
            TextButton(
              onPressed: () => dialog.pop(true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialog).colorScheme.error,
              ),
              child: const Text(AppStrings.nfcRevoke),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _working = tag.id);
    try {
      final actions = ref.read(bookmarkActionsProvider);
      if (label != null) {
        await actions.rename(tag.id, label);
      } else if (action == _BookmarkAction.restore) {
        await actions.restore(tag.id);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text(AppStrings.nfcRestored)));
        }
      } else {
        await actions.revoke(tag.id);
      }
      if (!mounted) return;
      ref.invalidate(tagRouteProvider(tag.id));
      ref.invalidate(bookmarkDetailsProvider(tag.id));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppException
                ? error.message
                : action == _BookmarkAction.restore
                ? AppStrings.nfcRestoreFailed
                : AppStrings.nfcWriteFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tags = ref.watch(ownedBookmarksProvider);
    final latest = ref.watch(ownTagOrdersProvider).value?.firstOrNull;
    final orderCaption = latest == null
        ? AppStrings.nfcMyOrdersDetail
        : '${latest.code} · ${switch (latest.status) {
            TagOrderStatus.pending => AppStrings.nfcPending,
            TagOrderStatus.processing => AppStrings.nfcOrderProcessing,
            TagOrderStatus.shipped => AppStrings.nfcOrderDispatched,
            TagOrderStatus.completed => AppStrings.nfcOrderCompleted,
            TagOrderStatus.cancelled => AppStrings.nfcOrderCancelled,
          }}';
    final bookState = (tags.value?.any((tag) => tag.bookId != null) ?? false)
        ? ref.watch(booksStreamProvider)
        : const AsyncData(<Book>[]);
    final books = {
      for (final book in bookState.value ?? const <Book>[]) book.id: book,
    };
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: const Text(
          AppStrings.nfcOwnedTitle,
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
            onPressed: () => context.push('/bookmarks/write'),
            icon: const Icon(Symbols.nfc_rounded),
            label: const Text(AppStrings.nfcWriteNew),
            style: FilledButton.styleFrom(
              textStyle: const TextStyle(
                fontFamily: 'Be Vietnam Pro',
                fontSize: 14,
                letterSpacing: 0,
                fontWeight: FontWeight.w500,
              ),
            ),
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _shortcut(
                  context,
                  Symbols.bookmark_rounded,
                  AppStrings.nfcOrderNew,
                  AppStrings.nfcOrderNewDetail,
                  onTap: () => context.push('/bookmarks/orders/new'),
                ),
              ),
              const SizedBox(width: AppTokens.space12),
              Expanded(
                child: _shortcut(
                  context,
                  Symbols.local_shipping_rounded,
                  AppStrings.nfcMyOrders,
                  orderCaption,
                  onTap: () => context.push('/bookmarks/orders'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space20),
          ...tags.when(
            loading: () => const [LinearProgressIndicator()],
            error: (_, _) => [
              Text(AppStrings.nfcListFailed),
              TextButton(
                onPressed: () => ref.invalidate(ownedBookmarksProvider),
                child: const Text(AppStrings.retry),
              ),
            ],
            data: (items) => [
              Text(
                AppStrings.nfcBookmarkCount(items.length),
                style: _label(colors.onSurfaceVariant),
              ),
              const SizedBox(height: AppTokens.space8),
              if (items.isEmpty) Text(AppStrings.nfcOwnedEmpty),
              for (final tag in items) ...[
                _card(context, tag, books[tag.bookId]),
                const SizedBox(height: AppTokens.space8),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _shortcut(
    BuildContext context,
    IconData icon,
    String title,
    String caption, {
    VoidCallback? onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    final tile = Container(
      constraints: const BoxConstraints(minHeight: AppTokens.nfcShortcutHeight),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      padding: const EdgeInsets.all(AppTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary),
          const SizedBox(height: AppTokens.nfcBookRowPadding),
          Text(
            title,
            style: const TextStyle(
              fontSize: AppTokens.space16,
              height: 24 / 16,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: AppTokens.nfcCaptionGap),
          Text(caption, style: _caption(colors.onSurfaceVariant)),
        ],
      ),
    );
    return onTap == null
        ? tile
        : Semantics(
            container: true,
            button: true,
            child: GestureDetector(onTap: onTap, child: tile),
          );
  }

  Widget _card(BuildContext context, BookmarkTag tag, Book? book) {
    final colors = Theme.of(context).colorScheme;
    final revoked = tag.status == TagStatus.revoked;
    final orderStatus = tag.source == TagSource.order && tag.orderId != null
        ? ref.watch(bookmarkOrderStatusProvider(tag.orderId!)).value
        : null;
    final orderLabel = switch (orderStatus) {
      'pending' || 'processing' => AppStrings.nfcOrderProcessing,
      'shipped' => AppStrings.nfcOrderShipped,
      _ => null,
    };
    final canRestore =
        revoked &&
        (tag.source != TagSource.order ||
            ['processing', 'shipped', 'completed'].contains(orderStatus));
    final bound = book != null;
    final date = tag.acquiredAt?.toLocal();
    final source = switch (tag.source) {
      TagSource.self => AppStrings.nfcSelf,
      TagSource.stock => AppStrings.nfcStock,
      TagSource.order => AppStrings.nfcOrder,
    };
    final caption = date == null
        ? source
        : AppStrings.nfcSourceDate(
            source,
            '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
          );
    final bookTitle = book?.title;
    final chipText = revoked
        ? AppStrings.nfcRevokedShort
        : orderLabel ??
              (bound ? AppStrings.nfcInUse : AppStrings.nfcUnboundShort);
    final chipIcon = revoked
        ? Symbols.block
        : orderLabel != null
        ? Symbols.local_shipping_rounded
        : Symbols.nfc_rounded;
    final chipBackground = revoked
        ? AppTokens.nfcDangerSoft
        : orderLabel != null
        ? AppTokens.nfcLampSoft
        : bound
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;
    final chipForeground = revoked
        ? colors.error
        : orderLabel != null
        ? AppTokens.nfcLampInk
        : bound
        ? colors.primary
        : colors.onSurfaceVariant;

    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppTokens.space12,
        AppTokens.space12,
        AppTokens.space4,
        AppTokens.space12,
      ),
      child: Row(
        children: [
          if (book != null)
            Stack(
              children: [
                ExcludeSemantics(
                  child: BookCover(
                    book.draft,
                    readingLayout: true,
                    placeholderColor: book.draft.genreIds.contains('psychology')
                        ? AppTokens.primary
                        : null,
                    width: AppTokens.nfcSmallCoverWidth,
                    height: AppTokens.nfcSmallCoverHeight,
                  ),
                ),
                Positioned(
                  top: 0,
                  right: AppTokens.space4,
                  child: SvgPicture.asset(
                    'assets/figma/nfc-small-ribbon.svg',
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            )
          else
            Container(
              width: AppTokens.nfcSmallCoverWidth,
              height: AppTokens.nfcSmallCoverHeight,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Icon(
                Symbols.bookmark_rounded,
                color: colors.onSurfaceVariant,
                size: AppTokens.space16,
              ),
            ),
          const SizedBox(width: AppTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_labelFor(tag), style: _label(colors.onSurface)),
                const SizedBox(height: AppTokens.nfcCaptionGap),
                Text(
                  bookTitle ?? AppStrings.nfcNoLinkedBook,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: bookTitleStyle(size: AppTokens.nfcBodySize).copyWith(
                    color: bookTitle == null
                        ? colors.onSurfaceVariant
                        : colors.onSurface,
                  ),
                ),
                const SizedBox(height: AppTokens.nfcCaptionGap),
                Text(caption, style: _caption(colors.onSurfaceVariant)),
                const SizedBox(height: AppTokens.space4),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: chipBackground,
                    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space8,
                      vertical: AppTokens.nfcCaptionGap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          chipIcon,
                          size: AppTokens.nfcBodySize,
                          color: chipForeground,
                        ),
                        const SizedBox(width: AppTokens.space4),
                        Flexible(
                          child: Text(
                            chipText,
                            style: _caption(chipForeground),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_working == tag.id)
            const Padding(
              padding: EdgeInsets.all(AppTokens.space12),
              child: SizedBox.square(
                dimension: AppTokens.space24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (!revoked || canRestore)
            PopupMenuButton<_BookmarkAction>(
              tooltip: AppStrings.nfcManage(_labelFor(tag)),
              enabled: _working == null,
              icon: const Icon(Symbols.more_vert_rounded),
              onSelected: (action) => _handle(tag, action),
              itemBuilder: (_) => [
                if (revoked)
                  const PopupMenuItem(
                    value: _BookmarkAction.restore,
                    child: Text(AppStrings.nfcRestore),
                  )
                else ...[
                  const PopupMenuItem(
                    value: _BookmarkAction.bind,
                    child: Text(AppStrings.nfcChangeBook),
                  ),
                  const PopupMenuItem(
                    value: _BookmarkAction.rename,
                    child: Text(AppStrings.nfcRename),
                  ),
                  PopupMenuItem(
                    value: _BookmarkAction.revoke,
                    child: Text(
                      AppStrings.nfcRevoke,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  String _labelFor(BookmarkTag tag) => tag.label?.trim().isNotEmpty == true
      ? tag.label!
      : AppStrings.nfcBookmark;
  TextStyle _label(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.nfcBodySize,
    height: 20 / 14,
    letterSpacing: 0,
    fontWeight: FontWeight.w500,
  );
  TextStyle _caption(Color color) => TextStyle(
    color: color,
    fontSize: AppTokens.space12,
    height: 16 / 12,
    letterSpacing: 0,
    fontWeight: FontWeight.w500,
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  final _form = GlobalKey<FormState>();
  late final _input = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState!.validate()) context.pop(_input.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AppStrings.nfcRename),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _input,
        autofocus: true,
        maxLength: 50,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(labelText: AppStrings.nfcName),
        validator: (value) => value?.trim().isNotEmpty == true
            ? null
            : AppStrings.nfcInvalidLabel,
        onFieldSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => context.pop(),
        child: const Text(AppStrings.nfcCancel),
      ),
      FilledButton(onPressed: _save, child: const Text(AppStrings.nfcSave)),
    ],
  );
}
