import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../books/presentation/book_visuals.dart';
import '../../entries/data/entries_repository.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import '../application/tag_router.dart';

class BookmarkSheetPage extends Page<void> {
  const BookmarkSheetPage({required this.tagId, super.key});

  final String tagId;

  @override
  Route<void> createRoute(BuildContext context) => ModalBottomSheetRoute<void>(
    settings: this,
    isScrollControlled: true,
    useSafeArea: true,
    modalBarrierColor: AppTokens.nfcScrim,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.space24),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    builder: (_) => _BookmarkSheet(tagId: tagId),
  );
}

class _BookmarkSheet extends ConsumerStatefulWidget {
  const _BookmarkSheet({required this.tagId});
  final String tagId;

  @override
  ConsumerState<_BookmarkSheet> createState() => _BookmarkSheetState();
}

class _BookmarkSheetState extends ConsumerState<_BookmarkSheet> {
  String get tagId => widget.tagId;
  bool _claiming = false;
  String? _claimError;

  Future<void> _claim() async {
    if (_claiming) return;
    setState(() {
      _claiming = true;
      _claimError = null;
    });
    try {
      await ref.read(bookmarkActionsProvider).claim(tagId);
      if (!mounted) return;
      ref.invalidate(tagRouteProvider(tagId));
      _openBinding();
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _claimError = error is AppException
              ? error.message
              : AppStrings.nfcWriteFailed,
        );
        if (_claimError == AppStrings.nfcClaimLost) {
          ref.invalidate(tagRouteProvider(tagId));
        }
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  void _openBinding() => context.pushReplacement('/bookmarks/$tagId/bind');

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final route = ref.watch(tagRouteProvider(tagId));
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppTokens.space32),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space24,
          AppTokens.space12,
          AppTokens.space24,
          0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: AppTokens.space32,
                height: AppTokens.space4,
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(AppTokens.space4 / 2),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            ...route.when(
              loading: () => [
                _header(context, AppStrings.nfcReceived),
                const SizedBox(height: AppTokens.space24),
                const Center(child: CircularProgressIndicator()),
              ],
              error: (_, _) => [
                _header(context, AppStrings.nfcReceived),
                const SizedBox(height: AppTokens.space16),
                Text(
                  AppStrings.nfcUnavailable,
                  textAlign: TextAlign.center,
                  style: _body(colors),
                ),
                const SizedBox(height: AppTokens.space16),
                OutlinedButton(
                  style: _outlineStyle(context),
                  onPressed: () => ref.invalidate(tagRouteProvider(tagId)),
                  child: const Text(AppStrings.retry),
                ),
              ],
              data: (value) => switch (value) {
                Bound() => _bound(context, value),
                Foreign() => _status(
                  context,
                  title: AppStrings.nfcForeign,
                  description: AppStrings.nfcForeignDescription,
                  icon: Symbols.lock,
                  background: AppTokens.nfcDangerSoft,
                  foreground: colors.error,
                  subdued: true,
                ),
                Claimable() => _status(
                  context,
                  title: AppStrings.nfcClaimPrompt,
                  description: AppStrings.nfcClaimDescription,
                  icon: Symbols.bookmark,
                  background: AppTokens.nfcLampSoft,
                  foreground: AppTokens.nfcLampInk,
                  claimable: true,
                  onAction: _claiming ? null : _claim,
                ),
                Revoked() => _status(
                  context,
                  title: AppStrings.nfcRevoked,
                  icon: Symbols.block,
                  background: AppTokens.nfcDangerSoft,
                  foreground: colors.error,
                ),
                Unbound() => _status(
                  context,
                  title: AppStrings.nfcUnbound,
                  bindable: true,
                  onAction: _openBinding,
                  icon: Symbols.bookmark,
                  background: colors.primaryContainer,
                  foreground: colors.primary,
                ),
                Invalid() => _status(
                  context,
                  title: AppStrings.nfcInvalid,
                  icon: Symbols.error,
                  background: AppTokens.nfcDangerSoft,
                  foreground: colors.error,
                ),
                PreviewTag() => [
                  _header(context, AppStrings.nfcDemoTitle),
                  const SizedBox(height: AppTokens.space16),
                  Text(
                    AppStrings.nfcDemoResult(tagId),
                    textAlign: TextAlign.center,
                    style: _body(colors),
                  ),
                  const SizedBox(height: AppTokens.space16),
                  OutlinedButton(
                    style: _outlineStyle(context),
                    onPressed: () => _close(context),
                    child: const Text(AppStrings.nfcDemoDone),
                  ),
                ],
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String label, {bool subdued = false}) {
    final colors = Theme.of(context).colorScheme;
    final ink = subdued ? colors.onSurfaceVariant : colors.primary;
    return Row(
      children: [
        Icon(Symbols.nfc_rounded, size: AppTokens.nfcHeaderIcon, color: ink),
        const SizedBox(width: AppTokens.space8),
        Expanded(
          child: Text(
            label,
            style: _body(colors)
                .copyWith(color: ink, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  List<Widget> _bound(BuildContext context, Bound result) {
    final colors = Theme.of(context).colorScheme;
    final book = result.book;
    final label = result.label?.trim();
    final latestNote = ref
        .watch(entriesStreamProvider)
        .value
        ?.where(
          (entry) => entry.bookId == book.id && entry.type == EntryType.note,
        )
        .firstOrNull;
    final session = ref.watch(activeSessionProvider).value;
    final alreadyReading =
        session?.kind == SessionKind.read && session?.bookId == book.id;
    return [
      _header(
        context,
        label == null || label.isEmpty
            ? AppStrings.nfcReceived
            : AppStrings.nfcReceivedWithLabel(label),
      ),
      const SizedBox(height: AppTokens.space16),
      Row(
        children: [
          Stack(
            children: [
              BookCover(
                book.draft,
                readingLayout: true,
                width: AppTokens.nfcCoverWidth,
                height: AppTokens.nfcCoverHeight,
              ),
              Positioned(
                top: 0,
                right: AppTokens.space8,
                child: SvgPicture.asset(
                  'assets/figma/nfc-book-ribbon.svg',
                  excludeFromSemantics: true,
                ),
              ),
            ],
          ),
          const SizedBox(width: AppTokens.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(book.title, style: _title(colors)),
                if (book.authors.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.space4),
                  Text(book.authors.join(', '), style: _body(colors)),
                ],
                const SizedBox(height: AppTokens.space4),
                Text(_progress(context, result), style: _body(colors)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: AppTokens.space16),
      if (latestNote != null) ...[
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    AppStrings.nfcLatestNote,
                    if (latestNote.page case final page?)
                      AppStrings.readingFromPage(page),
                  ].join(' · '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppTokens.space4),
                Text(
                  latestNote.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: _body(colors),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space16),
      ],
      if (alreadyReading)
        FilledButton(
          onPressed: () => context.pushReplacement('/read/finish'),
          child: const Text(AppStrings.sessionFinish),
        )
      else
        _BookmarkCountdown(
          key: ValueKey((widget.tagId, book.id)),
          onStart: () => context.pushReplacement(
            Uri(
              path: '/read',
              queryParameters: {'tag': widget.tagId, 'confirm': '1'},
            ).toString(),
            extra: book,
          ),
        ),
      const SizedBox(height: AppTokens.space16),
      OutlinedButton(
        style: _outlineStyle(context),
        onPressed: () =>
            context.pushReplacement('/books/${Uri.encodeComponent(book.id)}'),
        child: const Text(AppStrings.nfcOpenBook),
      ),
    ];
  }

  List<Widget> _status(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color background,
    required Color foreground,
    String? description,
    bool subdued = false,
    bool claimable = false,
    bool bindable = false,
    VoidCallback? onAction,
  }) {
    final colors = Theme.of(context).colorScheme;
    return [
      _header(context, AppStrings.nfcReceivedReadora, subdued: subdued),
      const SizedBox(height: AppTokens.space16),
      Center(
        child: CircleAvatar(
          radius: AppTokens.authStatusIconRadius,
          backgroundColor: background,
          child: Icon(icon, size: AppTokens.space48, color: foreground),
        ),
      ),
      const SizedBox(height: AppTokens.space16),
      Text(title, textAlign: TextAlign.center, style: _title(colors)),
      if (description != null) ...[
        const SizedBox(height: AppTokens.space16),
        Text(description, textAlign: TextAlign.center, style: _body(colors)),
      ],
      const SizedBox(height: AppTokens.space16),
      if (claimable || bindable) ...[
        if (_claimError case final error?) ...[
          Text(
            error,
            textAlign: TextAlign.center,
            style: _body(colors).copyWith(color: colors.error),
          ),
          const SizedBox(height: AppTokens.space8),
        ],
        FilledButton.icon(
          onPressed: onAction,
          icon: _claiming
              ? const SizedBox.square(
                  dimension: AppTokens.space16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Symbols.check),
          label: Text(
            claimable ? AppStrings.nfcClaim : AppStrings.nfcBindTitle,
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        SizedBox(
          height: AppTokens.tapTarget,
          child: TextButton(
            onPressed: () => _close(context),
            child: const Text(AppStrings.nfcLater),
          ),
        ),
      ] else
        OutlinedButton(
          style: _outlineStyle(context),
          onPressed: () => _close(context),
          child: const Text(AppStrings.nfcClose),
        ),
    ];
  }

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  ButtonStyle _outlineStyle(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton.styleFrom(
      side: BorderSide(color: colors.outlineVariant),
      foregroundColor: colors.onSurface,
    );
  }

  TextStyle _title(ColorScheme colors) => TextStyle(
    color: colors.onSurface,
    fontSize: AppTokens.nfcTitleSize,
    fontWeight: FontWeight.w600,
    height: 26 / 19,
    letterSpacing: 0,
  );

  TextStyle _body(ColorScheme colors) => TextStyle(
    color: colors.onSurfaceVariant,
    fontSize: AppTokens.nfcBodySize,
    height: 20 / 14,
    letterSpacing: 0,
  );

  String _progress(BuildContext context, Bound result) {
    final book = result.book;
    final pages = book.draft.pageCount;
    final label = AppStrings.nfcPage(book.currentPage, pages);
    final last = book.lastSessionAt?.toLocal();
    if (last == null) return label;
    final today = DateUtils.dateOnly(DateTime.now());
    final date = DateUtils.dateOnly(last);
    final lastRead = date == today
        ? AppStrings.nfcToday
        : date == DateTime(today.year, today.month, today.day - 1)
        ? AppStrings.nfcYesterday
        : MaterialLocalizations.of(context).formatCompactDate(last);
    return AppStrings.nfcProgress(label, lastRead);
  }
}

class _BookmarkCountdown extends StatefulWidget {
  const _BookmarkCountdown({required this.onStart, super.key});
  final VoidCallback onStart;

  @override
  State<_BookmarkCountdown> createState() => _BookmarkCountdownState();
}

class _BookmarkCountdownState extends State<_BookmarkCountdown> {
  static const _duration = 3;
  int _remaining = _duration;
  Timer? _timer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remaining == 1) {
        _start();
      } else {
        setState(() => _remaining--);
      }
    });
  }

  void _start() {
    _timer?.cancel();
    if (_started || !mounted || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _started = true;
    widget.onStart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton(
        onPressed: _start,
        child: Row(
          children: [
            SizedBox.square(
              dimension: AppTokens.space20,
              child: CircularProgressIndicator(
                value: _remaining / _duration,
                color: Theme.of(context).colorScheme.onPrimary,
                strokeWidth: 2,
                semanticsLabel: AppStrings.nfcStartCountdown(_remaining),
              ),
            ),
            Expanded(
              child: Text(
                AppStrings.nfcStartCountdown(_remaining),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(width: AppTokens.space20),
          ],
        ),
      ),
      const SizedBox(height: AppTokens.space12),
      Text(
        AppStrings.nfcCountdownCancelHint,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
