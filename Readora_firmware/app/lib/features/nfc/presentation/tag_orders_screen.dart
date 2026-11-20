import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/tag_orders.dart';
import '../domain/tag_order.dart';

class TagOrdersScreen extends ConsumerWidget {
  const TagOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(ownTagOrdersProvider);
    return Scaffold(
      appBar: _bar(context, AppStrings.nfcMyOrders),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(ownTagOrdersProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (orders) => ListView(
          padding: _bodyPadding,
          children: [
            if (orders.isEmpty)
              const Text(
                AppStrings.nfcEmptyOrders,
                textAlign: TextAlign.center,
              ),
            for (final order in orders) ...[
              _Card(
                onTap: () => context.push(
                  '/bookmarks/orders/${Uri.encodeComponent(order.id)}',
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppTokens.space8,
                            runSpacing: AppTokens.space4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(_code(order), style: _sectionTitle),
                              _Badge(status: order.status),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space4),
                          Text(_summary(order), style: _bodyText),
                          const SizedBox(height: AppTokens.space4),
                          Text(
                            order.createdAt == null
                                ? AppStrings.nfcBookmarkCount(
                                    order.bookmarkCount,
                                  )
                                : AppStrings.nfcOrderSent(
                                    AppStrings.nfcBookmarkCount(
                                      order.bookmarkCount,
                                    ),
                                    _date(order.createdAt!),
                                  ),
                            style: _caption(context),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Symbols.chevron_right_rounded,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space8),
            ],
            if (orders.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: AppTokens.space4),
                child: Text(
                  AppStrings.nfcOrderListHint,
                  style: _caption(context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _summary(TagOrder order) {
    final books = order.items
        .where((item) => !item.isBlank)
        .map((item) => item.bookTitle ?? AppStrings.nfcBookmark)
        .join(', ');
    final blank = order.extraBlank == 0
        ? ''
        : AppStrings.nfcBlankCount(order.extraBlank);
    return [books, blank].where((text) => text.isNotEmpty).join(' + ');
  }
}

class TagOrderDetailsScreen extends ConsumerStatefulWidget {
  const TagOrderDetailsScreen({required this.orderId, super.key});
  final String orderId;

  @override
  ConsumerState<TagOrderDetailsScreen> createState() =>
      _TagOrderDetailsScreenState();
}

class _TagOrderDetailsScreenState extends ConsumerState<TagOrderDetailsScreen> {
  bool _saving = false;

  Future<void> _confirm() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text(AppStrings.nfcCancelOrderTitle),
        actions: [
          TextButton(
            onPressed: () => dialog.pop(false),
            child: const Text(AppStrings.nfcKeepOrder),
          ),
          TextButton(
            onPressed: () => dialog.pop(true),
            child: const Text(AppStrings.nfcCancelOrder),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(cancelTagOrderProvider)(widget.orderId);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppException
                  ? error.message
                  : AppStrings.nfcCancelOrderUnavailable,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ownTagOrderProvider(widget.orderId));
    final order = state.value;
    return Scaffold(
      appBar: _bar(
        context,
        order == null ? AppStrings.nfcMyOrders : _code(order),
      ),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text(AppStrings.nfcOrderUnavailable)),
        data: (value) => value == null
            ? const Center(child: Text(AppStrings.nfcOrderUnavailable))
            : ListView(
                padding: _bodyPadding,
                children: [
                  Wrap(
                    spacing: AppTokens.space8,
                    runSpacing: AppTokens.space4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Badge(status: value.status),
                      Text(
                        AppStrings.nfcBookmarkCount(value.bookmarkCount),
                        style: _caption(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space16),
                  _Card(child: _Timeline(order: value)),
                  const SizedBox(height: AppTokens.space16),
                  _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          AppStrings.nfcOrderBooks,
                          style: _sectionTitle,
                        ),
                        for (final (index, item) in value.items.indexed) ...[
                          const SizedBox(height: AppTokens.space8),
                          _item(context, value, item, index),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.space16),
                  _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          AppStrings.nfcOrderRecipient,
                          style: _sectionTitle,
                        ),
                        const SizedBox(height: AppTokens.space4),
                        Text(
                          [
                            value.contactName,
                            value.contactPhone,
                          ].where((part) => part.isNotEmpty).join(' · '),
                          style: const TextStyle(
                            fontSize: AppTokens.space16,
                            height: 24 / 16,
                          ),
                        ),
                        if (value.address.isNotEmpty)
                          Text(
                            value.address,
                            style: _bodyText.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        if (value.note?.isNotEmpty == true) ...[
                          const SizedBox(height: AppTokens.space4),
                          Text(
                            AppStrings.nfcOrderNote(value.note!),
                            style: _bodyText.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.space16),
                  if (value.status == TagOrderStatus.pending)
                    OutlinedButton(
                      onPressed: _saving ? null : _confirm,
                      child: Text(
                        _saving
                            ? AppStrings.working
                            : AppStrings.nfcCancelOrder,
                      ),
                    )
                  else
                    Text(AppStrings.nfcPendingOnly, style: _caption(context)),
                ],
              ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    TagOrder order,
    TagOrderItem item,
    int index,
  ) {
    final colors = Theme.of(context).colorScheme;
    final title =
        item.bookTitle ??
        (item.isBlank ? AppStrings.nfcBlankBookmark : AppStrings.nfcBookmark);
    final name = AppStrings.nfcOrderedBookmark(order.code, index + 1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (item.isBlank)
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
          )
        else
          Stack(
            children: [
              ExcludeSemantics(
                child: BookCover(
                  BookDraft(title: title),
                  readingLayout: true,
                  placeholderColor: AppTokens.primary,
                  width: AppTokens.nfcSmallCoverWidth,
                  height: AppTokens.nfcSmallCoverHeight,
                ),
              ),
              if (item.tagId != null)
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
                title,
                style: item.isBlank
                    ? _bodyText
                    : bookTitleStyle(size: AppTokens.nfcBodySize),
              ),
              if (item.tagId != null || item.isBlank)
                Text(
                  item.isBlank ? AppStrings.nfcOrderBlankHint(name) : name,
                  style: _caption(context),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});
  final TagOrder order;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cancelled = order.status == TagOrderStatus.cancelled;
    final stages = cancelled
        ? [TagOrderStatus.pending, TagOrderStatus.cancelled]
        : [
            TagOrderStatus.pending,
            TagOrderStatus.processing,
            TagOrderStatus.shipped,
            TagOrderStatus.completed,
          ];
    return Column(
      children: [
        for (final (index, stage) in stages.indexed) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Icon(
                    _stepIcon(stage),
                    color: stage == TagOrderStatus.cancelled
                        ? colors.error
                        : _reached(stage)
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    size: AppTokens.space24,
                    fill: _reached(stage) && stage != TagOrderStatus.shipped
                        ? 1
                        : 0,
                  ),
                  if (index < stages.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(
                        top: AppTokens.nfcCaptionGap,
                      ),
                      child: Container(
                        width: AppTokens.nfcCaptionGap,
                        height: AppTokens.space32,
                        color: _reached(stages[index + 1])
                            ? colors.primary
                            : colors.outlineVariant,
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
                      stage == TagOrderStatus.pending
                          ? AppStrings.nfcOrderRequested
                          : _statusLabel(stage),
                      style: TextStyle(
                        color: _reached(stage)
                            ? colors.onSurface
                            : colors.onSurfaceVariant,
                        fontSize: AppTokens.space16,
                        height: 24 / 16,
                        letterSpacing: 0,
                      ),
                    ),
                    if (_detail(stage) case final detail?)
                      Text(detail, style: _caption(context)),
                  ],
                ),
              ),
            ],
          ),
          if (index < stages.length - 1)
            const SizedBox(height: AppTokens.space12),
        ],
      ],
    );
  }

  bool _reached(TagOrderStatus stage) =>
      order.status == TagOrderStatus.cancelled ||
      stage.index <= order.status.index;

  IconData _stepIcon(TagOrderStatus stage) {
    if (!_reached(stage)) return Symbols.radio_button_unchecked_rounded;
    if (stage == TagOrderStatus.shipped) return Symbols.local_shipping_rounded;
    if (stage == TagOrderStatus.cancelled) return Symbols.cancel_rounded;
    return Symbols.check_circle_rounded;
  }

  String? _detail(TagOrderStatus stage) {
    final event = order.history
        .where((event) => event.status == stage)
        .lastOrNull;
    final date =
        event?.at ?? (stage == TagOrderStatus.pending ? order.createdAt : null);
    final details = <String>[
      if (date != null) _date(date),
      if (event?.reason?.isNotEmpty == true) event!.reason!,
      if (stage == TagOrderStatus.processing &&
          order.items.any((item) => item.tagId != null))
        AppStrings.nfcWrittenCount(
          order.items.where((item) => item.tagId != null).length,
        ),
    ];
    if (details.isNotEmpty) return details.join(' · ');
    return stage == TagOrderStatus.completed
        ? AppStrings.nfcOrderCompletionHint
        : null;
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.status});
  final TagOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (icon, bg, ink) = switch (status) {
      TagOrderStatus.shipped => (
        Symbols.local_shipping_rounded,
        AppTokens.nfcLampSoft,
        AppTokens.nfcLampInk,
      ),
      TagOrderStatus.cancelled => (
        Symbols.cancel_rounded,
        AppTokens.nfcDangerSoft,
        colors.error,
      ),
      TagOrderStatus.pending => (
        Symbols.schedule_rounded,
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
      _ => (
        Symbols.check_circle_rounded,
        colors.primaryContainer,
        colors.primary,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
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
            Icon(icon, size: AppTokens.nfcBodySize, color: ink),
            const SizedBox(width: AppTokens.space4),
            Text(
              _statusLabel(status),
              style: _caption(context).copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      side: BorderSide(color: colors.outlineVariant),
    );
    return Material(
      color: colors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space16),
          child: child,
        ),
      ),
    );
  }
}

AppBar _bar(BuildContext context, String title) => AppBar(
  toolbarHeight: bookToolbarHeight(context),
  titleSpacing: 0,
  title: Text(
    title,
    style: const TextStyle(
      fontSize: AppTokens.nfcTitleSize,
      fontWeight: FontWeight.w600,
    ),
  ),
);
const _bodyPadding = EdgeInsets.fromLTRB(
  AppTokens.space16,
  AppTokens.space8,
  AppTokens.space16,
  AppTokens.space24,
);
const _sectionTitle = TextStyle(
  fontSize: AppTokens.space16,
  fontWeight: FontWeight.w600,
  height: 22 / 16,
  letterSpacing: 0,
);
const _bodyText = TextStyle(
  fontSize: AppTokens.nfcBodySize,
  height: 20 / 14,
  letterSpacing: 0,
);
TextStyle _caption(BuildContext context) => TextStyle(
  fontSize: AppTokens.space12,
  height: 16 / 12,
  fontWeight: FontWeight.w500,
  color: Theme.of(context).colorScheme.onSurfaceVariant,
  letterSpacing: 0,
);
String _code(TagOrder order) =>
    order.code.startsWith('#') ? order.code : '#${order.code}';
String _date(DateTime date) {
  final time = date.toLocal();
  return '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year}';
}

String _statusLabel(TagOrderStatus status) => switch (status) {
  TagOrderStatus.pending => AppStrings.nfcPending,
  TagOrderStatus.processing => AppStrings.nfcOrderProcessing,
  TagOrderStatus.shipped => AppStrings.nfcOrderDispatched,
  TagOrderStatus.completed => AppStrings.nfcOrderCompleted,
  TagOrderStatus.cancelled => AppStrings.nfcOrderCancelled,
};
