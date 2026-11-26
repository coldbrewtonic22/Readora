import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/audio/application/audio_controller.dart';
import 'package:readora/features/audio/data/audio_repository.dart';
import 'package:readora/features/audio/domain/audio_book_data.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _book = Book(
  'book',
  BookDraft(
    title: 'Đêm trắng',
    authors: ['Dostoyevsky'],
    source: BookSource.librivox,
    format: BookFormat.audio,
    audio: AudioBookData(
      source: 'librivox',
      tracks: [
        AudioTrack(title: 'First', url: 'https://example.test/first.mp3'),
        AudioTrack(title: 'Second', url: 'https://example.test/second.mp3'),
      ],
    ),
  ),
  BookStatus.reading,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('The bundled catalog loads seven LibriVox recordings', () async {
    final scope = ProviderContainer();
    addTearDown(scope.dispose);
    final draftBooks = await scope.read(librivoxProvider).suggestions();
    expect(draftBooks.map((book) => book.audio?.librivoxId), [
      '722',
      '755',
      '743',
      '3142',
      '4419',
      '911',
      '3581',
    ]);
    for (final book in draftBooks) {
      expect(book.authors, isNotEmpty);
      expect(book.audio?.tracks, isNotEmpty);
      expect(
        book.audio!.tracks.map((track) => Uri.parse(track.url!)),
        everyElement(
          isA<Uri>().having((url) => (url.scheme, url.host), 'stream origin', (
            'https',
            'archive.org',
          )),
        ),
      );
    }
  });

  test(
    'LibriVox falls back to surname and keeps the requested author',
    () async {
      final queries = <String?>[];
      final client = LibrivoxClient(
        MockClient((request) async {
          final query = request.url.queryParameters['author'];
          queries.add(query);
          if (query == 'Jane Austen') {
            return http.Response('{}', 404);
          }
          return http.Response('''
          {"books":[
            {"id":"1","title":"Emma","authors":[{"first_name":"Jane","last_name":"Austen"}],"sections":[{"listen_url":"https://example.test/1.mp3"}]},
            {"id":"2","title":"Other edition","authors":[{"first_name":"Henry","last_name":"Austen"}],"sections":[{"listen_url":"https://example.test/2.mp3"}]}
          ]}
        ''', 200);
        }),
      );
      final books = await client.search('Jane Austen', author: true);
      expect(queries, ['Jane Austen', 'Austen']);
      expect(books.single.title, 'Emma');
    },
  );

  test('LibriVox retries a missing exact title as a prefix', () async {
    final searches = <String?>[];
    final client = LibrivoxClient(
      MockClient((request) async {
        final title = request.url.queryParameters['title'];
        searches.add(title);
        if (title == 'War and Peace') {
          return http.Response(
            '{"error":"Audiobooks could not be found"}',
            404,
          );
        }
        return http.Response('''
        {"books":[{"id":"5","title":"War and Peace, Book 01: 1805","sections":[
          {"listen_url":"https://example.test/1.mp3"}]}]}
      ''', 200);
      }),
    );
    final books = await client.search('War and Peace');
    expect(searches, ['War and Peace', '^War and Peace']);
    expect(books.single.title, 'War and Peace, Book 01: 1805');
  });
  test(
    'LibriVox orders section maps by chapter and upgrades the URLs',
    () async {
      final client = LibrivoxClient(
        MockClient((_) async {
          return http.Response(
            jsonEncode({
              'books': [
                {
                  'id': 7,
                  'title': 'Library title',
                  'num_sections': 0,
                  'sections': {
                    'second': {
                      'section_number': '2',
                      'title': 'Second',
                      'listen_url': 'http://example.test/2.mp3',
                      'playtime': '1:02',
                    },
                    'first': {
                      'section_number': 1,
                      'title': 'First',
                      'listen_url': 'https://example.test/1.mp3',
                      'playtime': 53,
                    },
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final result = (await client.search('title')).single.draftTracks;
      expect(result.map((track) => track.title), ['First', 'Second']);
      expect(result.map((track) => track.durationSec), [53, 62]);
      expect(result.last.url, 'https://example.test/2.mp3');
    },
  );

  test('LibriVox loads RSS when a section URL is missing', () async {
    final calls = <Uri>[];
    final client = LibrivoxClient(
      MockClient((request) async {
        calls.add(request.url);
        if (calls.length == 1) {
          return http.Response(
            jsonEncode({
              'books': [
                {
                  'id': 7,
                  'title': 'Missing section',
                  'url_rss': 'http://librivox.org/some/feed',
                  'sections': [
                    {
                      'title': 'First',
                      'listen_url': 'https://example.test/1.mp3',
                    },
                    {'title': 'Second', 'listen_url': ''},
                  ],
                },
              ],
            }),
            200,
          );
        }
        return http.Response('<rss/>', 200);
      }),
      parseRss: (xml) async {
        expect(xml, '<rss/>');
        return [
          {
            'url': 'http://example.test/1.mp3',
            'title': 'First',
            'duration': '00:01:01',
          },
          {
            'url': 'https://example.test/2.mp3',
            'title': 'Second',
            'duration': '65',
          },
        ];
      },
    );
    final result = (await client.search('title')).single.draftTracks;
    expect(calls.last.toString(), 'https://librivox.org/some/feed');
    expect(result.map((track) => track.durationSec), [61, 65]);
    expect(result.map((track) => track.title), ['First', 'Second']);
  });

  test(
    'Cached position is isolated by user and compared with Firestore',
    () async {
      final time = DateTime.utc(2026, 11, 19, 16);
      final cache = AudioPositionCache(_MemoryPrefs());
      final point = AudioPosition(1, const Duration(seconds: 481), 1.25, time);
      await cache.save('userA', 'my book', point);
      expect(await cache.load('userB', 'my book'), isNull);
      final restored = (await cache.load('userA', 'my book'))!;
      expect(restored.track, 1);
      expect(restored.position.inSeconds, 481);
      expect(restored.speed, 1.25);
      expect(
        restored.isNewerThan(
          const AudioBookData(source: 'librivox', tracks: []),
        ),
        isTrue,
      );
      expect(
        restored.isNewerThan(
          AudioBookData(
            source: 'librivox',
            tracks: [],
            lastPlayedAt: time.add(const Duration(seconds: 1)),
          ),
        ),
        isFalse,
      );
    },
  );

  testWidgets('A new audiobook requires a playlist before loading audio', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.scope.dispose);
    final missing = Book(
      'empty',
      const BookDraft(title: 'Empty', format: BookFormat.audio),
      BookStatus.reading,
    );
    await expectLater(
      harness.controller.open(missing),
      throwsA(
        isA<AppException>().having(
          (error) => error.message,
          'message',
          AppStrings.audioNoContent,
        ),
      ),
    );
    expect(harness.player.audioSources, isEmpty);
    await harness.controller.open(_book);
    await harness.controller.toggle();
    expect(harness.player.playing, isTrue);
  });

  testWidgets(
    'Switching chapters avoids stale position writes and handles failed seeks',
    (tester) async {
      final harness = _Harness();
      addTearDown(harness.scope.dispose);
      final controller = harness.controller;
      final player = harness.player;
      await controller.open(_book);
      player.position = const Duration(seconds: 21);
      await controller.flushPosition();

      await controller.selectTrack(-1);
      await controller.selectTrack(2);
      expect(player.seeks, isEmpty);

      player.onSeek = () => throw StateError('Native seek failed');
      await expectLater(
        controller.selectTrack(1),
        throwsA(isA<AppException>()),
      );
      expect((await harness.cache.load('reader', _book.id))?.track, 0);

      player.onSeek = () async {
        player.currentIndex = -1;
        player.processingState = ProcessingState.buffering;
        await controller.flushPosition();
        final saved = await harness.cache.load('reader', _book.id);
        expect(saved?.track, 0);
        expect(saved?.position.inSeconds, 21);
        player.processingState = ProcessingState.ready;
      };
      await controller.selectTrack(1);
      await controller.flushPosition();
      final saved = await harness.cache.load('reader', _book.id);
      expect(saved?.track, 1);
      expect(saved?.position, Duration.zero);
    },
  );

  testWidgets('Relative seeks preserve precision and combine rapid taps', (
    tester,
  ) async {
    final harness = _Harness();
    addTearDown(harness.scope.dispose);
    await harness.controller.open(_book);
    harness.player.position = const Duration(milliseconds: 12250);
    final rewind = harness.controller.seekBy(-10);
    await tester.pump(const Duration(milliseconds: 120));
    await rewind;
    expect(harness.player.position, const Duration(milliseconds: 2250));

    final rapid = [
      harness.controller.seekBy(-10),
      harness.controller.seekBy(-10),
    ];
    await tester.pump(const Duration(milliseconds: 120));
    await Future.wait(rapid);
    expect(harness.player.seeks, [
      const Duration(milliseconds: 2250),
      Duration.zero,
    ]);

    harness.player.position = const Duration(seconds: 179);
    final advance = harness.controller.seekBy(30);
    await tester.pump(const Duration(milliseconds: 120));
    await advance;
    expect(harness.player.position, harness.player.duration);
  });

  testWidgets('Preview playback works without a Firebase listening session', (
    tester,
  ) async {
    final player = _Player();
    final cache = AudioPositionCache(_MemoryPrefs());
    final scope = ProviderContainer(
      overrides: [
        activeAccountIdProvider.overrideWithValue(''),
        audioPlayerFactoryProvider.overrideWithValue(() => player),
        audioPositionCacheProvider.overrideWithValue(cache),
      ],
    );
    try {
      final controller = scope.read(audioControllerProvider);
      await controller.open(_book);
      await controller.toggle();
      expect(player.playing, isTrue);

      player.position = const Duration(seconds: 12);
      await tester.pump(const Duration(seconds: 5));
      expect((await cache.load('', _book.id))?.position.inSeconds, 12);

      await controller.toggle();
      expect(player.playing, isFalse);
    } finally {
      scope.dispose();
      await tester.pump();
    }
  });

  testWidgets('Listening checks pause limit and restarts a new session', (
    tester,
  ) async {
    final harness = _Harness();
    try {
      final controller = harness.controller;
      await harness.cache.save(
        'reader',
        _book.id,
        AudioPosition(1, const Duration(seconds: 58), 1.25, harness.now),
      );
      await controller.open(_book);
      expect(harness.player.currentIndex, 1);
      expect(harness.player.position.inSeconds, 58);
      expect(harness.player.speed, 1.25);
      await controller.toggle();
      harness.now = harness.now.add(const Duration(seconds: 100));
      harness.player.position = const Duration(seconds: 158);
      await tester.pump(const Duration(seconds: 5));
      expect(
        (await harness.cache.load('reader', _book.id))?.position.inSeconds,
        158,
      );
      await controller.toggle();
      final pausedAt = harness.now;
      expect(harness.repository.pauses, [pausedAt]);
      harness.now = harness.now.add(const Duration(minutes: 14));
      await tester.pump(const Duration(minutes: 14));
      await controller.toggle();
      expect(harness.repository.resumes, [harness.now]);
      expect(harness.repository.ends, isEmpty);
      await controller.toggle();
      final secondPause = harness.now;
      harness.now = harness.now.add(const Duration(minutes: 15));
      await tester.pump(const Duration(minutes: 15));
      expect(harness.repository.ends, [('listen-1', secondPause)]);
      await controller.toggle();
      expect(harness.repository.started, 2);
    } finally {
      harness.scope.dispose();
      await tester.pump();
    }
  });

  testWidgets(
    'Last chapter finishes listening and signals the completion prompt once',
    (tester) async {
      final harness = _Harness();
      try {
        await harness.controller.open(_book);
        await harness.controller.toggle();
        harness.now = harness.now.add(const Duration(minutes: 2));
        harness.player.finish();
        await tester.pump();
        expect(harness.repository.ends, [('listen-1', harness.now)]);
        expect(harness.scope.read(finishedAudioBookProvider)?.id, _book.id);
        expect(harness.player.playing, isFalse);
        harness.player.finish();
        await tester.pump();
        expect(harness.repository.ends, hasLength(1));
      } finally {
        harness.scope.dispose();
        await tester.pump();
      }
    },
  );

  testWidgets(
    'Recovery uses the last confirmed heartbeat for a stale listening session',
    (tester) async {
      final harness = _Harness();
      try {
        final heartbeat = harness.now.subtract(const Duration(minutes: 16));
        final stale = ReadingSession(
          id: 'old',
          bookId: _book.id,
          bookTitle: _book.title,
          startedAt: heartbeat.subtract(const Duration(minutes: 2)),
          lastHeartbeatAt: heartbeat,
          localDate: '2026-11-19',
          trigger: SessionTrigger.player,
          kind: SessionKind.listen,
          pauses: const [],
        );
        await harness.controller.recover(stale);
        expect(harness.repository.ends, [('old', heartbeat)]);
      } finally {
        harness.scope.dispose();
        await tester.pump();
      }
    },
  );
}

extension on BookDraft {
  List<AudioTrack> get draftTracks => audio!.tracks;
}

class _MemoryPrefs implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Harness {
  _Harness() {
    scope = ProviderContainer(
      overrides: [
        activeAccountIdProvider.overrideWithValue('reader'),
        activeSessionProvider.overrideWith((_) => Stream.value(null)),
        audioPlayerFactoryProvider.overrideWithValue(() => player),
        audioPositionCacheProvider.overrideWithValue(cache),
        audioProgressRepositoryProvider.overrideWithValue(_Progress()),
        sessionsRepositoryProvider.overrideWithValue(repository),
        readingClockProvider.overrideWithValue(() => now),
      ],
    );
  }
  DateTime now = DateTime.utc(2026, 11, 19, 15);
  final player = _Player();
  final cache = AudioPositionCache(_MemoryPrefs());
  final repository = _Repository();
  late final ProviderContainer scope;
  AudioController get controller => scope.read(audioControllerProvider);
}

class _Progress implements AudioProgressRepository {
  @override
  Future<void> save(
    String bookId,
    int track,
    Duration position,
    double speed,
  ) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Player implements AudioPlayer {
  final _playing = StreamController<bool>.broadcast();
  final _processing = StreamController<ProcessingState>.broadcast();
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<ProcessingState> get processingStateStream => _processing.stream;
  @override
  Stream<PositionDiscontinuity> get positionDiscontinuityStream =>
      const Stream.empty();
  @override
  bool playing = false;
  @override
  ProcessingState processingState = ProcessingState.ready;
  @override
  List<AudioSource> audioSources = [];
  @override
  int? currentIndex;
  @override
  Duration position = Duration.zero;
  @override
  Duration get duration => const Duration(minutes: 3);
  final seeks = <Duration>[];
  Future<void> Function()? onSeek;

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    await onSeek?.call();
    currentIndex = index ?? currentIndex;
    if (position != null) {
      this.position = position;
      seeks.add(position);
    }
  }

  @override
  double speed = 1;
  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> sources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    audioSources = sources;
    currentIndex = initialIndex;
    position = initialPosition ?? Duration.zero;
    return const Duration(minutes: 3);
  }

  @override
  Future<void> setSpeed(double value) async => speed = value;
  @override
  Future<void> play() async {
    playing = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    playing = false;
    _playing.add(false);
  }

  void finish() {
    processingState = ProcessingState.completed;
    _processing.add(processingState);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _processing.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Repository implements SessionsRepository {
  int started = 0;
  final pauses = <DateTime?>[];
  final resumes = <DateTime?>[];
  final ends = <(String, DateTime?)>[];

  @override
  Future<ReadingSession> startListen({
    required Book book,
    required int track,
    required int positionSec,
  }) async => ReadingSession(
    id: 'listen-${++started}',
    bookId: book.id,
    bookTitle: book.title,
    startedAt: DateTime.utc(2026, 11, 19, 15),
    localDate: '2026-11-19',
    trigger: SessionTrigger.player,
    kind: SessionKind.listen,
    pauses: const [],
  );
  @override
  Future<void> pause(
    String sessionId,
    PauseReason reason, {
    DateTime? at,
  }) async => pauses.add(at);
  @override
  Future<void> resume(String sessionId, {DateTime? at}) async =>
      resumes.add(at);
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
    ends.add((sessionId, at));
    return null;
  }

  @override
  Future<void> heartbeat(String sessionId) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
