import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/core/services/mqtt_service.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/data/user_repository.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';
import 'package:readora/features/stats/application/progress_demo.dart';
import 'package:readora/features/stats/domain/stats_calculator.dart';

final _now = DateTime(2026, 11, 11, 20, 15);
final _data = ProgressDemoData.seed(_now);
const _capture = bool.fromEnvironment('CAPTURE_PROGRESS_FLOW');
const _profile = AppUser(
  uid: 'progress',
  displayName: 'Lan Chi',
  email: 'progress@example.test',
  role: UserRole.user,
  status: UserStatus.active,
  stats: UserStats(currentStreak: 12, longestStreak: 21),
  settings: UserSettings(
    dailyGoalMinutes: 60,
    reminderEnabled: true,
    defaultDeviceId: 'reading-corner',
  ),
);
const _device = ReadingDevice(
  'reading-corner',
  'Góc đọc phòng ngủ',
  'progress',
  DevicesRepository.defaults,
  '1.0.0',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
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

  test('Demo reproduces selected-year titles, stars, check-ins and totals', () {
    expect(_data.books, hasLength(22));
    expect(_data.entries, hasLength(142));
    expect(finishedBooksInYear(_data.books, 2026), hasLength(12));
    expect(finishedBooksInYear(_data.books, 2025), hasLength(3));
    expect(genreDistribution(_data.books, 2026), {
      'world-lit': 10,
      'mystery': 2,
      'philosophy': 3,
      'self-help': 1,
      'psychology': 3,
      'business': 1,
    });
    expect(ratingDistribution(_data.books, 2026), {
      1: 0,
      2: 0,
      3: 0,
      4: 5,
      5: 7,
    });
    expect(ratingDistribution(_data.books, 2025), {
      1: 0,
      2: 0,
      3: 0,
      4: 1,
      5: 2,
    });
    final dates = _data.checkins
        .where((day) => day.qualified)
        .map((day) => day.date)
        .toSet();
    expect(computeStreak(dates, _now), (current: 12, longest: 21));
    expect(computeStreak({...dates, '2026-11-12'}, _now).longest, 21);
    final week = readingTimePoints(
      records: _data.checkins,
      today: _now,
      year: 2026,
      weekly: true,
      activeSession: _data.active,
    );
    expect(week.map((row) => row.read ~/ 60), [
      510,
      170,
      170,
      170,
      0,
      0,
      275,
      275,
      370,
      415,
      445,
      103,
    ]);
    expect(week.map((row) => row.listen ~/ 60), [
      0,
      0,
      0,
      40,
      210,
      210,
      220,
      40,
      30,
      160,
      188,
      22,
    ]);
    expect(week.map((row) => row.manual ~/ 60).reduce((a, b) => a + b), 15);
    expect(week.last.active ~/ 60, 42);
    final reading = _data.sessions.where(
      (session) => session.kind == SessionKind.read,
    );
    expect(
      reading.fold<int>(0, (total, session) => total + session.activeSec),
      172 * 3600,
    );
    expect(
      reading.fold<int>(
        0,
        (total, session) => total + session.endPage! - session.startPage!,
      ),
      6535,
    );
  });

  testWidgets('U18 shows year metrics, charts and dropdown', (tester) async {
    final harness = await _open(tester, '/stats');
    expect(find.text('191'), findsOneWidget);
    // U18 scopes counts to the selected year. One of the 142 entries is from 2025.
    expect(find.text('141'), findsOneWidget);
    await harness.screenshot('U18');
    await _show(tester, find.text(AppStrings.statsTime));
    await harness.screenshot('U18-time');
    await _show(tester, find.text(AppStrings.statsHeat));
    await harness.screenshot('U18-streak');
    await _show(tester, find.text(AppStrings.statsGenres));
    expect(find.text('Văn học nước ngoài'), findsOneWidget);
    await _show(tester, find.text(AppStrings.statsRatings));
    await harness.screenshot('U18-charts');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 1800));
    await tester.pumpAndSettle();
    final currentYear = find.text(AppStrings.statsYear(2026));
    await _show(tester, currentYear);
    await tester.tap(currentYear);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.statsYear(2025)).last);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.statsBooksFinished(2025)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('U18 has the illustrated empty state for a new account', (
    tester,
  ) async {
    final harness = await _open(tester, '/stats', empty: true);
    expect(find.text(AppStrings.statsInsufficient), findsOneWidget);
    await harness.screenshot('U18-empty');
  });

  testWidgets('U19 stays in Home tab and saves manual check-in', (
    tester,
  ) async {
    final harness = await _open(tester, '/checkin');
    expect(find.text(AppStrings.home), findsOneWidget);
    expect(find.text(AppStrings.library), findsOneWidget);
    expect(find.text(AppStrings.checkinPending), findsOneWidget);
    expect(find.text('12'), findsWidgets);
    await harness.screenshot('U19');
    final day = find.text('10').last;
    await tester.ensureVisible(day);
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(find.text('87 phút'), findsOneWidget);
    expect(find.text(_data.books[7].title), findsOneWidget);
    await harness.screenshot('U19-day');
    await tester.tap(find.text(AppStrings.checkinHistory), warnIfMissed: false);
    await tester.pumpAndSettle();
    harness.scope.read(routerProvider).go('/checkin');
    await tester.pumpAndSettle();
    await _show(
      tester,
      find.widgetWithText(FilledButton, AppStrings.checkinTitle),
    );
    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.checkinTitle),
    );
    await tester.pumpAndSettle();
    await harness.screenshot('U19-manual');
    await tester.enterText(find.byType(TextField).first, '12');
    await tester.enterText(find.byType(TextField).at(1), '4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final submit = find
        .widgetWithText(FilledButton, AppStrings.checkinTitle)
        .last;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(harness.checkins.saved, ('2026-11-11', 12, 4));
    expect(find.text(AppStrings.checkinDone), findsOneWidget);
  });

  testWidgets('U28 seven version taps open an isolated dev demo', (
    tester,
  ) async {
    final harness = await _open(tester, '/settings');
    expect(find.text(AppStrings.profileReminderHint), findsOneWidget);
    await harness.screenshot('U28');
    await tester.tap(
      find.widgetWithText(SwitchListTile, AppStrings.profileReminder),
    );
    await tester.pumpAndSettle();
    expect(harness.settings.uid, _profile.uid);
    expect(harness.settings.saved?.reminderEnabled, isFalse);
    expect(harness.settings.saved?.dailyGoalMinutes, 60);
    final version = find.text(AppStrings.profileVersion);
    await _show(tester, version);
    await harness.screenshot('U28-scroll');
    for (var tap = 0; tap < 6; tap++) {
      await tester.tap(version);
    }
    await tester.pump(const Duration(seconds: 3, milliseconds: 1));
    await tester.tap(version);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileDebugTitle), findsNothing);
    await tester.pump(const Duration(seconds: 3));

    for (var tap = 0; tap < 7; tap++) {
      await tester.tap(version);
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileDebugTitle), findsOneWidget);
    await tester.tap(find.text(AppStrings.profileDemoSeed));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileDemoReady), findsOneWidget);
    await tester.tap(find.text(AppStrings.profileDemoStats));
    await tester.pumpAndSettle();
    expect(find.text('191'), findsOneWidget);
    expect(harness.checkins.saved, isNull);
  });
}

Future<void> _show(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(target, 180, scrollable: scroll);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<_Harness> _open(
  WidgetTester tester,
  String location, {
  bool empty = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 800);
  tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
  tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
  addTearDown(tester.view.reset);
  final checkins = _Checkins(empty ? [] : _data.checkins);
  final settings = _SettingsWriter();
  final scope = ProviderContainer(
    overrides: [
      appAccessProvider.overrideWithValue(AppAccess.reader),
      currentUserProvider.overrideWith((_) => Stream.value(_profile)),
      readingClockProvider.overrideWithValue(() => _now),
      checkinsProvider.overrideWith((_) => checkins.records()),
      checkinServiceProvider.overrideWithValue(checkins),
      userRepositoryProvider.overrideWithValue(settings),
      activeSessionProvider.overrideWith(
        (_) => Stream.value(empty ? null : _data.active),
      ),
      sessionHistoryProvider.overrideWith(
        (_) => Stream.value(empty ? [] : _data.sessions),
      ),
      booksStreamProvider.overrideWith(
        (_) => Stream.value(empty ? [] : _data.books),
      ),
      entriesStreamProvider.overrideWith(
        (_) => Stream.value(empty ? [] : _data.entries),
      ),
      devicesProvider(false).overrideWith((_) => Stream.value([_device])),
      deviceStateProvider(_device.id)
          .overrideWith((_) => Stream.value(const DeviceState())),
    ],
  );
  addTearDown(() {
    scope.dispose();
    unawaited(checkins.close());
  });
  final boundary = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundary,
      child: UncontrolledProviderScope(container: scope, child: const App()),
    ),
  );
  await tester.pumpAndSettle();
  scope.read(routerProvider).push(location);
  await tester.pumpAndSettle();
  return _Harness(tester, boundary, scope, checkins, settings);
}

class _Harness {
  _Harness(this.tester, this.key, this.scope, this.checkins, this.settings);
  final WidgetTester tester;
  final GlobalKey key;
  final ProviderContainer scope;
  final _Checkins checkins;
  final _SettingsWriter settings;

  Future<void> screenshot(String name) async {
    if (!_capture) return;
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('build/progress-flow-review/after/$name.png')
            .writeAsBytes(png!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  }
}

class _SettingsWriter implements UserRepository {
  String? uid;
  UserSettings? saved;

  @override
  Future<void> updateSettings(String uid, UserSettings settings) async {
    this.uid = uid;
    saved = settings;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Checkins implements CheckinService {
  _Checkins(this._list);
  List<Checkin> _list;
  final _updates = StreamController<List<Checkin>>.broadcast();
  (String, int, int)? saved;
  Stream<List<Checkin>> records() async* {
    yield _list;
    yield* _updates.stream;
  }

  @override
  Future<void> manualCheckin({
    required String date,
    int minutes = 0,
    int pages = 0,
    String? bookId,
    String? note,
  }) async {
    saved = (date, minutes, pages);
    _list = [
      ..._list.where((day) => day.date != date),
      Checkin(
        date: date,
        autoReadSec: 0,
        autoListenSec: 0,
        manualMinutes: minutes,
        manualPages: pages,
        qualified: true,
      ),
    ];
    _updates.add(_list);
  }

  Future<void> close() async {
    await _updates.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
