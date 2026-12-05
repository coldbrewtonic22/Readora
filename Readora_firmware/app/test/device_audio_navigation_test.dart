import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/core/services/mqtt_service.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/audio/application/audio_controller.dart';
import 'package:readora/features/audio/data/audio_repository.dart';
import 'package:readora/features/audio/domain/audio_book_data.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/application/preview_session.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/auth/data/user_repository.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/books/data/books_repository.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/devices/data/device_delivery.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';

const device = ReadingDevice(
  'rd-k7m2q9x4wp3h',
  'Góc đọc phòng ngủ',
  'demo',
  DevicesRepository.defaults,
  '1.0.0',
);
const profile = AppUser(
  uid: 'demo',
  displayName: 'Lan Chi',
  email: 'lanchi@example.test',
  role: UserRole.user,
  status: UserStatus.active,
  stats: UserStats(),
  settings: UserSettings(
    dailyGoalMinutes: 60,
    reminderEnabled: true,
    defaultDeviceId: 'rd-k7m2q9x4wp3h',
  ),
);
final book = Book(
  'peace',
  BookDraft(
    title: 'Chiến tranh và hòa bình',
    authors: ['Lev Tolstoy'],
    format: BookFormat.audio,
    source: BookSource.librivox,
    audio: AudioBookData(
      source: 'librivox',
      librivoxId: '1',
      tracks: [
        for (var index = 1; index <= 365; index++)
          switch (index) {
            10 => const AudioTrack(
              title: 'Book One: Chapter X',
              durationSec: 1367,
            ),
            11 => const AudioTrack(
              title: 'Book One: Chapter XI',
              durationSec: 1196,
            ),
            12 => const AudioTrack(
              title: 'Book One: Chapter XII',
              durationSec: 1450,
            ),
            13 => const AudioTrack(
              title: 'Book One: Chapter XIII',
              durationSec: 1294,
            ),
            14 => const AudioTrack(
              title: 'Book One: Chapter XIV',
              durationSec: 1022,
            ),
            15 => const AudioTrack(
              title: 'Book One: Chapter XV',
              durationSec: 1218,
            ),
            16 => const AudioTrack(
              title: 'Book One: Chapter XVI',
              durationSec: 1125,
            ),
            _ => AudioTrack(title: 'Chapter $index', durationSec: 600),
          },
      ],
    ),
  ),
  BookStatus.reading,
);

class DemoPlayer implements AudioPlayer {
  @override
  ProcessingState get processingState => ProcessingState.ready;
  final errors = StreamController<PlayerException>.broadcast();
  bool reloaded = false;
  @override
  Stream<PlayerException> get errorStream => errors.stream;
  @override
  Future<Duration?> load() async {
    reloaded = true;
    return duration;
  }

  @override
  Stream<PlayerState> get playerStateStream =>
      Stream.value(PlayerState(playing, ProcessingState.ready));
  @override
  Stream<Duration> get positionStream => Stream.value(position);
  @override
  Duration get position => const Duration(minutes: 18, seconds: 42);
  @override
  Duration get duration => const Duration(minutes: 24, seconds: 10);
  @override
  bool playing = true;
  @override
  int get currentIndex => 11;
  @override
  double get speed => 1.25;
  int? soughtChapter;
  Duration? soughtPosition;
  @override
  Future<void> seek(Duration? position, {int? index}) async {
    soughtChapter = index;
    soughtPosition = position;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class DemoController implements AudioController {
  @override
  final DemoPlayer player = DemoPlayer();
  VoidCallback? publishOpened;
  int playCount = 0;

  @override
  Future<void> toggle() async {
    playCount++;
    player.playing = !player.playing;
  }

  @override
  Future<void> flushPosition() async {}
  @override
  Book? book;
  @override
  Future<void> open(Book target) async {
    if (target.id == 'missing') {
      throw const AppException(AppStrings.audioFileMissing);
    }
    await Future<void>.value();
    book = target;
    publishOpened?.call();
  }

  @override
  Future<void> seekTo(Duration position, {int? index}) =>
      player.seek(position, index: index);

  @override
  Future<void> selectTrack(int index) => seekTo(Duration.zero, index: index);

  @override
  Future<void> retry() async {
    await player.load();
  }

  @override
  bool completed(int index) => index < 11;
  @override
  int sleepMinutes = 0;
  @override
  Duration? get sleepRemaining => null;
  @override
  void sleepAfter(Duration? duration, {bool chapter = false}) {
    sleepMinutes = chapter ? -1 : duration?.inMinutes ?? 0;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LibrivoxClient catalog({required List<Uri> requests}) => LibrivoxClient(
  MockClient((request) async {
    requests.add(request.url);
    final title =
        request.url.queryParameters['title'] ??
        'White Nights and Other Stories';
    if (title == 'no-result') return http.Response('{"books":[]}', 200);
    if (title == 'network-error' ||
        title == 'Wuthering' ||
        title == 'The White Nights & Other Stories') {
      return http.Response('', 522);
    }
    const demo = <String, (String, String, int, int)>{
      'War and Peace': ('Leo', 'Tolstoy', 61, 365),
      'Crime and Punishment': ('Fyodor', 'Dostoyevsky', 22, 42),
      'The Brothers Karamazov': ('Fyodor', 'Dostoyevsky', 37, 96),
      'The Idiot': ('Fyodor', 'Dostoyevsky', 24, 48),
      'White Nights and Other Stories': ('Fyodor', 'Dostoyevsky', 9, 12),
      'Wuthering Heights': ('Emily', 'Brontë', 12, 34),
      "Nobody's Boy": ('Hector', 'Malot', 13, 43),
    };
    final (first, last, hours, chapters) = demo[title] ?? ('', '', 1, 1);
    return http.Response(
      jsonEncode({
        'books': [
          {
            'id': title == 'War and Peace' ? '1' : title,
            'title': title,
            'language': 'English',
            'authors': [
              {'first_name': first, 'last_name': last},
            ],
            'sections': [
              for (var index = 0; index < chapters; index++)
                {
                  'title': index == 0 ? 'First Night' : 'Chapter ${index + 1}',
                  'playtime': (3600 * hours / chapters).ceil(),
                  'listen_url': 'https://example.test/chapter.mp3',
                },
            ],
          },
        ],
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }),
);

const shouldCapture =
    bool.fromEnvironment('CAPTURE_U25_U32') ||
    bool.fromEnvironment('CAPTURE_AUDIOBOOK_FLOW') ||
    booksDevicesCapture ||
    booksDevicesCapture ||
    libraryCapture ||
    totalAuditCapture ||
    fiveCapture;
const booksDevicesCapture = bool.fromEnvironment('CAPTURE_BOOKS_DEVICES');
const audioFlowCapture = bool.fromEnvironment('CAPTURE_AUDIOBOOK_FLOW');
const libraryCapture = bool.fromEnvironment('CAPTURE_LIBRARY_CONSISTENCY');
const totalAuditCapture = bool.fromEnvironment('CAPTURE_TOTAL_AUDIT');
const fiveCapture = bool.fromEnvironment('CAPTURE_FIVE_DELIVERABLES');

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!shouldCapture ||
      (totalAuditCapture && name != 'A01' && name != 'A06') ||
      (libraryCapture && !RegExp(r'^(U06|U08|A01)').hasMatch(name)) ||
      (fiveCapture &&
          !RegExp(r'^(C03|U06|U14|U26|U28|A10|A11)').hasMatch(name))) {
    return;
  }
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (audioFlowCapture && !RegExp(r'^U(01|29|30|31|32)').hasMatch(name)) {
      return;
    }
    if (booksDevicesCapture &&
        !RegExp(r'^(U(06|07|14|15|16|17|25|26)|A1[01])').hasMatch(name)) {
      image.dispose();
      return;
    }
    final review = totalAuditCapture
        ? 'total-qa'
        : fiveCapture
        ? 'five-deliverables'
        : libraryCapture
        ? 'library-consistency'
        : booksDevicesCapture
        ? 'books-device-review'
        : (audioFlowCapture ? 'audiobook-flow-review' : 'device-audio-review');
    await File('build/$review/after/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (!shouldCapture) return;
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
  final exampleEntry = Entry(
    id: 'entry',
    draft: const EntryDraft(
      type: EntryType.note,
      bookId: 'demo-1',
      content: 'Hạnh phúc khi đọc sách',
      tags: ['Đọc lại'],
    ),
    bookTitle: 'Đêm trắng',
    bookAuthors: const ['Fyodor Dostoevsky'],
    bookFormat: 'paper',
    createdAt: DateTime(2026, 11, 11),
    updatedAt: DateTime(2026, 11, 11),
    favorite: false,
    tags: const ['Đọc lại'],
  );
  final finalEntry = Entry(
    id: 'final_demo-1',
    draft: const EntryDraft(
      type: EntryType.note,
      noteKind: NoteKind.finalNote,
      bookId: 'demo-1',
      content: 'Cảm nghĩ đã lưu',
    ),
    bookTitle: 'Đêm trắng',
    bookAuthors: const ['Fyodor Dostoevsky'],
    bookFormat: 'paper',
    createdAt: DateTime(2025, 11, 11),
    updatedAt: DateTime(2025, 11, 11),
    favorite: false,
    tags: const [],
  );
  final listeningStarted = DateTime(2026, 11, 28, 10);
  final pausedListening = ReadingSession(
    id: 'paused-listening',
    bookId: book.id,
    bookTitle: book.draft.title,
    startedAt: listeningStarted,
    localDate: '2026-11-28',
    trigger: SessionTrigger.player,
    kind: SessionKind.listen,
    pauses: [
      SessionPause(
        listeningStarted.add(const Duration(minutes: 5)),
        null,
        PauseReason.manual,
      ),
    ],
  );
  const cases = {
    'C03': '/login',
    'U06': '/books/edit',
    'U08': '/books/demo-1/finish',
    'A01': '/admin',
    'U07': '/books/demo-1',
    'U14': '/entry/new?book=demo-1&note=1',
    'U15': '/entries',
    'U16': '/entries/entry',
    'U17': '/search',
    'A10': '/admin/devices',
    'A11': '/admin/devices/rd-k7m2q9x4wp3h',
    'U25': '/devices',
    'U26': '/devices/rd-k7m2q9x4wp3h',
    'U27': '/profile',
    'U28': '/settings',
    'U29': '/audio/discover',
    'U30': '/audio/play/peace',
    'U31': '/audio/play/peace',
    'U32': '/audio/local',
    'U28-unlinked': '/settings',
    'U30-missing': '/audio/play/missing',
    'U30-error': '/audio/play/peace',
    'U30-marker': '/audio/play/peace?track=11&at=1119&play=1',
    'U30-finished': '/audio/play/peace',
    'U01-mini': '/audio/play/peace',
    'U29-search': '/audio/discover',
  };
  for (final entry in cases.entries) {
    testWidgets('capture ${entry.key}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
      tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
      addTearDown(tester.view.reset);
      final controller = DemoController();
      if (entry.key == 'U30-marker' || entry.key == 'U01-mini') {
        controller.player.playing = false;
      }
      addTearDown(controller.player.errors.close);
      final mqtt = _DemoMqtt();
      final devices = _DemoDevices();
      final importer = _DemoImporter(shortList: entry.key == 'U30-missing');
      final books = PreviewBooksRepository();
      addTearDown(books.dispose);
      final admin = entry.key.startsWith('A');
      final login = entry.key == 'C03';
      Book? paper;
      if (entry.key.startsWith('U0') || entry.key.startsWith('U1')) {
        final id = await books.create(
          const BookDraft(
            title: 'Đêm trắng',
            authors: ['Fyodor Dostoevsky'],
            pageCount: 252,
          ),
          status: BookStatus.reading,
        );
        await books.updatePage(id, 86);
        if (entry.key == 'U08') {
          await books.updateReadingStatus(
            id,
            BookStatus.finished,
            DateTime(2025, 11, 7),
            DateTime(2025, 11, 11),
          );
        }
        paper = await books.getById(id);
      }
      final requests = <Uri>[];
      final scope = ProviderContainer(
        overrides: [
          appAccessProvider.overrideWith(
            (_) => admin
                ? AppAccess.admin
                : login
                ? AppAccess.signedOut
                : AppAccess.reader,
          ),
          isAdminProvider.overrideWithValue(admin),
          if (admin)
            userRepositoryProvider.overrideWithValue(_DemoUserRepository()),
          entriesStreamProvider.overrideWith(
            (_) => Stream.value(
              entry.key == "U08" ? [finalEntry] : [exampleEntry],
            ),
          ),
          currentUserProvider.overrideWith((_) => Stream.value(profile)),
          booksRepositoryProvider.overrideWithValue(books),
          booksStreamProvider.overrideWith(
            (_) => books.watchAll().map(
              (created) => [
                ...created,
                book,
                const Book(
                  'heights',
                  BookDraft(
                    title: 'Đồi gió hú',
                    authors: ['Emily Brontë'],
                    source: BookSource.librivox,
                    format: BookFormat.audio,
                    audio: AudioBookData(
                      source: 'librivox',
                      librivoxId: 'Wuthering Heights',
                      tracks: [],
                    ),
                  ),
                  BookStatus.want,
                ),
                if (entry.key == 'U30-missing')
                  const Book(
                    'missing',
                    BookDraft(
                      title: 'Không gia đình',
                      authors: ['Hector Malot'],
                      format: BookFormat.audio,
                      source: BookSource.localAudio,
                      audio: AudioBookData(
                        source: 'local',
                        localDeviceId: 'other-device',
                        currentTrack: 1,
                        positionSec: 380,
                        tracks: [
                          AudioTrack(title: 'Chương 1 – Ở làng'),
                          AudioTrack(title: 'Chương 2 – Người cha nuôi'),
                        ],
                      ),
                    ),
                    BookStatus.reading,
                  ),
              ],
            ),
          ),
          if (admin)
            devicesProvider(true).overrideWith((_) => Stream.value([device])),
          devicesProvider(false).overrideWith(
            (_) => Stream.value(entry.key == 'U28-unlinked' ? [] : [device]),
          ),
          deviceStateProvider(device.id).overrideWith(
            (_) => Stream.value(
              const DeviceState(
                online: true,
                present: true,
                lux: 32,
                brightness: 180,
                lightMode: LightMode.auto,
                firmware: '1.0.0',
              ),
            ),
          ),
          devicesRepositoryProvider.overrideWithValue(devices),
          mqttServiceProvider.overrideWithValue(mqtt),
          if (entry.key == 'U26') ...[
            activeSessionProvider.overrideWith(
              (_) => Stream.value(pausedListening),
            ),
            readingClockProvider.overrideWithValue(
              () => listeningStarted.add(const Duration(minutes: 6)),
            ),
            deviceDeliveryProvider.overrideWith((ref) {
              final delivery = DeviceDelivery(
                key: 'test-u26-paused-listening',
                mqtt: mqtt,
                load: () async => null,
                save: (_) async {},
              );
              delivery.observe(pausedListening);
              ref.onDispose(delivery.close);
              return delivery;
            }),
          ],
          librivoxProvider.overrideWithValue(catalog(requests: requests)),
          localAudioImporterProvider.overrideWithValue(importer),
          audioControllerProvider.overrideWithValue(controller),
        ],
      );
      addTearDown(scope.dispose);
      controller.publishOpened = () =>
          scope.read(openedAudioBookProvider.notifier).set(controller.book);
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
      scope
          .read(routerProvider)
          .push(entry.value, extra: entry.key == 'U06' ? paper : null);
      await tester.pumpAndSettle();
      switch (entry.key) {
        case 'C03':
          final googleLabel = find.text(AppStrings.signInGoogle);
          expect(googleLabel, findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName ==
                      'assets/brand/google-g.png',
            ),
            findsOneWidget,
          );
          if (fiveCapture) {
            final context = tester.element(googleLabel);
            await tester.runAsync(() async {
              await precacheImage(
                const AssetImage('assets/brand/google-g.png'),
                context,
              );
            });
            final fields = find.byType(TextFormField);
            await tester.enterText(fields.first, 'lanchi@example.com');
            await tester.enterText(fields.last, 'MockupPass123');
            FocusManager.instance.primaryFocus?.unfocus();
            await tester.pumpAndSettle();
          }
          await capture(tester, key, entry.key);
        case 'U06':
          expect(find.widgetWithText(TextField, 'Đêm trắng'), findsOneWidget);
          await capture(tester, key, entry.key);
          final start = find.text(AppStrings.bookReadingStart);
          await tester.scrollUntilVisible(
            start,
            320,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          await capture(tester, key, 'U06-dates');
          await tapVisible(tester, start);
          expect(find.byType(DatePickerDialog), findsOneWidget);
          Navigator.of(tester.element(find.byType(DatePickerDialog))).pop();
          await tester.pumpAndSettle();
        case 'U08':
          expect(
            find.widgetWithText(TextField, finalEntry.content),
            findsOneWidget,
          );
          await capture(tester, key, entry.key);
        case 'A01':
          expect(find.text('85'), findsOneWidget);
          expect(find.text(AppStrings.profileBooks), findsOneWidget);
          await capture(tester, key, entry.key);
          tester.view.physicalSize = const Size(320, 640);
          tester.platformDispatcher.textScaleFactorTestValue = 1.35;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.tap(find.byTooltip(AppStrings.profileTitle));
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.signOut), findsOneWidget);
          await tester.tap(find.text(AppStrings.adminGenres));
          await tester.pumpAndSettle();
          expect(
            scope.read(routerProvider).state.matchedLocation,
            '/admin/genres',
          );
          expect(find.text(AppStrings.adminGenreCount(13)), findsOneWidget);
          expect(find.text('Văn học Việt Nam'), findsOneWidget);
          expect(tester.takeException(), isNull);
          tester.view.physicalSize = const Size(360, 800);
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          await tester.pumpAndSettle();
          await capture(tester, key, 'A06');
        case 'U07':
          expect(find.text('Đêm trắng'), findsWidgets);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.byType(PopupMenuButton<String>));
          await tapVisible(tester, find.text(AppStrings.bookReadingStatus));
          await capture(tester, key, 'U07-status');
        case 'U14':
          expect(find.text(AppStrings.entriesSaveNote), findsOneWidget);
          await capture(tester, key, entry.key);
        case 'U15':
        case 'U16':
          expect(find.text('Đọc lại'), findsOneWidget);
          await capture(tester, key, entry.key);
        case 'U17':
          await tester.enterText(find.byType(TextField).first, 'hanh phuc');
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          expect(find.textContaining('1 kết quả'), findsOneWidget);
          await capture(tester, key, entry.key);
        case 'A10':
          expect(find.textContaining(profile.displayName), findsOneWidget);
          await capture(tester, key, entry.key);
        case 'A11':
          expect(find.textContaining(profile.email), findsOneWidget);
          expect(find.text(AppStrings.deviceAdminPrivacy), findsOneWidget);
          expect(find.textContaining(AppStrings.deviceOnline), findsOneWidget);
          final testLight = find.widgetWithText(
            FilledButton,
            AppStrings.deviceAdminTest,
          );
          final revoke = find.widgetWithText(
            OutlinedButton,
            AppStrings.deviceRevoke,
          );
          final delete = find.widgetWithText(
            FilledButton,
            AppStrings.deviceDelete,
          );
          expect(
            tester.getTopLeft(revoke).dy - tester.getBottomLeft(testLight).dy,
            greaterThanOrEqualTo(12),
          );
          expect(
            tester.getTopLeft(delete).dy - tester.getBottomLeft(revoke).dy,
            greaterThanOrEqualTo(12),
          );
          await capture(tester, key, entry.key);
        case 'U25':
          expect(find.text(AppStrings.deviceLink), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text(device.name));
          expect(find.text(AppStrings.deviceLight), findsOneWidget);
        case 'U26':
          expect(find.textContaining(AppStrings.deviceOnline), findsOneWidget);
          await capture(tester, key, entry.key);
          final brightnessSlider = tester.widget<Slider>(find.byType(Slider));
          brightnessSlider.onChanged!(50);
          brightnessSlider.onChangeEnd!(50);
          await tester.pumpAndSettle();
          final delivery = scope.read(deviceDeliveryProvider)!;
          await delivery.flush();
          delivery.close();
          expect(devices.savedSetting, (device.id, 'readingBrightness', 128));
          expect(mqtt.config, (device.id, 128));
          expect(scope.read(activeSessionProvider).value, pausedListening);
          expect(mqtt.sessionCommands, isEmpty);
          expect(mqtt.command, isNull);
          expect(find.text(AppStrings.deviceError), findsNothing);
          await tapVisible(tester, find.text(AppStrings.deviceTest));
          expect(mqtt.command, (device.id, LightMode.test, 180));
        case 'U27':
          expect(find.text(profile.email), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text(AppStrings.profileSettings));
          expect(find.text(AppStrings.profileAwayTimeout), findsOneWidget);
        case 'U28':
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text(AppStrings.profileAwayTimeout));
          expect(find.text(AppStrings.deviceLight), findsOneWidget);
        case 'U28-unlinked':
          expect(find.text(AppStrings.profileNoDevice), findsOneWidget);
          expect(find.text(AppStrings.profileAwayTimeout), findsNothing);
          expect(
            tester
                .widget<SwitchListTile>(find.byType(SwitchListTile).first)
                .onChanged,
            isNull,
          );
          await capture(tester, key, entry.key);
        case 'U29':
          expect(
            requests.where(
              (request) => request.queryParameters.containsKey('title'),
            ),
            hasLength(7),
          );
          expect(
            find.textContaining(AppStrings.audioInLibrary),
            findsNWidgets(2),
          );
          await capture(tester, key, entry.key);
          final whiteNights = find.text('White Nights and Other Stories');
          await tester.scrollUntilVisible(
            whiteNights,
            152,
            scrollable: find.byType(Scrollable).first,
          );
          await tapVisible(tester, whiteNights);
          expect(find.text('First Night'), findsOneWidget);
          await capture(tester, key, 'U29-detail');
          await tapVisible(tester, find.text(AppStrings.audioAdd));
          expect((await books.getById('demo-1'))?.status, BookStatus.reading);
        case 'U29-search':
          final query = find.byType(TextField).first;
          await tester.enterText(query, 'no-result');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.entriesNoResults), findsOneWidget);
          await tester.enterText(query, 'network-error');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.audioNetworkError), findsOneWidget);
          await capture(tester, key, entry.key);
          await tester.enterText(query, 'Wuthering');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(
            find.text(AppStrings.audioSuggestionsFallback),
            findsOneWidget,
          );
          expect(find.text('Wuthering Heights'), findsOneWidget);
          await tester.enterText(query, 'The White Nights & Other Stories');
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(find.text('White Nights and Other Stories'), findsOneWidget);
          await tapVisible(tester, find.text(AppStrings.catalogAuthors));
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(
            requests.last.queryParameters['author'],
            'The White Nights & Other Stories',
          );
        case 'U30-error':
          controller.player.errors.add(
            PlayerException(0, 'Fixture failure', 1),
          );
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.audioUnavailable), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.byTooltip(AppStrings.retry));
          expect(controller.player.reloaded, isTrue);
          expect(find.text(AppStrings.audioUnavailable), findsNothing);
        case 'U30':
          expect(find.text('Book One: Chapter XII'), findsOneWidget);
          expect(find.text('18:42'), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text('1.25×'));
          expect(find.text('1.75×'), findsOneWidget);
        case 'U30-missing':
          expect(find.text(AppStrings.audioRelinkTitle), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text(AppStrings.audioRelink));
          expect(find.text(AppStrings.audioRelinkHint), findsOneWidget);
          await tapVisible(
            tester,
            find.widgetWithText(FilledButton, AppStrings.audioImportChoose),
          );
          expect(find.text(AppStrings.audioRelinkSave), findsOneWidget);
          expect(find.text('Chương 2 – Người cha nuôi'), findsOneWidget);
        case 'U30-marker':
          expect(controller.player.soughtChapter, 11);
          expect(
            controller.player.soughtPosition,
            const Duration(seconds: 1119),
          );
          expect(controller.playCount, 1);
          expect(controller.player.playing, isTrue);
        case 'U30-finished':
          scope.read(finishedAudioBookProvider.notifier).set(book);
          await tester.pumpAndSettle();
          expect(find.text(AppStrings.audioReachedEnd), findsOneWidget);
          await tapVisible(tester, find.text(AppStrings.audioFinishConfirm));
          expect(find.text(AppStrings.finishBook), findsOneWidget);
        case 'U01-mini':
          await tapVisible(tester, find.byIcon(Symbols.expand_more_rounded));
          expect(find.text('Chương 12 · 18:42'), findsOneWidget);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.byTooltip(AppStrings.audioPlay));
          expect(controller.player.playing, isTrue);
          await tapVisible(tester, find.text('Chương 12 · 18:42'));
          expect(find.text(AppStrings.audioListening), findsOneWidget);
        case 'U31':
          await tapVisible(tester, find.text(AppStrings.audioTrack).last);
          expect(find.text('Book One: Chapter XII'), findsWidgets);
          expect(find.byIcon(Symbols.check_rounded), findsWidgets);
          await capture(tester, key, entry.key);
          await tapVisible(tester, find.text(AppStrings.audioSleep).last);
          await capture(tester, key, 'U31-timer');
          await tapVisible(
            tester,
            find.text(AppStrings.sessionMinuteCount(15)),
          );
          expect(controller.sleepMinutes, 15);
        case 'U32':
          expect(find.text(AppStrings.audioChooseFiles), findsOneWidget);
          await capture(tester, key, 'U32-empty');
          await tapVisible(
            tester,
            find.widgetWithText(FilledButton, AppStrings.audioImportChoose),
          );
          await capture(tester, key, 'U32');
          await tapVisible(
            tester,
            find.byTooltip(AppStrings.audioRenameTrack).first,
          );
          await tester.enterText(find.byType(TextFormField), 'Mở đầu');
          await tapVisible(
            tester,
            find.widgetWithText(FilledButton, AppStrings.nfcSave),
          );
          tester
              .widget<ReorderableListView>(find.byType(ReorderableListView))
              .onReorderItem!(0, 1);
          await tester.pumpAndSettle();
          await tapVisible(tester, find.text(AppStrings.audioImportNext));
          await tester.enterText(
            find.byType(TextField).first,
            'Không gia đình',
          );
          tester.testTextInput.hide();
          await tester.pumpAndSettle();
          final genre = find.text('Văn học nước ngoài');
          final page = find.byType(Scrollable).first;
          await tester.scrollUntilVisible(genre, 160, scrollable: page);
          await tapVisible(tester, genre);
          await tapVisible(tester, find.text(AppStrings.audioSaveLocal));
          final copying = find.text(AppStrings.audioCopyProgress(1, 5));
          await tester.scrollUntilVisible(copying, 160, scrollable: page);
          expect(copying, findsOneWidget);
          await capture(tester, key, 'U32-copying');
          importer.finish.complete();
          await tester.pumpAndSettle();
          final saved = await books.getById('demo-1');
          expect(saved?.draft.audio?.tracks.map((track) => track.title), [
            'Không-gia-đình-02',
            'Mở đầu',
            'Không-gia-đình-03',
            'Không-gia-đình-04',
            'Không-gia-đình-05',
          ]);
          expect(saved?.draft.genreIds, ['world-lit']);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}

class _DemoDevices implements DevicesRepository {
  (String, String, Object)? savedSetting;

  @override
  Future<Map<String, dynamic>> updateSetting(
    String id,
    String key,
    Object value,
  ) async {
    savedSetting = (id, key, value);
    return {...DevicesRepository.defaults, key: value};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DemoUserRepository implements UserRepository {
  @override
  Stream<AppUser?> watch(String uid) =>
      Stream.value(uid == profile.uid ? profile : null);

  @override
  Stream<List<AppUser>> watchUsers() => Stream.value([
    profile,
    const AppUser(
      uid: 'library-aggregate-fixture',
      displayName: 'Readora fixture',
      email: 'summary@example.test',
      role: UserRole.user,
      status: UserStatus.active,
      stats: UserStats(totalBooks: 85),
      settings: UserSettings(),
    ),
  ]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DemoMqtt implements MqttService {
  @override
  Future<void> connect() async {}

  @override
  Stream<Map<String, bool>> watchAllOnline() => Stream.value({device.id: true});

  (String, LightMode, int?)? command;
  (String, int)? config;
  final sessionCommands = <String>[];

  @override
  Future<void> pushConfig(String id, Map<String, dynamic> settings) async {
    config = (id, settings['readingBrightness'] as int);
  }

  @override
  Future<void> publishSession(
    String id, {
    required String state,
    String? sessionId,
    String? bookTitle,
  }) async {
    sessionCommands.add(state);
  }

  @override
  Future<void> setLight(String id, LightMode mode, {int? brightness}) async {
    command = (id, mode, brightness);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _DemoFile extends PlatformFile {
  _DemoFile(this.name);
  @override
  final String name;
  @override
  int lengthSync() => 8 * 1024 * 1024;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DemoImporter extends LocalAudioImporter {
  _DemoImporter({required this.shortList});
  final bool shortList;
  final finish = Completer<void>();
  @override
  Future<int> duration(PlatformFile file) async => 492;
  @override
  Future<List<PlatformFile>> pick() async => [
    for (var index = 1; index <= (shortList ? 2 : 5); index++)
      _DemoFile('Không-gia-đình-0$index.mp3'),
  ];
  @override
  Future<AudioBookData> copy(
    List<PlatformFile> files,
    List<String> names, {
    void Function(int completed, int total)? onProgress,
  }) async {
    onProgress?.call(1, files.length);
    await finish.future;
    onProgress?.call(files.length, files.length);
    return AudioBookData(
      source: 'local',
      localDeviceId: 'fixture',
      tracks: names
          .map((title) => AudioTrack(title: title, durationSec: 60))
          .toList(),
    );
  }
}
