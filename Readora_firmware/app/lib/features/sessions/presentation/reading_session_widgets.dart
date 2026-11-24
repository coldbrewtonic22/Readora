part of 'reading_screens.dart';

class _ReadingRangeText extends StatelessWidget {
  const _ReadingRangeText(this.value, {required this.style, this.maxLines});
  final String value;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final separator = value.indexOf('→');
    if (separator == -1) {
      return Text(
        value,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: value.substring(0, separator)),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              Symbols.arrow_forward_rounded,
              size: 12,
              color: style.color,
            ),
          ),
          TextSpan(text: value.substring(separator + 1)),
        ],
      ),
      style: style,
      semanticsLabel: value,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

PreferredSizeWidget _readingDetailsBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
  required String backTo,
}) => AppBar(
  leading: IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    icon: const Icon(Symbols.arrow_back_rounded),
    onPressed: () => _returnFromReading(context, backTo),
  ),
  title: Text(title),
  toolbarHeight: AppTokens.readingAppBarHeight,
  titleSpacing: 0,
  titleTextStyle: TextStyle(
    fontFamily: 'Be Vietnam Pro',
    fontSize: 19,
    height: 26 / 19,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.onSurface,
  ),
  actions: actions,
);

void _returnFromReading(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

const _readingLabel = TextStyle(
  fontFamily: 'Be Vietnam Pro',
  fontSize: 14,
  height: 20 / 14,
  letterSpacing: 0,
  fontWeight: FontWeight.w500,
);
const _readingBody = TextStyle(
  fontSize: 14,
  height: 20 / 14,
  letterSpacing: 0,
  fontWeight: FontWeight.w400,
);
const _readingCaption = TextStyle(
  fontSize: 12,
  height: 16 / 12,
  letterSpacing: 0,
  fontWeight: FontWeight.w500,
);

String _dayLabel(String date, DateTime now) {
  final day = DateTime.tryParse(date);
  if (day == null) return date;
  const weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];
  final caption =
      '${weekdays[day.weekday - 1]} ${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}';
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  if (date == sessionLocalDate(now)) {
    return '${AppStrings.readingToday} · $caption';
  }
  if (date == sessionLocalDate(yesterday)) {
    return '${AppStrings.readingYesterday} · $caption';
  }
  return caption;
}

String _durationLabel(int seconds) {
  final minutes = seconds ~/ 60;
  return minutes >= 60
      ? AppStrings.readingHours(minutes ~/ 60, minutes % 60)
      : AppStrings.sessionMinuteCount(minutes);
}

class _SessionBook extends StatelessWidget {
  const _SessionBook({
    required this.book,
    this.subtitle,
    this.showRibbon = false,
    this.dark = false,
  });
  final Book book;
  final String? subtitle;
  final bool showRibbon, dark;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Stack(
        children: [
          BookCover(
            book.draft,
            width: AppTokens.nfcSmallCoverWidth,
            height: AppTokens.nfcSmallCoverHeight,
            readingLayout: true,
          ),
          if (showRibbon)
            Positioned(
              right: AppTokens.space4,
              top: 0,
              child: SvgPicture.asset(
                'assets/figma/reading-ribbon.svg',
                excludeFromSemantics: true,
              ),
            ),
        ],
      ),
      const SizedBox(width: AppTokens.space12),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              book.title,
              style: bookTitleStyle().copyWith(
                height: 22 / 16,
                letterSpacing: 0,
                color: dark ? AppTokens.readingInk : null,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(
                  color: dark
                      ? AppTokens.readingMuted
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 14,
                  height: 20 / 14,
                  letterSpacing: 0,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({
    required this.seconds,
    required this.label,
    required this.icon,
  });
  final int seconds;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(
        minHeight: AppTokens.readingSummaryHeight,
      ),
      padding: const EdgeInsets.all(AppTokens.space16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppTokens.space32,
            height: AppTokens.space32,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(icon, color: colors.primary, size: 18),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            AppStrings.sessionMinuteCount(seconds ~/ 60),
            style: const TextStyle(
              fontSize: 24,
              height: 32 / 24,
              fontWeight: FontWeight.w600,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(
            label,
            style: _readingBody.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

Book _sessionBook(ReadingSession session, List<Book> books) =>
    books.where((book) => book.id == session.bookId).firstOrNull ??
    Book(
      session.bookId,
      BookDraft(title: session.bookTitle),
      BookStatus.reading,
    );

String _time(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(value.toLocal()),
      alwaysUse24HourFormat: true,
    );

String _timer(int seconds) {
  final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
  return '$minutes:${(seconds % 60).toString().padLeft(2, '0')}';
}

void _showSessionError(BuildContext context, Object error) =>
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is AppException ? error.message : AppStrings.sessionUnavailable,
        ),
      ),
    );

Future<bool> _confirmSessionAction(
  BuildContext context,
  String title,
  String action, {
  String? detail,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: detail == null ? null : Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}
