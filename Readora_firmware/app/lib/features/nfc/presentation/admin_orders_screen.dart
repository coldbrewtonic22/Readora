import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/nfc_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../application/admin_tag_writer.dart';
import '../application/tag_orders.dart';
import '../domain/bookmark_tag.dart';
import '../domain/tag_order.dart';

class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  TagOrderStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final orders = ref.watch(adminTagOrdersProvider);
    final name = ref.watch(currentUserProvider).value?.displayName.trim() ?? '';
    final words = name.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final initials = [
      if (words.isNotEmpty) words.first,
      if (words.length > 1) words.last,
    ].map((word) => word.characters.first.toUpperCase()).join();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: bookToolbarHeight(context),
        title: const AdminTitle(AppStrings.nfcAdminOrders, main: true),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space16),
            child: CircleAvatar(
              radius: AppTokens.space16,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: initials.isEmpty
                  ? const Icon(Symbols.person)
                  : Text(initials, style: _caption(colors.primary)),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AdminNavigationBar(),
      body: orders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(adminTagOrdersProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (items) {
          final shown = items
              .where((order) => _filter == null || order.status == _filter)
              .toList();
          final adminRejection = shown
              .where(
                (order) =>
                    order.status == TagOrderStatus.cancelled &&
                    _event(
                          order,
                          TagOrderStatus.cancelled,
                        )?.reason?.isNotEmpty ==
                        true &&
                    _event(order, TagOrderStatus.cancelled)?.by != order.uid,
              )
              .firstOrNull;
          return ListView(
            padding: _insets,
            children: [
              const SizedBox(height: 6),
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space12,
                children: [
                  for (final filter in <TagOrderStatus?>[
                    null,
                    ...TagOrderStatus.values,
                  ])
                    _OrderFilter(
                      selected: filter == _filter,
                      label: filter == null
                          ? AppStrings.nfcAdminAll(items.length)
                          : _status(filter),
                      onTap: () => setState(() => _filter = filter),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              if (shown.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppTokens.space16),
                  child: Text(AppStrings.nfcEmptyOrders),
                ),
              for (final order in shown)
                InkWell(
                  onTap: () => context.push(
                    '/admin/orders/${Uri.encodeComponent(order.id)}',
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppTokens.space4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.code,
                                  style: _label(colors.onSurface),
                                ),
                                Text(
                                  '${order.contactName.isNotEmpty ? order.contactName : order.userName} · ${order.items.isNotEmpty && order.items.every((item) => item.bookTitle == null) ? AppStrings.nfcBlankCount(order.bookmarkCount) : AppStrings.nfcBookmarkCount(order.bookmarkCount)}',
                                  style: _caption(colors.onSurfaceVariant),
                                ),
                                if (order.createdAt case final date?)
                                  Text(
                                    _date(date),
                                    style: _caption(colors.onSurfaceVariant),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppTokens.space8),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _status(order.status),
                                  style: _caption(colors.primary),
                                ),
                                if (_event(order, order.status)?.at
                                    case final updated?)
                                  if (order.status != TagOrderStatus.pending)
                                    Text(
                                      order.status == TagOrderStatus.cancelled
                                          ? AppStrings.nfcAdminCancelledBy(
                                              _event(order, order.status)?.by ==
                                                  order.uid,
                                              _date(updated, short: true),
                                            )
                                          : _date(updated, short: true),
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
              if (adminRejection != null)
                _Panel(
                  muted: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.nfcAdminOrderReason(adminRejection.code),
                        style: _caption(colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: AppTokens.space4),
                      Text(
                        _event(
                          adminRejection,
                          TagOrderStatus.cancelled,
                        )!.reason!,
                        style: _label(colors.onSurface),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppTokens.space4),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space16,
                    ),
                    foregroundColor: colors.onSurface,
                    side: BorderSide(color: colors.outlineVariant),
                    textStyle: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                  onPressed: () => context.push('/admin/bookmark-stock'),
                  icon: const Icon(Symbols.inventory_2_rounded),
                  label: const Text(AppStrings.nfcAdminStock),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminOrderDetailsScreen extends ConsumerStatefulWidget {
  const AdminOrderDetailsScreen({required this.id, super.key});
  final String id;

  @override
  ConsumerState<AdminOrderDetailsScreen> createState() =>
      _AdminOrderDetailsScreenState();
}

class _AdminOrderDetailsScreenState
    extends ConsumerState<AdminOrderDetailsScreen> {
  bool _working = false;
  int? _writeIndex;
  bool _writingTag = false;
  late final StreamSubscription<void> _tagWriting;

  @override
  void initState() {
    super.initState();
    _tagWriting = ref.read(nfcServiceProvider).writing.listen((_) {
      if (mounted && _writeIndex != null) {
        setState(() => _writingTag = true);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_tagWriting.cancel());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {int? writeIndex}) async {
    if (_working) return;
    setState(() {
      _working = true;
      _writeIndex = writeIndex;
      _writingTag = false;
    });
    try {
      await action();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppException
                  ? error.message
                  : AppStrings.nfcAdminFulfillError,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _working = false;
          _writeIndex = null;
        });
      }
    }
  }

  Future<void> _cancel() async {
    var reason = '';
    final note = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text(AppStrings.nfcCancelOrderTitle),
          content: TextField(
            autofocus: true,
            maxLength: 250,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: AppStrings.nfcAdminCancelReason,
            ),
            onChanged: (value) => update(() => reason = value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: reason.isEmpty
                  ? null
                  : () => Navigator.pop(context, reason),
              child: const Text(AppStrings.nfcCancelOrder),
            ),
          ],
        ),
      ),
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref.read(progressTagOrderProvider)(
        widget.id,
        TagOrderStatus.cancelled,
        reason: note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final state = ref.watch(adminTagOrderProvider(widget.id));
    final uid = ref.watch(currentUidProvider);
    return PopScope(
      canPop: !_working,
      child: Scaffold(
        bottomNavigationBar: AdminNavigationBar(enabled: !_working),
        appBar: AppBar(
          toolbarHeight: bookToolbarHeight(context),
          titleSpacing: 0,
          title: AdminTitle(state.value?.code ?? AppStrings.nfcAdminOrders),
        ),
        body: state.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text(AppStrings.nfcOrderUnavailable)),
          data: (order) {
            if (order == null) {
              return const Center(child: Text(AppStrings.nfcOrderUnavailable));
            }
            final assigned = uid != null && order.handledBy == uid;
            final canWrite =
                assigned && order.status == TagOrderStatus.processing;
            final firstImplicit = order.items.indexWhere(
              (item) => item.isImplicit,
            );
            final canShip =
                canWrite &&
                order.items.isNotEmpty &&
                order.items.every((item) => item.tagId != null);
            return ListView(
              padding: _insets,
              children: [
                _Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.contactName,
                                  style: _label(colors.onSurface),
                                ),
                                Text(
                                  order.contactPhone,
                                  style: _caption(colors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          _pill(
                            colors,
                            _status(order.status),
                            active: order.status == TagOrderStatus.processing,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        order.address,
                        style: _label(colors.onSurfaceVariant)
                            .copyWith(fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                Text(
                  AppStrings.nfcAdminWriteCount(order.bookmarkCount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppTokens.space16,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                for (final (index, item) in order.items.indexed) ...[
                  _AdminOrderItem(
                    item: item,
                    waiting: _writeIndex == index,
                    writing: _writeIndex == index && _writingTag,
                    write:
                        canWrite &&
                            item.tagId == null &&
                            (!item.isImplicit || index == firstImplicit)
                        ? () => _run(
                            () => ref.read(writeOrderTagProvider)(order, index),
                            writeIndex: index,
                          )
                        : null,
                    disabled: _working,
                  ),
                  const SizedBox(height: AppTokens.space8),
                ],
                if (order.status == TagOrderStatus.pending)
                  FilledButton.icon(
                    onPressed: _working
                        ? null
                        : () => _run(
                            () => ref.read(acceptTagOrderProvider)(widget.id),
                          ),
                    icon: const Icon(Symbols.check_rounded),
                    label: const Text(AppStrings.nfcAcceptOrder),
                  )
                else if (order.status == TagOrderStatus.processing)
                  FilledButton.icon(
                    onPressed: _working || !canShip
                        ? null
                        : () => _run(
                            () => ref.read(progressTagOrderProvider)(
                              order.id,
                              TagOrderStatus.shipped,
                            ),
                          ),
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: colors.primary.withValues(
                        alpha: 0.38,
                      ),
                      disabledForegroundColor: colors.onPrimary,
                    ),
                    icon: const Icon(Symbols.local_shipping_rounded),
                    label: const Text(AppStrings.nfcAdminMarkShipped),
                  )
                else if (assigned && order.status == TagOrderStatus.shipped)
                  FilledButton.icon(
                    onPressed: _working
                        ? null
                        : () => _run(
                            () => ref.read(progressTagOrderProvider)(
                              order.id,
                              TagOrderStatus.completed,
                            ),
                          ),
                    icon: const Icon(Symbols.check_rounded),
                    label: const Text(AppStrings.nfcOrderCompleted),
                  ),
                if (order.status == TagOrderStatus.pending || canWrite) ...[
                  const SizedBox(height: AppTokens.space8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space16,
                        ),
                        foregroundColor: colors.onSurface,
                        side: BorderSide(color: colors.outlineVariant),
                        textStyle: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      onPressed: _working ? null : _cancel,
                      icon: const Icon(Symbols.close_rounded),
                      label: const Text(AppStrings.nfcCancelOrder),
                    ),
                  ),
                ],
                if (order.history.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.space16),
                  _Panel(child: _OrderHistory(events: order.history)),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AdminOrderItem extends StatelessWidget {
  const _AdminOrderItem({
    required this.item,
    required this.waiting,
    required this.writing,
    required this.write,
    required this.disabled,
  });

  final TagOrderItem item;
  final bool waiting, writing, disabled;
  final VoidCallback? write;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = item.bookTitle ?? AppStrings.nfcBlankBookmark;
    final label = item.tagId != null
        ? AppStrings.nfcAdminWritten
        : writing
        ? AppStrings.nfcAdminWriting
        : waiting
        ? AppStrings.nfcAdminWaiting
        : AppStrings.nfcAdminNotWritten;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              BookCover(
                BookDraft(title: title),
                readingLayout: true,
                placeholderColor: AppTokens.nfcCoverBrown,
                width: AppTokens.nfcSmallCoverWidth,
                height: AppTokens.nfcSmallCoverHeight,
              ),
              const SizedBox(width: AppTokens.space8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _label(colors.onSurface)),
                    Text(
                      AppStrings.nfcBookmarkCount(1),
                      style: _caption(colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              _pill(
                colors,
                label,
                active: waiting,
                complete: item.tagId != null,
                showCheck: item.tagId != null,
              ),
            ],
          ),
          if (waiting) ...[
            const SizedBox(height: AppTokens.space8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppTokens.nfcLampSoft,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space12,
                  vertical: AppTokens.space4,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Symbols.nfc_rounded,
                      color: AppTokens.nfcLampInk,
                    ),
                    const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Text(
                        writing
                            ? AppStrings.nfcAdminWritingTag
                            : AppStrings.nfcAdminWaitForTag,
                        style: _label(AppTokens.nfcLampInk),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (write != null) ...[
            const SizedBox(height: AppTokens.space8),
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                disabledBackgroundColor: colors.primaryContainer,
                disabledForegroundColor: colors.primary,
              ),
              onPressed: disabled ? null : write,
              icon: const Icon(Symbols.nfc_rounded),
              label: const Text(AppStrings.nfcAdminWriteTag),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderHistory extends StatelessWidget {
  const _OrderHistory({required this.events});

  final List<TagOrderEvent> events;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final locale = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.nfcAdminOrderHistory,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final event in events.reversed) ...[
          const SizedBox(height: AppTokens.space12),
          Text(
            event.status == TagOrderStatus.pending
                ? AppStrings.nfcOrderRequested
                : _status(event.status),
            style: _label(colors.onSurface),
          ),
          if (event.at case final at?)
            Text(
              '${_date(at)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()), alwaysUse24HourFormat: true)}',
              style: _caption(colors.onSurfaceVariant),
            ),
          if (event.reason case final reason? when reason.isNotEmpty)
            Text(reason, style: _caption(colors.onSurfaceVariant)),
        ],
      ],
    );
  }
}

class AdminBookmarkStockScreen extends ConsumerStatefulWidget {
  const AdminBookmarkStockScreen({super.key});

  @override
  ConsumerState<AdminBookmarkStockScreen> createState() =>
      _AdminBookmarkStockScreenState();
}

class _AdminBookmarkStockScreenState
    extends ConsumerState<AdminBookmarkStockScreen> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stock = ref.watch(adminStockProvider);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: bookToolbarHeight(context),
        titleSpacing: 0,
        title: const AdminTitle(AppStrings.nfcAdminStock),
      ),
      bottomNavigationBar: const AdminNavigationBar(),
      body: stock.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(adminStockProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (all) {
          final unclaimed = all.where((tag) => tag.ownerUid == null).toList();
          final claimed = all.where((tag) => tag.ownerUid != null).toList();
          final shown = [
            ...unclaimed,
            ...(_showAll ? claimed : claimed.take(1)),
          ];
          final counts = [
            (all.length, AppStrings.nfcStockWritten),
            (claimed.length, AppStrings.nfcStockClaimed),
            (unclaimed.length, AppStrings.nfcStockUnclaimed),
          ];
          return ListView(
            padding: _insets,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (index, count) in counts.indexed) ...[
                    if (index > 0) const SizedBox(width: AppTokens.space8),
                    Expanded(
                      child: _Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${count.$1}',
                              style: TextStyle(
                                fontSize: AppTokens.space24,
                                height: 32 / 24,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppTokens.space4),
                            Text(
                              count.$2,
                              style: _caption(colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppTokens.space8),
              FilledButton.icon(
                onPressed: () => showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => const _WriteStockBatchDialog(),
                ),
                icon: const Icon(Symbols.nfc_rounded),
                label: const Text(AppStrings.nfcStockBatch),
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                AppStrings.nfcStockList,
                style: const TextStyle(
                  fontSize: 16,
                  height: 22 / 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTokens.space8),
              _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (shown.isEmpty)
                      Text(
                        AppStrings.nfcStockEmpty,
                        style: _caption(colors.onSurfaceVariant),
                      ),
                    for (final (index, tag) in shown.indexed) ...[
                      if (index > 0) const Divider(),
                      _StockTagRow(tag),
                    ],
                    if (!_showAll && claimed.length > 1) ...[
                      const Divider(),
                      InkWell(
                        onTap: () => setState(() => _showAll = true),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppTokens.space4,
                          ),
                          child: Text(
                            AppStrings.nfcStockRemaining(claimed.length - 1),
                            style: _caption(colors.onSurfaceVariant),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StockTagRow extends ConsumerWidget {
  const _StockTagRow(this.tag);
  final BookmarkTag tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final owner = tag.ownerUid;
    final date = owner == null ? tag.createdAt : tag.claimedAt;
    final name = owner == null
        ? null
        : ref.watch(stockOwnerProvider(owner)).value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.space12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tag.id, style: _label(colors.onSurface)),
                if (date != null)
                  Text(
                    owner == null
                        ? AppStrings.nfcStockRecorded(_date(date))
                        : AppStrings.nfcStockReceived(name, _date(date)),
                    style: _caption(colors.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          _pill(
            colors,
            owner == null
                ? AppStrings.nfcStockUnclaimed
                : AppStrings.nfcStockClaimed,
            active: owner == null,
            complete: owner != null,
          ),
        ],
      ),
    );
  }
}

class _WriteStockBatchDialog extends ConsumerStatefulWidget {
  const _WriteStockBatchDialog();

  @override
  ConsumerState<_WriteStockBatchDialog> createState() =>
      _WriteStockBatchDialogState();
}

class _WriteStockBatchDialogState
    extends ConsumerState<_WriteStockBatchDialog> {
  int _written = 0;
  bool _writing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _write();
    });
  }

  Future<void> _write() async {
    if (_writing) return;
    setState(() {
      _writing = true;
      _error = null;
    });
    try {
      await ref.read(writeStockTagProvider)();
      if (mounted) setState(() => _written++);
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppException
              ? error.message
              : AppStrings.nfcAdminFulfillError,
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_writing,
      child: AlertDialog(
        title: const Text(AppStrings.nfcStockBatch),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.nfcStockBatchCount(_written)),
            if (_writing) const Text(AppStrings.nfcAdminWaitForTag),
            if (_error case final error?) Text(error),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _writing ? null : () => Navigator.pop(context),
            child: Text(MaterialLocalizations.of(context).closeButtonLabel),
          ),
          FilledButton(
            onPressed: _writing ? null : _write,
            child: Text(
              _error != null ? AppStrings.retry : AppStrings.nfcStockWriteNext,
            ),
          ),
        ],
      ),
    );
  }
}

class AdminTitle extends StatelessWidget {
  const AdminTitle(this.title, {this.main = false, super.key});
  final String title;
  final bool main;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: main ? AppTokens.space24 : AppTokens.nfcTitleSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: AppTokens.space8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(AppTokens.radiusPill),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.space8,
              vertical: AppTokens.space4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Symbols.admin_panel_settings_rounded,
                  size: AppTokens.nfcBodySize,
                  color: colors.primary,
                ),
                const SizedBox(width: AppTokens.space4),
                Text(AppStrings.nfcAdminRole, style: _caption(colors.primary)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AdminNavigationBar extends StatelessWidget {
  const AdminNavigationBar({this.enabled = true, this.selected = 3, super.key});
  final int selected;
  final bool enabled;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tabs = <(IconData, String, String)>[
      (Symbols.dashboard_rounded, AppStrings.adminOverview, '/admin'),
      (Symbols.group_rounded, AppStrings.nfcAdminUsers, '/admin/users'),
      (Symbols.menu_book_rounded, AppStrings.nfcAdminCatalog, '/admin/catalog'),
      (Symbols.nfc_rounded, AppStrings.nfcBookmark, '/admin/orders'),
      (Symbols.router_rounded, AppStrings.nfcAdminDevices, '/admin/devices'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final (index, tab) in tabs.indexed)
              Expanded(
                child: InkWell(
                  onTap: enabled && (index != selected || selected == 3)
                      ? () => context.go(tab.$3)
                      : null,
                  child: SizedBox(
                    height: selected == 3 ? 72 : 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (index == selected)
                          Positioned(
                            top: AppTokens.space4,
                            child: SvgPicture.asset(
                              'assets/figma/tab-ribbon.svg',
                              excludeFromSemantics: true,
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppTokens.space16,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                tab.$1,
                                color: index == selected
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                              Text(
                                tab.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _caption(
                                  index == selected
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
          ],
        ),
      ),
    );
  }
}

class _OrderFilter extends StatelessWidget {
  const _OrderFilter({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? colors.primaryContainer
            : colors.surfaceContainerHighest,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: selected ? 12 : 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Symbols.check_rounded, size: 16, color: foreground),
                    const SizedBox(width: AppTokens.space4),
                  ],
                  Text(label, style: _label(foreground)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.muted = false});
  final Widget child;
  final bool muted;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppTokens.space12),
      decoration: BoxDecoration(
        color: muted ? colors.surfaceContainerHighest : colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      child: child,
    );
  }
}

Widget _pill(
  ColorScheme colors,
  String label, {
  bool active = false,
  bool complete = false,
  bool showCheck = false,
}) => DecoratedBox(
  decoration: BoxDecoration(
    color: active
        ? AppTokens.nfcLampSoft
        : complete
        ? colors.primaryContainer
        : colors.surfaceContainerHighest,
    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppTokens.space8,
      vertical: AppTokens.space4,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCheck) ...[
          Icon(Symbols.check_rounded, size: 12, color: colors.primary),
          const SizedBox(width: 2),
        ],
        Text(
          label,
          style: _caption(
            active
                ? AppTokens.nfcLampInk
                : complete
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ],
    ),
  ),
);
const _insets = EdgeInsets.fromLTRB(
  AppTokens.space16,
  AppTokens.space8,
  AppTokens.space16,
  AppTokens.space16,
);
TagOrderEvent? _event(TagOrder order, TagOrderStatus status) =>
    order.history.where((event) => event.status == status).lastOrNull;
String _status(TagOrderStatus status) => switch (status) {
  TagOrderStatus.pending => AppStrings.nfcPending,
  TagOrderStatus.processing => AppStrings.nfcOrderProcessing,
  TagOrderStatus.shipped => AppStrings.nfcOrderDispatched,
  TagOrderStatus.completed => AppStrings.nfcOrderCompleted,
  TagOrderStatus.cancelled => AppStrings.nfcOrderCancelled,
};
String _date(DateTime date, {bool short = false}) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return short ? '$day/$month' : '$day/$month/${local.year}';
}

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
