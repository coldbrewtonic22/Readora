import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/features/books/data/genres_repository.dart'
    show genresProvider;
import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book_genres.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';
import 'package:readora/features/stats/application/progress_demo.dart';
import 'package:readora/features/stats/domain/stats_calculator.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';

import 'package:readora/core/widgets/reading_progress_widgets.dart';

class ReadingStatsScreen extends ConsumerStatefulWidget {
  const ReadingStatsScreen({super.key, this.demo = false});
  final bool demo;
  @override
  ConsumerState<ReadingStatsScreen> createState() => _ReadingStatsScreenState();
}

class _ReadingStatsScreenState extends ConsumerState<ReadingStatsScreen> {
  late int _year =
      (widget.demo
              ? ref.read(progressDemoProvider)?.now ??
                    ref.read(readingClockProvider)()
              : ref.read(readingClockProvider)())
          .year;
  int _range = 7;
  bool _quarter = false;

  @override
  Widget build(BuildContext context) {
    final demo = widget.demo ? ref.watch(progressDemoProvider) : null;
    if (widget.demo && demo == null) {
      return const Scaffold(
        body: Center(child: Text(AppStrings.profileDemoSeed)),
      );
    }
    final books = demo?.books ?? ref.watch(booksStreamProvider).value ?? [];
    final sessions =
        demo?.sessions ?? ref.watch(sessionHistoryProvider).value ?? [];
    final journal =
        demo?.entries ?? ref.watch(entriesStreamProvider).value ?? [];
    final today = demo?.now ?? ref.watch(readingClockProvider)();
    final active = demo?.active ?? ref.watch(activeSessionProvider).value;
    final checkins =
        demo?.checkins ??
        ref.watch(checkinsProvider).value ??
        const <Checkin>[];
    final points = readingTimePoints(
      records: checkins,
      today: today,
      year: _year,
      weekly: _range == 0,
      dailyCount: _range,
      activeSession: active,
    );
    final yearCheckins = checkins.where(
      (record) => record.date.startsWith('$_year-'),
    );
    final epoch = _year == today.year ? today : DateTime(_year, 12, 31);
    final done = finishedBooksInYear(books, _year).toList();
    final genres = {
      ...bookGenres,
      for (final genre in ref.watch(genresProvider).value ?? [])
        genre.id: genre.name,
    };
    final genreCounts = genreDistribution(books, _year).entries.toList()
      ..sort((left, right) {
        final count = right.value.compareTo(left.value);
        if (count != 0) return count;
        return (genres[left.key] ?? left.key).compareTo(
          genres[right.key] ?? right.key,
        );
      });
    final ratings = ratingDistribution(books, _year);
    final finished = sessions.where(
      (session) => !session.isActive && session.localDate.startsWith('$_year-'),
    );
    final seconds = finished.fold<int>(
      0,
      (total, session) => total + session.activeSec,
    );
    final listening = finished
        .where((session) => session.kind == SessionKind.listen)
        .fold<int>(0, (total, session) => total + session.activeSec);
    final entries = journal
        .where((entry) => entry.createdAt.toLocal().year == _year)
        .length;
    final years = <int>{
      today.year,
      _year,
      ...books.map((book) => book.finishedAt?.toLocal().year).nonNulls,
      ...sessions.map((session) => session.startedAt.toLocal().year),
      ...checkins
          .map((record) => int.tryParse(record.date.split('-').first))
          .nonNulls,
      ...journal.map((entry) => entry.createdAt.toLocal().year),
    }.toList()..sort((a, b) => b.compareTo(a));
    final columns = List<int>.filled(_quarter ? 4 : 12, 0);
    for (final book in done) {
      final month = book.finishedAt!.toLocal().month - 1;
      columns[_quarter ? month ~/ 3 : month]++;
    }
    final max = columns.fold<int>(1, (a, b) => b > a ? b : a);
    final metrics = [
      (
        done.length,
        AppStrings.statsBooksFinished(_year),
        Symbols.menu_book_rounded,
      ),
      ((seconds / 3600).round(), AppStrings.statsHours, Symbols.timer_rounded),
      (entries, AppStrings.statsEntries, Symbols.edit_note_rounded),
      (
        (listening / 3600).round(),
        AppStrings.statsListen,
        Symbols.headphones_rounded,
      ),
    ];
    final pageSessions = finished.where(
      (s) =>
          s.kind == SessionKind.read && (s.endPage ?? 0) > (s.startPage ?? 0),
    );
    int pagesRead(ReadingSession s) => (s.endPage ?? 0) - (s.startPage ?? 0);
    final since = DateTime(epoch.year, epoch.month, epoch.day - 29);
    final recent = pageSessions.where(
      (s) => s.localDate.compareTo(sessionLocalDate(since)) >= 0,
    );
    final hours = recent.fold<int>(0, (sum, s) => sum + s.activeSec);
    final rate = hours == 0
        ? 0
        : (recent.fold<int>(0, (sum, s) => sum + pagesRead(s)) * 3600 / hours)
              .round();
    final streak = computeStreak(
      yearCheckins
          .where((record) => record.qualified)
          .map((record) => record.date)
          .toSet(),
      epoch,
    );
    final days = {
      for (final record in yearCheckins) record.date: record.minutes,
    };
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.demo
            ? BackButton(onPressed: () => context.go('/settings/debug'))
            : null,
        toolbarHeight: AppTokens.readingAppBarHeight,
        title: Text(
          AppStrings.stats,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.space8),
            child: IconButton(
              tooltip: AppStrings.profileTitle,
              onPressed: () => context.push('/profile'),
              icon: CircleAvatar(
                radius: AppTokens.space16,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                foregroundColor: Theme.of(context).colorScheme.primary,
                child: Text(
                  (ref.watch(currentUserProvider).value?.displayName ?? '')
                      .trim()
                      .split(RegExp(r'\s+'))
                      .take(2)
                      .map(
                        (part) =>
                            part.characters.firstOrNull?.toUpperCase() ?? '',
                      )
                      .join(),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.space16,
          AppTokens.space8,
          AppTokens.space16,
          AppTokens.space16,
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                shape: const StadiumBorder(),
              ),
              child: SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                  ),
                  child: DropdownButton<int>(
                    value: _year,
                    underline: const SizedBox(),
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    items: years
                        .map(
                          (year) => DropdownMenuItem(
                            value: year,
                            child: Text(AppStrings.statsYear(year)),
                          ),
                        )
                        .toList(),
                    onChanged: (year) => setState(() => _year = year ?? _year),
                    icon: const Icon(
                      Symbols.expand_more_rounded,
                      size: AppTokens.space16,
                    ),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space24),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: AppTokens.space16,
            crossAxisSpacing: AppTokens.space16,
            childAspectRatio: 1.08,
            children: [
              for (final metric in metrics)
                ProgressPanel(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppTokens.space8),
                          child: Icon(
                            metric.$3,
                            size: AppTokens.space16,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      Text(
                        '${metric.$1}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(metric.$2),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.space16),
          ProgressPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.statsFinished,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: AppTokens.space8),
                    SizedBox(
                      width: AppTokens.space48 * 3,
                      child: ProgressSegments<bool>(
                        selected: _quarter,
                        options: const [
                          (false, AppStrings.statsMonth),
                          (true, AppStrings.statsQuarter),
                        ],
                        onSelected: (quarter) =>
                            setState(() => _quarter = quarter),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space16),
                if (done.isEmpty)
                  const _StatsEmpty()
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (index, value) in columns.indexed)
                        Expanded(
                          child: Tooltip(
                            triggerMode: TooltipTriggerMode.tap,
                            message:
                                '${AppStrings.statsChartPeriod(index, _quarter)} · $value',
                            child: Column(
                              children: [
                                if (value > 0) Text('$value'),
                                Container(
                                  height: value == 0
                                      ? AppTokens.space4
                                      : AppTokens.space48 * 2 * value / max,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: AppTokens.space4 / 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusSm / 2,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${index + 1}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
          _ReadingTime(
            points: points,
            range: _range,
            onChanged: (range) => setState(() => _range = range),
          ),
          const SizedBox(height: AppTokens.space16),
          ProgressPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.statsHeat,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppTokens.space8),
                Text(
                  '${streak.current} ${AppStrings.checkinStreak} · ${AppStrings.checkinLongest(streak.longest)}',
                ),
                const SizedBox(height: AppTokens.space8),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 12,
                  mainAxisSpacing: AppTokens.space4,
                  crossAxisSpacing: AppTokens.space4,
                  children: [
                    for (var weekday = 0; weekday < 7; weekday++)
                      for (var week = 0; week < 12; week++)
                        Builder(
                          builder: (context) {
                            final date = DateTime(
                              epoch.year,
                              epoch.month,
                              epoch.day -
                                  (epoch.weekday - 1) -
                                  (11 - week) * 7 +
                                  weekday,
                            );
                            final minutes = days[sessionLocalDate(date)] ?? 0;
                            return Tooltip(
                              triggerMode: TooltipTriggerMode.tap,
                              message:
                                  '${MaterialLocalizations.of(context).formatShortDate(date)} · ${AppStrings.sessionMinuteCount(minutes)}',
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: progressHeatColor(
                                    Theme.of(context),
                                    minutes,
                                  ),
                                  border:
                                      sessionLocalDate(date) ==
                                          sessionLocalDate(today)
                                      ? Border.all(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                          width: 2,
                                        )
                                      : null,
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.space4,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
          ProgressPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.statsSpeed,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  AppStrings.statsPageSpeed(
                    rate,
                    pageSessions.fold<int>(0, (sum, s) => sum + pagesRead(s)),
                  ),
                ),
              ],
            ),
          ),
          if (done.isNotEmpty) ...[
            const SizedBox(height: AppTokens.space24),
            _DistributionPanel(
              title: AppStrings.statsGenres,
              rows: [
                for (final count in genreCounts.take(6))
                  (label: genres[count.key] ?? count.key, value: count.value),
              ],
              maximum: genreCounts.firstOrNull?.value ?? 1,
              caption: AppStrings.statsChartGenresCaption(done.length, _year),
            ),
            const SizedBox(height: AppTokens.space24),
            _DistributionPanel(
              title: AppStrings.statsRatings,
              rows: [
                for (var star = 5; star >= 1; star--)
                  (label: '$star', value: ratings[star]!),
              ],
              maximum: ratings.values.fold(
                1,
                (maximum, count) => count > maximum ? count : maximum,
              ),
              caption: AppStrings.statsChartCaption(done.length, _year),
              stars: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _StatsEmpty extends StatelessWidget {
  const _StatsEmpty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          const SizedBox(height: AppTokens.space12),
          CircleAvatar(
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.primary,
            radius: AppTokens.space24,
            child: const Icon(Symbols.insights_rounded),
          ),
          const SizedBox(height: AppTokens.space8),
          Text(AppStrings.statsInsufficient, style: theme.textTheme.labelLarge),
          const SizedBox(height: AppTokens.space4),
          Text(
            AppStrings.statsFinishBookHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppTokens.space8),
        ],
      ),
    );
  }
}

class _DistributionPanel extends StatelessWidget {
  const _DistributionPanel({
    required this.title,
    required this.rows,
    required this.maximum,
    required this.caption,
    this.stars = false,
  });
  final String title, caption;
  final List<({String label, int value})> rows;
  final int maximum;
  final bool stars;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ProgressPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppTokens.space8),
          if (rows.isEmpty) const Text(AppStrings.statsInsufficient),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.space4),
              child: Row(
                children: [
                  if (stars)
                    SizedBox(
                      width: AppTokens.space32,
                      child: Row(
                        children: [
                          Text(row.label),
                          const SizedBox(width: AppTokens.space4),
                          Icon(
                            Symbols.star_rounded,
                            fill: 1,
                            size: AppTokens.space12,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    )
                  else
                    Expanded(
                      flex: 5,
                      child: Text(
                        row.label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: AppTokens.nfcBodySize,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  const SizedBox(width: AppTokens.space12),
                  Expanded(
                    flex: 4,
                    child: LinearProgressIndicator(
                      value: row.value / maximum,
                      minHeight: AppTokens.space8,
                      color: colors.primary,
                      backgroundColor: stars
                          ? colors.surfaceContainerHighest
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space12),
                  SizedBox(
                    width: AppTokens.space24,
                    child: Text('${row.value}', textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppTokens.space8),
          Text(
            caption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadingTime extends StatelessWidget {
  const _ReadingTime({
    required this.points,
    required this.range,
    required this.onChanged,
  });
  final List<ReadingTimePoint> points;
  final int range;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final locale = MaterialLocalizations.of(context);
    final maximum = points.fold(
      1,
      (max, point) => point.total > max ? point.total : max,
    );
    return ProgressPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.statsTime, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppTokens.space8),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text(AppStrings.statsSevenDays)),
              ButtonSegment(value: 30, label: Text(AppStrings.statsThirtyDays)),
              ButtonSegment(value: 0, label: Text(AppStrings.statsWeekly)),
            ],
            showSelectedIcon: false,
            selected: {range},
            onSelectionChanged: (values) => onChanged(values.single),
          ),
          const SizedBox(height: AppTokens.space16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (index, point) in points.indexed)
                Expanded(
                  child: Tooltip(
                    message:
                        '${locale.formatShortDate(point.date)} · ${AppStrings.statsTimeBreakdown(point.read ~/ 60, point.listen ~/ 60, point.manual ~/ 60, point.active ~/ 60)}',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Column(
                      children: [
                        SizedBox(
                          height: AppTokens.space48 * 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.space4 / 2,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (point.active > 0)
                                  CustomPaint(
                                    foregroundPainter: _DashedBar(
                                      colors.primary,
                                    ),
                                    child: ColoredBox(
                                      color: colors.primaryContainer,
                                      child: SizedBox(
                                        height:
                                            AppTokens.space48 *
                                            2 *
                                            point.active /
                                            maximum,
                                      ),
                                    ),
                                  ),
                                if (point.manual > 0)
                                  ColoredBox(
                                    color: colors.surfaceContainerHighest,
                                    child: SizedBox(
                                      height:
                                          AppTokens.space48 *
                                          2 *
                                          point.manual /
                                          maximum,
                                    ),
                                  ),
                                if (point.listen > 0)
                                  Container(
                                    height:
                                        AppTokens.space48 *
                                        2 *
                                        point.listen /
                                        maximum,
                                    decoration: BoxDecoration(
                                      color: colors.primaryContainer,
                                      border: Border.all(color: colors.primary),
                                    ),
                                  ),
                                if (point.read > 0)
                                  ColoredBox(
                                    color: colors.primary,
                                    child: SizedBox(
                                      height:
                                          AppTokens.space48 *
                                          2 *
                                          point.read /
                                          maximum,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTokens.space4),
                        SizedBox(
                          height: AppTokens.space16,
                          child: range == 30 && index % 6 != 0 && index != 29
                              ? null
                              : OverflowBox(
                                  minWidth: 0,
                                  maxWidth: AppTokens.space24.toDouble(),
                                  child: Text(
                                    range == 0
                                        ? '${index + 1}'
                                        : '${point.date.day}',
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.space12),
          Text(AppStrings.statsLegend, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _DashedBar extends CustomPainter {
  const _DashedBar(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;
    final outline = Path()..addRect(Offset.zero & size);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final edge in outline.computeMetrics()) {
      for (var offset = 0.0; offset < edge.length; offset += 6) {
        canvas.drawPath(
          edge.extractPath(offset, (offset + 3).clamp(0, edge.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBar oldDelegate) =>
      oldDelegate.color != color;
}
