import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/services/mqtt_service.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/devices/data/reading_device_sync.dart';
import 'package:readora/features/audio/application/audio_controller.dart';
import 'package:readora/features/auth/application/preview_session.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/nfc/application/tag_router.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';

final book = Book(
  'karamazov',
  BookDraft(
    title: 'Anh em nhà Karamazov',
    authors: ['Fyodor Dostoevsky'],
    pageCount: 980,
    genreIds: ['world-lit'],
  ),
  BookStatus.reading,
  currentPage: 298,
  lastSessionAt: DateTime(2026, 11, 10, 20, 55),
);
const other = Book(
  'sapiens',
  BookDraft(title: 'Sapiens', authors: ['Yuval Noah Harari'], pageCount: 500),
  BookStatus.reading,
  currentPage: 131,
);
final now = DateTime(2026, 11, 11, 20, 15, 18);
ReadingSession fixture({
  SessionKind kind = SessionKind.read,
  bool complete = false,
  String? deviceId,
}) => ReadingSession(
  id: complete ? 'saved' : 'before',
  bookId: book.id,
  bookTitle: book.title,
  startedAt: now.subtract(const Duration(minutes: 42, seconds: 18)),
  endedAt: complete ? now : null,
  activeSec: complete ? 2538 : 0,
  localDate: '2026-11-11',
  trigger: kind == SessionKind.read
      ? SessionTrigger.nfc
      : SessionTrigger.player,
  kind: kind,
  deviceId: deviceId,
  startPage: 298,
  endPage: complete ? 312 : null,
  pauses: const [],
);
const captureEnabled = bool.fromEnvironment('CAPTURE_READORA_SESSIONS');
const demoDevice = ReadingDevice(
  'rd-k7m2q9x4wp3h',
  'Góc đọc phòng ngủ',
  'fixture',
  DevicesRepository.defaults,
  '1.0.0',
);
const demoProfile = AppUser(
  uid: 'fixture',
  displayName: 'Lan Chi',
  email: 'lan-chi@example.test',
  role: UserRole.user,
  status: UserStatus.active,
  stats: UserStats(),
  settings: UserSettings(
    dailyGoalMinutes: 60,
    defaultDeviceId: 'rd-k7m2q9x4wp3h',
  ),
);
final demoCheckins = [
  for (int offset = 1; offset <= 12; offset++)
    Checkin(
      date: sessionLocalDate(DateTime(2026, 11, 11 - offset)),
      autoReadSec: 360,
      autoListenSec: 0,
      manualMinutes: 0,
      manualPages: 0,
      qualified: true,
    ),
];

Future<void> snapshot(WidgetTester tester, GlobalKey key, String name) async {
  if (!captureEnabled) return;
  await tester.runAsync(() async {
    final im =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
    final data = await im.toByteData(format: ui.ImageByteFormat.png);
    await File('build/session-flow-review/after/$name.png')
        .writeAsBytes(data!.buffer.asUint8List());
    im.dispose();
  });
}

class FakeSessions implements SessionsRepository {
  FakeSessions(this.active);
  ReadingSession? active;
  final events = StreamController<ReadingSession?>.broadcast();
  final calls = <String>[];
  final deviceIds = <String?>[];

  @override
  Future<void> pause(
    String sessionId,
    PauseReason reason, {
    DateTime? at,
  }) async {
    calls.add('pause:${reason.name}');
  }

  Stream<ReadingSession?> states() async* {
    yield active;
    yield* events.stream;
  }

  @override
  Future<ReadingSession?> end(
    String sessionId, {
    DateTime? at,
    int? endPage,
    int? endTrack,
    int? endPositionSec,
    double? playbackSpeed,
    String? reflection,
  }) async {
    calls.add('end:$sessionId');
    active = null;
    events.add(null);
    return fixture(complete: true);
  }

  @override
  Future<ReadingSession> startRead({
    required Book book,
    required int startPage,
    SessionTrigger trigger = SessionTrigger.manual,
    String? tagId,
    String? deviceId,
  }) async {
    calls.add('start:${book.id}:$startPage:${trigger.name}');
    deviceIds.add(deviceId);
    final next = ReadingSession(
      id: 'started',
      bookId: book.id,
      bookTitle: book.title,
      startedAt: now,
      localDate: '2026-11-11',
      trigger: trigger,
      kind: SessionKind.read,
      pauses: const [],
      startPage: startPage,
    );
    active = next;
    events.add(next);
    return next;
  }

  @override
  Future<void> delete(String sessionId) async => calls.add('delete:$sessionId');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAudio implements AudioController {
  FakeAudio(this.calls);
  final List<String> calls;
  @override
  Future<void> stop() async => calls.add('stop-audio');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class RecordingMqtt implements MqttService {
  final states = <String>[];

  @override
  Future<void> publishSession(
    String deviceId, {
    required String state,
    String? sessionId,
    String? bookTitle,
  }) async {
    expect(deviceId, demoDevice.id);
    states.add(state);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Session listener waits until the profile authorizes access', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        firebaseEnabledProvider.overrideWithValue(true),
        currentUidProvider.overrideWithValue('new-account'),
        activeAccountIdProvider.overrideWithValue(null),
        sessionsRepositoryProvider.overrideWith(
          (_) => throw StateError('The profile does not exist yet'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(activeSessionProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      container.read(activeSessionProvider),
      const AsyncData<ReadingSession?>(null),
    );
  });

  testWidgets('Reading waits for presence and republishes on reconnect', (
    tester,
  ) async {
    final repo = FakeSessions(fixture(deviceId: demoDevice.id));
    final mqtt = RecordingMqtt();
    final telemetry = StreamController<DeviceState>.broadcast();
    addTearDown(repo.events.close);
    addTearDown(telemetry.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeAccountIdProvider.overrideWithValue(demoProfile.uid),
          currentUserProvider.overrideWith((_) => Stream.value(demoProfile)),
          activeSessionProvider.overrideWith((_) => repo.states()),
          sessionsRepositoryProvider.overrideWithValue(repo),
          mqttServiceProvider.overrideWithValue(mqtt),
          deviceStateProvider(demoDevice.id)
              .overrideWith((_) => telemetry.stream),
        ],
        child: Consumer(
          builder: (context, ref, _) {
            ref.watch(readingDeviceSyncProvider);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    telemetry.add(const DeviceState(online: true));
    await tester.pumpAndSettle();
    expect(mqtt.states, ['running']);
    expect(repo.calls, isEmpty);

    telemetry.add(const DeviceState(reconnecting: true));
    await tester.pumpAndSettle();
    telemetry.add(const DeviceState(online: true, present: true));
    await tester.pumpAndSettle();
    expect(mqtt.states, ['running', 'running']);
    expect(repo.calls, isEmpty);

    telemetry.add(const DeviceState(online: true, present: false));
    await tester.pumpAndSettle();
    expect(repo.calls, ['pause:away']);
  });

  setUpAll(() async {
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final font in fonts) {
      final loader = FontLoader(font['family'] as String);
      for (final face in font['fonts'] as List) {
        loader.addFont(rootBundle.load(face['asset'] as String));
      }
      await loader.load();
    }
  });

  for (final mode in [
    'countdown',
    'cancel countdown',
    'switch read',
    'switch listen',
    'cancel switch',
    'delete',
    'history back',
    'visual read',
  ]) {
    testWidgets('reading flow $mode', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
      tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
      addTearDown(tester.view.reset);
      final isSwitch = mode.contains('switch');
      final repo = FakeSessions(
        isSwitch ||
                mode == 'delete' ||
                mode == 'history back' ||
                mode == 'visual read'
            ? fixture(
                kind: mode == 'switch listen'
                    ? SessionKind.listen
                    : SessionKind.read,
              )
            : null,
      );
      addTearDown(repo.events.close);
      final note = Entry(
        id: 'note',
        draft: EntryDraft(
          type: EntryType.note,
          bookId: book.id,
          content: 'Ivan nói như thể đang tự cãi với chính mình. Đọc lại đoạn này sau.',
          page: 287,
        ),
        bookTitle: book.title,
        bookAuthors: book.authors,
        bookFormat: 'paper',
        createdAt: now,
        updatedAt: now,
        favorite: false,
        tags: const [],
      );
      final scope = ProviderContainer(
        overrides: [
          booksStreamProvider.overrideWith((_) => Stream.value([book, other])),
          entriesStreamProvider.overrideWith((_) => Stream.value([note])),
          tagRouteProvider('abcdef012345')
              .overrideWith((_) => Bound(book, 'Bookmark xanh')),
          readingClockProvider.overrideWithValue(() => now),
          activeSessionProvider.overrideWith((_) => repo.states()),
          sessionHistoryProvider.overrideWith(
            (_) => Stream.value([fixture(), fixture(complete: true)]),
          ),
          sessionsRepositoryProvider.overrideWithValue(repo),
          currentUserProvider.overrideWith((_) => Stream.value(demoProfile)),
          devicesProvider(false)
              .overrideWith((_) => Stream.value([demoDevice])),
          deviceStateProvider(demoDevice.id).overrideWith(
            (_) => Stream.value(
              const DeviceState(
                online: true,
                present: true,
                lightMode: LightMode.reading,
                brightness: 180,
              ),
            ),
          ),
          checkinsProvider.overrideWith((_) => Stream.value(demoCheckins)),
          audioControllerProvider.overrideWithValue(FakeAudio(repo.calls)),
        ],
      );
      addTearDown(scope.dispose);
      scope.read(previewSessionProvider.notifier).select(PreviewSession.reader);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: UncontrolledProviderScope(
            container: scope,
            child: const App(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final router = scope.read(routerProvider);
      Future<void> button(String label) async {
        final visible = find.widgetWithText(FilledButton, label).last;
        await tester.ensureVisible(visible);
        await tester.tap(visible);
        await tester.pumpAndSettle();
      }

      if (mode == 'visual read') {
        router.push('/read');
        await tester.pumpAndSettle();
        expect(find.text('42:18'), findsOneWidget);
        await snapshot(tester, key, 'U10');
      } else if (mode == 'history back') {
        router.push('/profile');
        await tester.pumpAndSettle();
        router.push('/read/history');
        await tester.pumpAndSettle();
        final back = find.byIcon(Symbols.arrow_back_rounded);
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/profile');

        router.go('/read/history');
        await tester.pumpAndSettle();
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/home');

        router.push('/read');
        await tester.pumpAndSettle();
        router.push('/read/finish');
        await tester.pumpAndSettle();
        await button(AppStrings.sessionSave);
        expect(router.state.matchedLocation, '/read/history');
        await tester.tap(back);
        await tester.pumpAndSettle();
        expect(router.state.matchedLocation, '/read');
      } else if (mode.contains('countdown')) {
        router.push('/nfc/tag/abcdef012345');
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.nfcStartCountdown(3)), findsOneWidget);
        await snapshot(tester, key, 'U09');
        if (mode == 'cancel countdown') router.pop();
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        if (mode == 'countdown') {
          expect(find.text(AppStrings.sessionStartPage), findsOneWidget);
          expect(repo.calls, isEmpty);
          await tester.tap(
            find.widgetWithText(FilledButton, AppStrings.nfcStartReading).last,
          );
          await tester.pumpAndSettle();
          expect(repo.calls, ['start:karamazov:298:nfc']);
          expect(repo.deviceIds, [demoDevice.id]);
        } else {
          expect(find.text(AppStrings.sessionStartPage), findsNothing);
          expect(repo.calls, isEmpty);
        }
      } else if (isSwitch) {
        router.push('/read', extra: other);
        await tester.pumpAndSettle();
        await button(AppStrings.nfcStartReading);
        expect(
          find.text(AppStrings.sessionSwitchTitle(book.title)),
          findsOneWidget,
        );
        if (mode == 'cancel switch') {
          router.pop();
          await tester.pumpAndSettle();
          expect(repo.calls, isEmpty);
        } else {
          await button(AppStrings.sessionFinish);
          expect(find.text(AppStrings.sessionStartPage), findsOneWidget);
          await button(AppStrings.nfcStartReading);
          if (mode == 'switch read') {
            expect(router.state.matchedLocation, '/read/finish');
            final page = find.byType(TextFormField).first;
            await tester.enterText(page, '312');
            FocusManager.instance.primaryFocus?.unfocus();
            tester.testTextInput.hide();
            await tester.pumpAndSettle();
            await snapshot(tester, key, 'U11');
            await button(AppStrings.sessionSave);
            expect(repo.calls, ['end:before', 'start:sapiens:131:manual']);
          } else {
            expect(repo.calls, [
              'stop-audio',
              'end:before',
              'start:sapiens:131:manual',
            ]);
          }
        }
      } else {
        router.push('/read/history');
        await tester.pumpAndSettle();
        await snapshot(tester, key, 'U12');
        final rows = find.text(book.title);
        expect(rows, findsNWidgets(2));
        await tester.longPress(rows.first);
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.sessionConfirmDelete), findsNothing);
        await tester.longPress(rows.last);
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.sessionConfirmDelete), findsOneWidget);
        await button(AppStrings.sessionDelete);
        expect(repo.calls, ['delete:saved']);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}
