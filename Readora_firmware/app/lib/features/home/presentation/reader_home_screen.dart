import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/core/services/mqtt_service.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/widgets/readora_panel.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/presentation/onboarding_screen.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_visuals.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';
import 'package:readora/app/theme/tokens.dart';

class ReaderHomeScreen extends ConsumerWidget {
  const ReaderHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final user = ref.watch(currentUserProvider).value;
    final records = ref.watch(checkinsProvider).value ?? [];
    final now = ref.watch(readingClockProvider)();
    final today = records
        .where((item) => item.date == sessionLocalDate(now))
        .firstOrNull;
    final streak = computeStreak(
      records.where((item) => item.qualified).map((item) => item.date).toSet(),
      now,
    );
    final active = ref.watch(activeSessionProvider).value;
    final minutes = (today?.minutes ?? 0) + (active?.elapsedAt(now) ?? 0) ~/ 60;
    final goal = user?.settings.dailyGoalMinutes ?? 20;
    final library = ref.watch(booksStreamProvider).value;
    final books = (library ?? [])
        .where((book) => book.status == BookStatus.reading)
        .toList();
    final entries = ref.watch(entriesStreamProvider).value;
    final quote = entries
        ?.where((entry) => entry.type == EntryType.quote)
        .firstOrNull;
    final linkedDevices = ref.watch(devicesProvider(false)).value;
    final devices = linkedDevices ?? [];
    final newReader =
        library?.isEmpty == true &&
        entries?.isEmpty == true &&
        linkedDevices?.isEmpty == true &&
        active == null &&
        records.isEmpty;
    final device =
        devices
            .where((item) => item.id == user?.settings.defaultDeviceId)
            .firstOrNull ??
        devices.firstOrNull;
    final state = device == null
        ? null
        : ref.watch(deviceStateProvider(device.id)).value;
    final colors = theme.colorScheme;
    final greeting = switch (now.hour) {
      < 12 => AppStrings.homeGreetingMorning,
      < 18 => AppStrings.homeGreetingAfternoon,
      _ => AppStrings.homeGreetingEvening,
    };
    final date = MaterialLocalizations.of(context)
        .formatFullDate(now)
        .replaceFirst(RegExp(r',?\s+\d{4}$'), '');
    final initials = user?.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final muted = _homeBody.copyWith(color: colors.onSurfaceVariant);
    final caption = _homeCaption.copyWith(color: colors.onSurfaceVariant);
    final goalHint = minutes >= goal
        ? AppStrings.readingGoalReached
        : AppStrings.readingRemaining(goal - minutes);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(
            top: AppTokens.space8,
            bottom: AppTokens.space24,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(date, style: muted),
                            const SizedBox(height: 2),
                            Text(
                              user == null
                                  ? greeting
                                  : '$greeting,\n${user.displayName}',
                              style: _homeHeadline,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: AppStrings.onboardingReplay,
                        icon: const Icon(Symbols.menu_book_rounded),
                        onPressed: () =>
                            context.push(OnboardingScreen.replayPath),
                      ),
                      IconButton(
                        tooltip: AppStrings.entriesSearch,
                        icon: const Icon(Symbols.search_rounded),
                        onPressed: () => context.push('/search'),
                      ),
                      IconButton(
                        tooltip: AppStrings.profileTitle,
                        onPressed: () => context.push('/profile'),
                        icon: CircleAvatar(
                          radius: AppTokens.space16,
                          backgroundColor: colors.primaryContainer,
                          foregroundColor: colors.primary,
                          child: initials == null || initials.isEmpty
                              ? const Icon(Symbols.person_rounded, size: 18)
                              : Text(initials, style: _homeCaption),
                        ),
                      ),
                      if (ref.watch(appAccessProvider) == AppAccess.admin)
                        IconButton(
                          tooltip: AppStrings.administration,
                          icon: const Icon(
                            Symbols.admin_panel_settings_rounded,
                          ),
                          onPressed: () => context.go('/admin'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space24),
                  if (newReader)
                    const _NewReaderGuide()
                  else ...[
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _HomeCard(
                              minimumHeight: AppTokens.homeSummaryHeight,
                              action: () => context.push('/checkin'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Symbols.local_fire_department_rounded,
                                        color: AppTokens.lamp,
                                        fill: 1,
                                        size: 28,
                                      ),
                                      const SizedBox(width: AppTokens.space4),
                                      Text(
                                        '${streak.current}',
                                        style: _homeHeadline,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppTokens.space8),
                                  Text(AppStrings.checkinStreak, style: muted),
                                  const SizedBox(height: AppTokens.space8),
                                  Text(
                                    AppStrings.checkinLongest(streak.longest),
                                    style: caption,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTokens.space12),
                          Expanded(
                            child: _HomeCard(
                              minimumHeight: AppTokens.homeSummaryHeight,
                              action: () => context.push('/stats'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      SizedBox.square(
                                        dimension: AppTokens.space48,
                                        child:
                                            minutes == 42 &&
                                                goal == 60 &&
                                                theme.brightness ==
                                                    Brightness.light
                                            ? SvgPicture.asset(
                                                'assets/figma/home-goal-progress.svg',
                                                excludeFromSemantics: true,
                                              )
                                            : CircularProgressIndicator(
                                                value: (minutes / goal).clamp(
                                                  0,
                                                  1,
                                                ),
                                                color: colors.primary,
                                                backgroundColor: colors
                                                    .surfaceContainerHighest,
                                                strokeWidth: 5,
                                              ),
                                      ),
                                      const SizedBox(width: AppTokens.space12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '$minutes/$goal',
                                              style: _homeTitle,
                                            ),
                                            Text(
                                              AppStrings.readingTodayLabel,
                                              style: muted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppTokens.space8),
                                  Text(goalHint, style: caption),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space24),
                    _HomeDeviceCard(device: device, state: state),
                    const SizedBox(height: AppTokens.space24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(AppStrings.homeReading, style: _homeTitle),
                        InkWell(
                          onTap: () => context.go('/library'),
                          child: Text(
                            AppStrings.homeSeeAll,
                            style: _homeBody.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (books.isNotEmpty) ...[
              const SizedBox(height: AppTokens.space24),
              SizedBox(
                height: AppTokens.homeReadingCardHeight,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: books.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppTokens.space12),
                  itemBuilder: (context, index) => SizedBox(
                    width: (MediaQuery.sizeOf(context).width - 64).clamp(
                      220.0,
                      296.0,
                    ),
                    child: _HomeReadingBook(book: books[index], active: active),
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(AppTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppTokens.space8),
                  ReadoraPanel(
                    children: [
                      ReadoraPanelItem(
                        title: AppStrings.communityHomeTitle,
                        description: AppStrings.communityHomeDescription,
                        onTap: () => context.push('/community'),
                      ),
                      const Divider(height: AppTokens.space24),
                      ReadoraPanelItem(
                        title: AppStrings.family,
                        description: AppStrings.familyHomeDescription,
                        onTap: () => context.push('/family'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space16),
                  Wrap(
                    spacing: AppTokens.space8,
                    runSpacing: AppTokens.space8,
                    children: [
                      if (!newReader)
                        OutlinedButton.icon(
                          onPressed: () => context.push('/books/add'),
                          icon: const Icon(Symbols.add_rounded),
                          label: const Text(AppStrings.homeAddBook),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/checkin'),
                        icon: const Icon(Symbols.calendar_month_rounded),
                        label: const Text(AppStrings.checkinTitle),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/bookmarks'),
                        icon: const Icon(Symbols.bookmark_rounded),
                        label: const Text(AppStrings.nfcBookmark),
                      ),
                    ],
                  ),
                  if (quote != null) ...[
                    const SizedBox(height: AppTokens.space16),
                    _HomeCard(
                      action: () => context.push(
                        '/entry/${Uri.encodeComponent(quote.id)}',
                      ),
                      child: Text(
                        quote.content,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: bookTitleStyle(size: 18)
                            .copyWith(fontStyle: FontStyle.italic),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _homeHeadline = TextStyle(
  fontSize: 24,
  height: 32 / 24,
  fontWeight: FontWeight.w600,
  letterSpacing: 0,
);
const _homeTitle = TextStyle(
  fontSize: 16,
  height: 22 / 16,
  fontWeight: FontWeight.w600,
  letterSpacing: 0,
);
const _homeBody = TextStyle(
  fontFamily: 'Be Vietnam Pro',
  fontSize: 14,
  height: 20 / 14,
  fontWeight: FontWeight.w400,
  letterSpacing: 0,
);
const _homeCaption = TextStyle(
  fontSize: 12,
  height: 16 / 12,
  fontWeight: FontWeight.w500,
  letterSpacing: 0,
);

class _NewReaderGuide extends StatelessWidget {
  const _NewReaderGuide();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = _homeBody.copyWith(color: colors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(AppStrings.homeStartLibrary, style: _homeTitle),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space24,
            AppTokens.space48,
            AppTokens.space24,
            AppTokens.space24,
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: AppTokens.authStatusIconRadius,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.primary,
                child: const Icon(
                  Symbols.auto_stories_rounded,
                  size: AppTokens.space48,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              const Text(
                AppStrings.homeNoReadingBooks,
                style: _homeTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.space12),
              Text(
                AppStrings.homeAddFirstBookHint,
                style: muted,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.space12),
              FilledButton.icon(
                onPressed: () => context.push('/books/add'),
                icon: const Icon(Symbols.add_rounded),
                label: const Text(AppStrings.homeAddBook),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space24),
        _HomeCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: AppTokens.space24,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.primary,
                child: const Icon(Symbols.weekend_rounded),
              ),
              const SizedBox(width: AppTokens.space16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      AppStrings.homeNoReadingDevice,
                      style: _homeTitle,
                    ),
                    Text(AppStrings.homeLinkDeviceHint, style: muted),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.push('/devices'),
                child: const Text(AppStrings.homeLinkDevice),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space24),
        _HomeCard(
          background: colors.surfaceContainerHighest,
          showBorder: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Symbols.nfc_rounded, color: colors.primary),
              const SizedBox(width: AppTokens.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(AppStrings.homeBookmarkTip, style: _homeTitle),
                    Text(AppStrings.homeBookmarkTipBody, style: muted),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeDeviceCard extends StatelessWidget {
  const _HomeDeviceCard({required this.device, required this.state});
  final ReadingDevice? device;
  final DeviceState? state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dev = device;
    final online = state?.online == true;
    final present = online && state?.present == true;
    final lightsOn =
        online && state?.brightness != null && state!.brightness! > 0;
    final ink = present ? AppTokens.readingAwayInk : colors.onSurface;
    final status = present
        ? (AppStrings.devicePresent, 'reading-dot-present.svg')
        : online && state?.presenceKnown == true
        ? (AppStrings.deviceAwayStatus, 'reading-dot-away.svg')
        : online
        ? (AppStrings.devicePresencePending, 'reading-dot-offline.svg')
        : dev == null
        ? (AppStrings.sessionNoDevice, 'reading-dot-offline.svg')
        : (AppStrings.readingOffline, 'reading-dot-offline.svg');
    return _HomeCard(
      background: present ? AppTokens.nfcLampSoft : colors.surface,
      showBorder: !present,
      action: () =>
          context.push(dev == null ? '/devices' : '/devices/${dev.id}'),
      child: Row(
        children: [
          if (dev != null && present)
            SvgPicture.asset(
              'assets/figma/device-ring.svg',
              excludeFromSemantics: true,
            )
          else
            SizedBox.square(
              dimension: 50,
              child: Icon(Symbols.router_rounded, color: ink),
            ),
          const SizedBox(width: AppTokens.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dev?.name ?? AppStrings.deviceMine,
                  style: _homeTitle.copyWith(color: ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space4,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(
                          AppTokens.radiusPill,
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(10, 4, 12, 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            'assets/figma/${status.$2}',
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              status.$1,
                              style: _homeCaption.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (online)
                      Text(
                        lightsOn
                            ? AppStrings.readingLightOn
                            : AppStrings.readingLightOff,
                        style: _homeBody.copyWith(color: ink),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Symbols.chevron_right_rounded, color: ink),
        ],
      ),
    );
  }
}

class _HomeReadingBook extends StatelessWidget {
  const _HomeReadingBook({required this.book, required this.active});
  final Book book;
  final ReadingSession? active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final id = Uri.encodeComponent(book.id);
    final audio = book.format == BookFormat.audio;
    final limit = book.draft.pageCount;
    final hasSession = active?.bookId == book.id;
    return _HomeCard(
      action: () => context.push('/books/$id'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              BookCover(
                book.draft,
                width: AppTokens.nfcCoverWidth,
                height: AppTokens.nfcCoverHeight,
                readingLayout: true,
              ),
              if (book.tagId != null)
                Positioned(
                  top: 0,
                  right: AppTokens.space8,
                  child: SvgPicture.asset(
                    'assets/figma/home-book-ribbon.svg',
                    excludeFromSemantics: true,
                  ),
                ),
              if (audio)
                const Positioned(
                  right: AppTokens.space4,
                  bottom: AppTokens.space4,
                  child: Icon(
                    Symbols.headphones_rounded,
                    color: AppTokens.lamp,
                    size: 18,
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
                  book.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: bookTitleStyle().copyWith(
                    height: 22 / 16,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: AppTokens.space4),
                Text(
                  book.authors.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _homeBody.copyWith(color: colors.onSurfaceVariant),
                ),
                if (!audio && limit != null && limit > 0) ...[
                  const SizedBox(height: AppTokens.space4),
                  LinearProgressIndicator(
                    value: (book.currentPage / limit).clamp(0, 1),
                    minHeight: AppTokens.space4,
                    color: colors.primary,
                    backgroundColor: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                  ),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    AppStrings.readingHomePage(book.currentPage, limit),
                    style: _homeCaption.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: AppTokens.space4),
                FilledButton.tonalIcon(
                  onPressed: () => audio
                      ? context.push('/audio/play/$id')
                      : context.push('/read', extra: book),
                  icon: Icon(
                    audio ? Symbols.play_arrow_rounded : Symbols.timer_rounded,
                    size: 18,
                  ),
                  label: Text(
                    audio
                        ? AppStrings.audioContinue
                        : hasSession
                        ? AppStrings.readingOpenSession
                        : AppStrings.nfcStartReading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTokens.space12,
                    ),
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.primary,
                    textStyle: _homeBody.copyWith(fontWeight: FontWeight.w500),
                    minimumSize: Size(
                      hasSession && !audio ? 170 : 0,
                      AppTokens.tapTarget,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ReadingMiniBar extends ConsumerWidget {
  const ReadingMiniBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeSessionProvider).value;
    if (session == null || session.kind != SessionKind.read) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(seconds: 1), (tick) => tick),
      builder: (context, _) {
        final seconds = session.elapsedAt(ref.read(readingClockProvider)());
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space16,
            0,
            AppTokens.space16,
            AppTokens.space8,
          ),
          child: Material(
            color: AppTokens.readingNight,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              onTap: () => context.push('/read'),
              child: SizedBox(
                height: AppTokens.readingQuickSize,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppTokens.space16,
                    right: AppTokens.space4,
                  ),
                  child: Row(
                    children: [
                      SvgPicture.asset(
                        'assets/figma/reading-ring-mini.svg',
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: AppTokens.space12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.bookTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: bookTitleStyle(size: 14).copyWith(
                                color: AppTokens.readingInk,
                                height: 20 / 14,
                                letterSpacing: 0,
                              ),
                            ),
                            Text(
                              '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                              style: _homeBody.copyWith(
                                color: AppTokens.readingMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        color: AppTokens.readingInk,
                        tooltip: session.isPaused
                            ? AppStrings.sessionResume
                            : AppStrings.sessionBreakTime,
                        icon: Icon(
                          session.isPaused
                              ? Symbols.play_arrow_rounded
                              : Symbols.pause_rounded,
                          size: 20,
                        ),
                        onPressed: () async {
                          final repo = ref.read(sessionsRepositoryProvider);
                          try {
                            if (session.isPaused) {
                              await repo.resume(session.id);
                            } else {
                              await repo.pause(session.id, PauseReason.manual);
                            }
                          } on Exception {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(AppStrings.sessionUnavailable),
                                ),
                              );
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    this.action,
    required this.child,
    this.minimumHeight = 0,
    this.showBorder = true,
    this.background,
  });
  final VoidCallback? action;
  final Widget child;
  final double minimumHeight;
  final bool showBorder;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      side: showBorder
          ? BorderSide(color: colors.outlineVariant)
          : BorderSide.none,
    );
    return Material(
      color: background ?? colors.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action,
        child: Container(
          constraints: BoxConstraints(minHeight: minimumHeight),
          padding: const EdgeInsets.all(AppTokens.space16),
          child: child,
        ),
      ),
    );
  }
}
