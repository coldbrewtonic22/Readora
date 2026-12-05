import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/theme/app_theme.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_overview_screen.dart';
import 'package:readora/features/ebook/data/ebook_repository.dart';
import 'package:readora/features/ebook/domain/ebook.dart';
import 'package:readora/features/family/data/family_repository.dart';
import 'package:readora/features/family/domain/family.dart';
import 'package:readora/features/family/presentation/family_screens.dart';
import 'package:readora/features/social/data/community_repository.dart';
import 'package:readora/features/social/domain/community.dart';
import 'package:readora/features/social/presentation/community_screens.dart';
import 'package:readora/features/social/presentation/story_screen.dart';

class _Family extends Fake implements FamilyRepository {
  @override
  String get uid => 'parent';

  final requests = <(String, DateTime, FamilyReportPeriod)>[];
  ({ReminderListKey key, int hour, int minute, int days, String text})?
  savedReminder;

  @override
  Stream<List<FamilyReminder>> watchReminders(ReminderListKey key) =>
      Stream.value(const [
        FamilyReminder(
          id: 'synced',
          authorId: 'parent',
          linkId: 'link',
          hour: 9,
          minute: 0,
          days: 127,
          text: 'Vào góc học',
          version: 1,
          ackVersion: 1,
          exact: true,
        ),
        FamilyReminder(
          id: 'pending',
          authorId: 'parent',
          linkId: 'link',
          hour: 19,
          minute: 30,
          days: 31,
          text: 'Đọc sách buổi tối',
          version: 2,
          ackVersion: 0,
          exact: null,
        ),
      ]);

  @override
  Future<void> saveReminder(
    ReminderListKey key, {
    FamilyReminder? previous,
    required int hour,
    required int minute,
    required int days,
    required String text,
  }) async => savedReminder = (
    key: key,
    hour: hour,
    minute: minute,
    days: days,
    text: text,
  );

  @override
  Future<FamilyReport> report(
    String child,
    DateTime date,
    FamilyReportPeriod period,
  ) async {
    requests.add((child, date, period));
    return const FamilyReport(
      seconds: 2400,
      count: 1,
      present: false,
      timeZone: 'Asia/Ho_Chi_Minh',
      days: [
        {'date': '2026-12-04', 'seconds': 2400, 'count': 1},
      ],
      intervals: [
        {
          'kind': 'visit',
          'starts': 0,
          'ends': 2400,
          'startTime': '08:50:00',
          'endTime': '09:30:00',
        },
      ],
    );
  }
}

class _WaitingFamily extends _Family {
  final parent = StreamController<FamilyLink?>.broadcast();
  final children = StreamController<List<FamilyLink>>.broadcast();
  final corner = StreamController<String?>.broadcast();

  @override
  Stream<FamilyLink?> watchParent() => parent.stream;

  @override
  Stream<List<FamilyLink>> watchChildren() => children.stream;

  @override
  Stream<String?> watchCorner(String child) => corner.stream;

  Future<void> close() async {
    await Future.wait([parent.close(), children.close(), corner.close()]);
  }
}

class _Community extends Fake implements CommunityRepository {
  @override
  String get uid => 'reader';
}

class _Ebooks extends Fake implements EbookRepository {
  @override
  Future<EbookDocument?> open(String id) async => const EbookDocument(
    path: '/books/dem-trang.pdf',
    type: EbookFileType.pdf,
    title: 'Đêm trắng',
    authors: ['Fyodor Dostoevsky'],
    pageCount: 96,
    sections: [],
  );

  @override
  Future<EbookPosition> readPosition(String id) async =>
      (section: 11, paragraph: 0);
}

const _capture = bool.fromEnvironment('CAPTURE_READORA_LAYOUT');
const _book = Book(
  'sample',
  BookDraft(
    title: 'Đêm trắng',
    authors: ['Fyodor Dostoevsky'],
    format: BookFormat.ebook,
  ),
  BookStatus.reading,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (!_capture) return;
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final font in fonts) {
      final loader = FontLoader(font['family'] as String);
      for (final entry in font['fonts'] as List) {
        loader.addFont(rootBundle.load(entry['asset'] as String));
      }
      await loader.load();
    }
  });

  testWidgets('family times out while waiting for the server and recovers', (
    tester,
  ) async {
    final family = _WaitingFamily();
    addTearDown(family.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [familyRepositoryProvider.overrideWithValue(family)],
        child: MaterialApp(theme: AppTheme.light, home: const FamilyScreen()),
      ),
    );
    await tester.pump();
    expect(find.text(AppStrings.familySyncLoading), findsNWidgets(2));
    await tester.pump(familyInitialSyncTimeout);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.familySyncUnavailable), findsNWidgets(2));
    expect(find.text(AppStrings.familyNone), findsNothing);
    await tester.tap(find.text(AppStrings.retry).first);
    await tester.pump();
    expect(find.text(AppStrings.familySyncLoading), findsOneWidget);
    family.children.add([]);
    family.parent.add(null);
    await tester.pumpAndSettle();
    await tester.pump(familyInitialSyncTimeout * 2);
    expect(find.text(AppStrings.familyNone), findsOneWidget);
    expect(find.text(AppStrings.familySyncUnavailable), findsNothing);
  });

  testWidgets(
    'report waits for a confirmed corner and retries after a timeout',
    (tester) async {
      final family = _WaitingFamily();
      addTearDown(family.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            familyRepositoryProvider.overrideWithValue(family),
            childLinksProvider.overrideWith(
              (_) => Stream.value([
                const FamilyLink(
                  'child',
                  'parent',
                  'link',
                  'Minh Anh',
                  'Lan Chi',
                ),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const FamilyReportScreen(child: 'child'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(familyInitialSyncTimeout);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.familySyncUnavailable), findsOneWidget);
      expect(find.text(AppStrings.familyNoCorner), findsNothing);
      expect(family.requests, isEmpty);
      await tester.tap(find.byTooltip(AppStrings.retry));
      await tester.pump();
      family.corner.add('reading-corner');
      await tester.pumpAndSettle();
      expect(family.requests.single.$1, 'child');
      expect(find.text('08:50–09:30'), findsOneWidget);
    },
  );

  testWidgets('parent can drill into a visit and move between report periods', (
    tester,
  ) async {
    final family = _Family();
    await _show(
      tester,
      const FamilyReportScreen(child: 'child'),
      overrides: [
        familyRepositoryProvider.overrideWithValue(family),
        childLinksProvider.overrideWith(
          (_) => Stream.value([
            const FamilyLink('child', 'parent', 'link', 'Minh Anh', 'Lan Chi'),
          ]),
        ),
        familyCornerProvider('child')
            .overrideWith((_) => Stream.value('reading-corner')),
      ],
      frame: 'F05',
    );
    expect(family.requests.single.$1, 'child');
    final firstDay = family.requests.single.$2;
    await tester.tap(find.text('08:50–09:30'));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.familyIntervalDetails), findsOneWidget);
    expect(find.text('reading-corner'), findsOneWidget);
    await tester.tap(find.text(AppStrings.familyBackToReport));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.familyPreviousDay));
    await tester.pumpAndSettle();
    expect(
      family.requests.last.$2,
      DateTime(firstDay.year, firstDay.month, firstDay.day - 1),
    );
    await tester.tap(find.text(AppStrings.familyMonth));
    await tester.pumpAndSettle();
    expect(family.requests.last.$3, FamilyReportPeriod.month);
    expect(find.text(AppStrings.familyReportByWeek), findsOneWidget);
    await tester.tap(find.text(AppStrings.familyQuarter));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.familyReportByMonth), findsOneWidget);
    await tester.tap(find.text(AppStrings.familyCurrentMonth));
    await tester.pumpAndSettle();
    expect(family.requests.last.$3, FamilyReportPeriod.month);
    await tester.tap(find.text(AppStrings.familyTodayVisits));
    await tester.pumpAndSettle();
    expect(family.requests.last.$3, FamilyReportPeriod.day);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unlinked viewer cannot load the family report', (tester) async {
    final family = _Family();
    await _show(
      tester,
      const FamilyReportScreen(child: 'other'),
      overrides: [
        familyRepositoryProvider.overrideWithValue(family),
        childLinksProvider.overrideWith((_) => Stream.value([])),
      ],
      frame: 'family-report-denied',
    );
    expect(find.text(AppStrings.communityDenied), findsOneWidget);
    expect(family.requests, isEmpty);
  });

  testWidgets('parent can create a daily 09:00 reminder for the linked child', (
    tester,
  ) async {
    final family = _Family();
    await _show(
      tester,
      const FamilyRemindersScreen(child: 'child'),
      overrides: [
        familyRepositoryProvider.overrideWithValue(family),
        childLinksProvider.overrideWith(
          (_) => Stream.value([
            const FamilyLink('child', 'parent', 'link', 'Minh Anh', 'Lan Chi'),
          ]),
        ),
      ],
      frame: 'F11',
    );
    expect(find.text(AppStrings.familySynced), findsOneWidget);
    expect(find.text(AppStrings.familyPending), findsOneWidget);
    await tester.tap(find.text(AppStrings.familyAddSchedule));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vào góc học');
    await tester.tap(find.text(AppStrings.familyEveryDay));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.familySaveSchedule));
    await tester.pumpAndSettle();
    expect(family.savedReminder, (
      key: (child: 'child', author: 'parent', link: 'link'),
      hour: 9,
      minute: 0,
      days: 127,
      text: 'Vào góc học',
    ));
  });

  testWidgets('V1 book title starts inside the viewport with a long title', (
    tester,
  ) async {
    const title = 'ChươngIII_part3_ Embedded Linux trong các thiết bị nhúng';
    await _show(
      tester,
      const BookOverviewScreen(bookId: 'paper'),
      overrides: [
        booksStreamProvider.overrideWith(
          (_) => Stream.value([
            const Book('paper', BookDraft(title: title), BookStatus.reading),
          ]),
        ),
      ],
      frame: 'U07-long-title',
      width: 320,
      textScale: 1.4,
    );
    final titleRect = tester.getRect(find.text(title).first);
    expect(
      titleRect.top,
      greaterThan(tester.getBottomLeft(find.byType(AppBar)).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('V2 PDF summary and bottom commands are visible together', (
    tester,
  ) async {
    await _show(
      tester,
      const BookOverviewScreen(bookId: 'sample'),
      overrides: [
        booksStreamProvider.overrideWith((_) => Stream.value([_book])),
        ebookRepositoryProvider.overrideWithValue(_Ebooks()),
      ],
      frame: 'E04P',
    );
    expect(find.text(AppStrings.ebookPage(12, 96)), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, AppStrings.ebookRead).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, AppStrings.ebookListen).hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('V2 share options and footer have distinct space', (
    tester,
  ) async {
    await _show(
      tester,
      CommunityShareScreen(content: CommunityContent.book(_book)),
      overrides: [communityRepositoryProvider.overrideWithValue(_Community())],
      frame: 'S05',
    );
    final story = find.text(AppStrings.storyCreate);
    final publish = find.widgetWithText(FilledButton, AppStrings.communityPost);
    expect(
      tester.getBottomLeft(story).dy,
      lessThan(tester.getTopLeft(publish).dy),
    );
  });

  testWidgets('V2 family actions fit at narrow width with a long name', (
    tester,
  ) async {
    await _show(
      tester,
      const FamilyScreen(),
      overrides: [
        familyRepositoryProvider.overrideWithValue(_Family()),
        childLinksProvider.overrideWith(
          (_) => Stream.value([
            const FamilyLink(
              'child',
              'parent',
              'link',
              'D23CQCI01-N TRAN TIEN LOC',
              'Lan Chi',
            ),
          ]),
        ),
        parentLinkProvider.overrideWith((_) => Stream.value(null)),
      ],
      frame: 'F01-long-name',
      width: 320,
      textScale: 1.4,
    );
    final report = find.text(AppStrings.familyShowReport);
    final reminders = find.text(AppStrings.familySchedule).first;
    expect(
      tester.getBottomLeft(report).dy,
      lessThan(tester.getTopLeft(reminders).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('V2 Story cover keeps the vertical 9:16 aspect', (tester) async {
    await _show(
      tester,
      StoryScreen(content: CommunityContent.book(_book)),
      frame: 'I01',
    );
    final preview = tester.getSize(find.byType(AspectRatio));
    expect(preview.aspectRatio, closeTo(9 / 16, 0.001));
  });
}

Future<void> _show(
  WidgetTester tester,
  Widget screen, {
  List<Override> overrides = const [],
  required String frame,
  double width = 360,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
  tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  if (!_capture) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final output = Directory('build/readora-layout-review');
      await output.create(recursive: true);
      await File('${output.path}/$frame.png')
          .writeAsBytes(data.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}
