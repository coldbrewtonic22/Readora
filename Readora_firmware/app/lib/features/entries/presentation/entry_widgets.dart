part of 'entries_screens.dart';

class _EntryAction extends StatelessWidget {
  const _EntryAction({
    required this.icon,
    required this.label,
    required this.action,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback action;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? Theme.of(context).colorScheme.onSurface;
    return Expanded(
      child: TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          foregroundColor: ink,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: _entryCaption(ink)),
          ],
        ),
      ),
    );
  }
}

class _AudioMark extends StatelessWidget {
  const _AudioMark({
    required this.bookId,
    required this.mark,
    this.interactive = true,
  });
  final String bookId;
  final EntryAudioRef mark;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final label = _markTime(mark);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: !interactive
            ? null
            : () => context.push(
                Uri(
                  path: '/audio/play/${Uri.encodeComponent(bookId)}',
                  queryParameters: {
                    'track': '${mark.trackIndex}',
                    'play': '1',
                    'at':
                        '${(mark.positionSec - 3).clamp(0, mark.positionSec)}',
                  },
                ).toString(),
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Symbols.play_arrow_rounded, fill: 1, size: 14),
              const SizedBox(width: 4),
              Flexible(child: Text(label, style: _entryLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryLabels extends StatelessWidget {
  const _EntryLabels(this.tags);
  final List<String> tags;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppTokens.space8),
    child: Wrap(
      spacing: AppTokens.space8,
      runSpacing: AppTokens.space4,
      children: [
        for (final tag in tags)
          Chip(label: Text(tag), visualDensity: VisualDensity.compact),
      ],
    ),
  );
}

class _Reflection extends StatelessWidget {
  const _Reflection(this.text, {this.compact = false});
  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!compact) ...[
            Text(
              AppStrings.entriesReflectionShort,
              style: _entryCaption(colors.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            text,
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: compact ? 14 : 16,
              height: compact ? 20 / 14 : 24 / 16,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryCover extends StatelessWidget {
  const _EntryCover(
    this.title, {
    required this.book,
    required this.width,
    required this.height,
    this.color,
  });
  final String title;
  final Book? book;
  final double width, height;
  final Color? color;

  @override
  Widget build(BuildContext context) => BookCover(
    book?.draft ?? BookDraft(title: title),
    width: width,
    height: height,
    readingLayout: true,
    placeholderColor: color,
  );
}

class _EntryPanel extends StatelessWidget {
  const _EntryPanel({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 12),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _NoteBadge extends StatelessWidget {
  const _NoteBadge(this.kind);
  final NoteKind? kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
      ),
      child: Text(_noteKindLabel(kind), style: _entryCaption(colors.primary)),
    );
  }
}

Widget _highlighted(
  EntrySearchQuery query,
  String input,
  TextStyle style, {
  int? maxLines,
}) {
  final value = toNfc(input);
  final matches = query.highlights(value).toList();
  final overflow = maxLines == null ? null : TextOverflow.ellipsis;
  if (matches.isEmpty) {
    return Text(input, style: style, maxLines: maxLines, overflow: overflow);
  }
  final children = <TextSpan>[];
  var end = 0;
  for (final match in matches) {
    children.add(TextSpan(text: value.substring(end, match.start)));
    children.add(
      TextSpan(
        text: value.substring(match.start, match.end).replaceAll(' ', '\u00a0'),
        semanticsLabel: value.substring(match.start, match.end),
        style: const TextStyle(
          backgroundColor: AppTokens.nfcLampSoft,
          color: AppTokens.nfcLampInk,
        ),
      ),
    );
    end = match.end;
  }
  children.add(TextSpan(text: value.substring(end)));
  return Text.rich(
    TextSpan(children: children),
    style: style,
    maxLines: maxLines,
    overflow: overflow,
  );
}

String _entrySearchText(Entry entry) => [
  entry.content,
  entry.reflection,
  entry.bookTitle,
  entry.draft.audioRef?.trackTitle,
].whereType<String>().join(' ');

AppBar _entryHeader(BuildContext context, String title) => AppBar(
  toolbarHeight: bookToolbarHeight(context),
  titleSpacing: 0,
  title: Text(title, style: _entryTitle),
);

InputDecoration _entryField(
  ColorScheme colors, {
  String? hint,
  double? minHeight,
}) => InputDecoration(
  filled: true,
  fillColor: colors.surfaceContainerHighest,
  hintText: hint,
  constraints: minHeight == null ? null : BoxConstraints(minHeight: minHeight),
  counterText: '',
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  border: const OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusSm)),
    borderSide: BorderSide.none,
  ),
);

const _entryTitle = TextStyle(
  fontSize: 19,
  height: 26 / 19,
  fontWeight: FontWeight.w600,
);
const _entryHeading = TextStyle(
  fontSize: 16,
  height: 22 / 16,
  fontWeight: FontWeight.w600,
);
const _entryLabel = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w500,
);
TextStyle _entryCaption(Color color) => TextStyle(
  fontSize: 12,
  height: 16 / 12,
  color: color,
  fontWeight: FontWeight.w500,
);

String _duration(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
String _markTime(EntryAudioRef mark) =>
    '${AppStrings.audioTrack} ${mark.trackIndex + 1} · ${_duration(mark.positionSec)}';
String _entryDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
String _noteKindLabel(NoteKind? kind) => switch (kind) {
  NoteKind.finalNote => AppStrings.entriesNoteFinal,
  NoteKind.sessionEnd => AppStrings.entriesNoteAtEnd,
  _ => AppStrings.entriesNoteDuring,
};

String _metadata(Entry entry, {DateTime? now, bool includeDate = true}) {
  final date = entry.createdAt.toLocal();
  final today = DateUtils.dateOnly((now ?? DateTime.now()).toLocal());
  final yesterday = DateTime(today.year, today.month, today.day - 1);
  return [
    entry.bookTitle,
    if (entry.page case final page?) AppStrings.entriesShortPage(page),
    if (includeDate)
      DateUtils.isSameDay(date, today)
          ? AppStrings.entriesToday
          : DateUtils.isSameDay(date, yesterday)
          ? AppStrings.entriesYesterday
          : _entryDate(date),
  ].join(' · ');
}

void _openBook(BuildContext context, String id) =>
    context.push('/books/${Uri.encodeComponent(id)}');

void _error(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is AppException ? error.message : AppStrings.entriesError,
        ),
      ),
    );
