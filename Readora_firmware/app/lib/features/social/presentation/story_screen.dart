import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/widgets/readora_panel.dart';
import '../../books/domain/book.dart';
import '../../books/presentation/book_visuals.dart';
import '../data/story_export.dart';
import '../domain/community.dart';

class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({super.key, required this.content});
  final CommunityContent content;

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  static const _maximumExcerpt = 220;
  final _art = GlobalKey();
  late bool _cover = widget.content.kind == CommunityPostKind.book;
  late String _excerpt = String.fromCharCodes(
    widget.content.text.runes.take(_maximumExcerpt),
  );
  bool _busy = false;
  String? _saved;
  String? _error;

  Future<Uint8List> _render() async {
    final boundary =
        _art.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(
      pixelRatio: 1080 / boundary.size.width,
    );
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  Future<void> _export({required bool instagram}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final exporter = ref.read(storyExportProvider);
    try {
      final png = await _render();
      if (instagram) {
        if (!await exporter.openInstagram(png) && mounted) {
          setState(() => _error = AppStrings.storyInstagramUnavailable);
        }
      } else {
        final target = await exporter.save(png);
        if (mounted) setState(() => _saved = target);
      }
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.storySaveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose() async {
    final source = widget.content.text;
    final selection = await showDialog<String>(
      context: context,
      builder: (context) =>
          _ExcerptDialog(source: source, limit: _maximumExcerpt),
    );
    if (mounted && selection != null) setState(() => _excerpt = selection);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = widget.content;
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.storyCreate)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space16,
        ),
        children: [
          if (_saved != null)
            _notice(
              AppStrings.storySaved,
              _saved == 'gallery'
                  ? AppStrings.storySavedHint
                  : AppStrings.storySavedFile,
            )
          else ...[
            ReadoraSegments<bool>(
              options: const {
                true: AppStrings.storyCover,
                false: AppStrings.storyText,
              },
              disabled: {if (content.text.isEmpty) false},
              selected: _cover,
              onSelected: _busy
                  ? null
                  : (cover) => setState(() => _cover = cover),
            ),
            const SizedBox(height: AppTokens.space8),
            LayoutBuilder(
              builder: (context, constraints) => Center(
                child: SizedBox(
                  width: math.min(
                    constraints.maxWidth,
                    AppTokens.storyPreviewWidth,
                  ),
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: RepaintBoundary(
                      key: _art,
                      child: MediaQuery.withNoTextScaling(
                        child: _StoryArt(
                          content: content,
                          cover: _cover,
                          excerpt: _excerpt,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!_cover) ...[
              const SizedBox(height: AppTokens.space16),
              TextButton(
                onPressed: _busy ? null : _choose,
                child: const Text(AppStrings.storyChooseExcerpt),
              ),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: AppTokens.space12),
                child: Text(error, style: TextStyle(color: colors.error)),
              ),
          ],
        ],
      ),
      bottomNavigationBar: ReadoraFooter(
        child: _saved != null
            ? FilledButton.tonal(
                onPressed: () => setState(() => _saved = null),
                child: const Text(AppStrings.storyBack),
              )
            : Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _export(instagram: true),
                      child: const Text(AppStrings.storyInstagram),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: _busy ? null : () => _export(instagram: false),
                      child: const Text(AppStrings.storySave),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _notice(String title, String detail) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppTokens.space16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppTokens.space4),
          Text(detail),
        ],
      ),
    );
  }
}

class _StoryArt extends StatelessWidget {
  const _StoryArt({
    required this.content,
    required this.cover,
    required this.excerpt,
  });
  final CommunityContent content;
  final bool cover;
  final String excerpt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft =
        content.book?.draft ??
        BookDraft(title: content.title, authors: content.authors);
    final ink = cover ? AppTokens.ink : AppTokens.readingInk;
    final muted = cover ? AppTokens.ink2 : AppTokens.readingMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cover ? AppTokens.paper : AppTokens.readingNight,
        border: Border.all(color: AppTokens.line),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space24,
          vertical: AppTokens.space48,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppStrings.storyBrand,
              style: theme.textTheme.labelLarge?.copyWith(
                color: cover ? AppTokens.primary : AppTokens.lamp,
              ),
            ),
            if (cover) ...[
              Flexible(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: BookCover(
                      draft,
                      width: 120,
                      height: 180,
                      readingLayout: true,
                    ),
                  ),
                ),
              ),
              Text(
                content.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: bookTitleStyle(size: 30).copyWith(color: ink),
              ),
              Text(
                content.authors.join(', '),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: muted),
              ),
            ] else ...[
              Text(
                AppStrings.storyQuoteMark,
                style: bookTitleStyle(size: 24).copyWith(color: AppTokens.lamp),
              ),
              Flexible(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    excerpt,
                    maxLines: 9,
                    overflow: TextOverflow.ellipsis,
                    style: AppTokens.quoteItalic.copyWith(color: ink),
                  ),
                ),
              ),
              Row(
                children: [
                  BookCover(draft, width: 40, height: 60, readingLayout: true),
                  const SizedBox(width: AppTokens.space8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          content.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: bookTitleStyle().copyWith(color: ink),
                        ),
                        Text(
                          content.authors.join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            Text(
              cover ? AppStrings.storySourceBook : AppStrings.storySourceText,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExcerptDialog extends StatefulWidget {
  const _ExcerptDialog({required this.source, required this.limit});
  final String source;
  final int limit;

  @override
  State<_ExcerptDialog> createState() => _ExcerptDialogState();
}

class _ExcerptDialogState extends State<_ExcerptDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.source,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(AppStrings.storyChooseExcerpt),
      content: TextField(controller: _text, readOnly: true, maxLines: 8),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(AppStrings.v2Cancel),
        ),
        FilledButton(
          onPressed: () {
            final selection = _text.selection;
            final text = selection.isValid && !selection.isCollapsed
                ? selection.textInside(widget.source)
                : widget.source;
            Navigator.pop(
              context,
              String.fromCharCodes(text.trim().runes.take(widget.limit)),
            );
          },
          child: const Text(AppStrings.v2Confirm),
        ),
      ],
    );
  }
}
