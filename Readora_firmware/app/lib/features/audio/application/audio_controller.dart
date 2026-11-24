import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/domain/book.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';
import '../data/audio_repository.dart';

final audioPlayerFactoryProvider = Provider<AudioPlayer Function()>(
  (_) => AudioPlayer.new,
);

final openedAudioBookProvider = NotifierProvider<OpenedAudioBook, Book?>(
  OpenedAudioBook.new,
);

class OpenedAudioBook extends Notifier<Book?> {
  @override
  Book? build() {
    ref.watch(activeAccountIdProvider);
    return null;
  }

  void set(Book? book) => state = book;
}

final finishedAudioBookProvider = NotifierProvider<OpenedAudioBook, Book?>(
  OpenedAudioBook.new,
);

final _audioDisposalProvider = Provider((_) => _AudioDisposal());

class _AudioDisposal {
  Future<void> done = Future.value();
}

final audioControllerProvider = Provider<AudioController>((ref) {
  final disposal = ref.read(_audioDisposalProvider);
  final previous = disposal.done;
  final value = AudioController(
    ref,
    ref.read(audioPlayerFactoryProvider)(),
    previous,
  );
  ref.onDispose(() {
    disposal.done = Future.wait([previous, value.dispose()]).then<void>((_) {});
  });
  return value;
});

class AudioController {
  AudioController(this._ref, this.player, this._previousDisposal)
    : _owner = _ref.read(activeAccountIdProvider),
      _clock = _ref.read(readingClockProvider) {
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(
          _background(() async {
            final id = _sessionId;
            final cutoff = _finishedAt;
            if (_canUsePlayer && id != null && cutoff != null) {
              await _endSession(id, at: cutoff);
              return;
            }
            final at = _pausedAt;
            if (_canUsePlayer &&
                id != null &&
                at != null &&
                !player.playing &&
                _clock().difference(at) >= pauseLimit) {
              await _endSession(id, at: at);
            }
          }),
        );
      },
      onDetach: () => unawaited(_persist(sync: true)),
    );
    _advance = player.positionDiscontinuityStream.listen((event) {
      if (!_canUsePlayer || _changingTimeline || _validTrack == null) return;
      if (event.reason == PositionDiscontinuityReason.autoAdvance) {
        if (_isValidIndex(event.previousEvent.currentIndex)) {
          final index = event.previousEvent.currentIndex!;
          _completed.add(index);
        }
        if (_sleepMinutes == -1) unawaited(_sleepNow());
      }
      final next = event.event.currentIndex;
      if (next != null && next != event.previousEvent.currentIndex) {
        _saveTrackChange(next);
      }
    });
    _playing = player.playingStream.listen((playing) {
      unawaited(
        _background(() async {
          if (!_canUsePlayer || book == null || player.playing != playing) {
            return;
          }
          if (playing) {
            if (_sessionId == null || _pausedAt != null) {
              try {
                await _beginListening(book!);
              } on Exception {
                await player.pause();
              }
            }
          } else if (_sessionId != null && _pausedAt == null) {
            await _recordPause();
          }
        }),
      );
    });
    _processing = player.processingStateStream.listen((state) {
      if (!_canUsePlayer || _changingTimeline) return;
      if (state == ProcessingState.ready && _trackToSave != null) {
        unawaited(_persist(sync: true, expectedTrack: _trackToSave));
      } else if (state == ProcessingState.completed) {
        if (_validTrack case final index?) {
          _completed.add(index);
          unawaited(_background(_finishBook));
        }
      }
    });
  }
  final Ref _ref;
  final AudioPlayer player;
  final Future<void> _previousDisposal;
  final String? _owner;
  final DateTime Function() _clock;
  Future<void> _pending = Future.value();
  Future<void> _localWrite = Future.value();
  bool _disposed = false;
  bool _changingTimeline = false;
  int? _trackToSave;
  Timer? _seekTimer;
  Completer<void>? _relativeSeek;
  int _seekSeconds = 0;

  bool get _canUsePlayer =>
      !_disposed &&
      _ref.mounted &&
      _owner != null &&
      _ref.read(activeAccountIdProvider) == _owner;

  bool _isValidIndex(int? index) =>
      index != null &&
      index >= 0 &&
      index < (book?.draft.audio?.tracks.length ?? 0);

  int? get _validTrack {
    final index = player.currentIndex;
    return _isValidIndex(index) ? index : null;
  }

  void _requireAccess() {
    if (!_canUsePlayer) throw const AppException(AppStrings.audioUnavailable);
  }

  Book? book;
  String? _sessionId;
  Timer? _progress, _sleep, _fadeStart, _fadeSteps, _pauseLimit;
  static const pauseLimit = Duration(minutes: 15);
  DateTime? _pausedAt, _finishedAt, _sleepUntil;
  bool _finished = false;
  late final StreamSubscription<bool> _playing;
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<PositionDiscontinuity> _advance;
  late final StreamSubscription<ProcessingState> _processing;
  StreamSubscription<Duration>? _chapterPosition;
  final _completed = <int>{};
  double? _volumeBeforeFade;
  int _sleepMinutes = 0;
  bool _sleepEnding = false;

  int get sleepMinutes => _sleepMinutes;

  Duration? get sleepRemaining {
    if (_sleepMinutes == -1) {
      return (player.duration ?? player.position) - player.position;
    }
    return _sleepUntil?.difference(_clock());
  }

  bool completed(int index) => _completed.contains(index);

  Future<void> _serialize(Future<void> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<void> _background(Future<void> Function() action) async {
    try {
      await _serialize(action);
    } on Exception catch (error) {
      debugPrint('Could not update audio state: ${error.runtimeType}');
    }
  }

  Future<void> open(Book target) {
    _cancelRelativeSeek();
    return _serialize(() => _open(target));
  }

  Future<void> _open(Book target) async {
    await _previousDisposal;
    _requireAccess();
    final data = target.draft.audio;
    if (data == null || data.tracks.isEmpty) {
      throw const AppException(AppStrings.audioNoContent);
    }
    if (book?.id == target.id && player.audioSources.isNotEmpty) return;
    final cover = Uri.tryParse(target.draft.coverUrl ?? '');
    final root = data.source == 'local'
        ? await getApplicationDocumentsDirectory()
        : null;
    if (data.source == 'local' &&
        data.localDeviceId != await LocalAudioImporter().deviceId()) {
      throw const AppException(AppStrings.audioFileMissing);
    }
    final sources = <AudioSource>[];
    for (final (index, track) in data.tracks.indexed) {
      final remote = Uri.tryParse(track.url ?? '');
      final local = track.fileName;
      final uri = data.source == 'local'
          ? (local != null &&
                    !local.contains('..') &&
                    !local.startsWith('/') &&
                    !local.contains('\\')
                ? Uri.file('${root!.path}/audio/$local')
                : null)
          : (remote?.scheme == 'https' && remote?.hasAuthority == true
                ? remote
                : null);
      if (uri == null || (uri.isScheme('file') && !await _playableFile(uri))) {
        throw const AppException(AppStrings.audioFileMissing);
      }
      sources.add(
        AudioSource.uri(
          uri,
          tag: MediaItem(
            id: '${target.id}:$index',
            title: track.title,
            album: target.title,
            artist: target.authors.isEmpty ? null : target.authors.join(', '),
            duration: track.durationSec > 0
                ? Duration(seconds: track.durationSec)
                : null,
            artUri: cover?.scheme == 'https' && cover?.hasAuthority == true
                ? cover
                : null,
          ),
        ),
      );
    }
    _requireAccess();
    await _stop();
    _requireAccess();
    AudioPosition? local;
    try {
      local = await _ref
          .read(audioPositionCacheProvider)
          .load(_owner!, target.id);
    } on Exception {
      // The position stored in the library remains available.
    }
    _requireAccess();
    if (local != null && !local.isNewerThan(data)) local = null;
    final index = (local?.track ?? data.currentTrack).clamp(
      0,
      sources.length - 1,
    );
    final last = local?.position ?? Duration(seconds: data.positionSec);
    _completed.clear();
    await _changeTimeline(() async {
      await player.setAudioSources(
        sources,
        initialIndex: index,
        initialPosition: last.isNegative ? Duration.zero : last,
      );
    });
    _requireAccess();
    await player.setSpeed(
      (local?.speed ?? data.playbackSpeed).clamp(0.75, 2.0),
    );
    _requireAccess();
    book = target;
    _finished = false;
    _finishedAt = null;
    _ref.read(openedAudioBookProvider.notifier).set(target);
    _progress?.cancel();
    _progress = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_canUsePlayer || !player.playing || _finished) return;
      final sync = timer.tick % 12 == 0;
      unawaited(_persist(sync: sync));
      if (sync) {
        unawaited(
          _background(() async {
            if (!_canUsePlayer || !player.playing || _finished) return;
            if (_sessionId case final session?) {
              await _ref.read(sessionsRepositoryProvider).heartbeat(session);
            } else if (book case final current?) {
              await _beginListening(current);
            }
          }),
        );
      }
    });
  }

  Future<bool> _playableFile(Uri uri) async {
    final file = File.fromUri(uri);
    return await file.exists() && await file.length() > 0;
  }

  Future<void> toggle() => _toggle();

  Future<void> playAfterReading(String sessionId) =>
      _toggle(finishedReadingId: sessionId);

  Future<void> _toggle({String? finishedReadingId}) => _serialize(() async {
    final target = book;
    if (!_canUsePlayer || target == null) return;
    if (_validTrack == null) {
      throw const AppException(AppStrings.audioUnavailable);
    }
    if (player.playing && !_finished) {
      await player.pause();
      await _recordPause();
      return;
    }
    if (_finished) {
      await player.pause();
      if (_sessionId case final id?) await _endSession(id, at: _finishedAt);
      final index = _validTrack;
      if (index == null) throw const AppException(AppStrings.audioUnavailable);
      await _seek(Duration.zero, index);
      _finished = false;
      _finishedAt = null;
    }
    await _beginListening(target, finishedReadingId: finishedReadingId);
    _requireAccess();
    unawaited(
      player.play().catchError((Object _) {
        return _background(_recordPause);
      }),
    );
    unawaited(_requestNotificationPermission());
  });

  Future<void> _requestNotificationPermission() async {
    const notifications = MethodChannel('readora/notifications');
    try {
      await notifications.invokeMethod<void>('requestPermission');
    } on MissingPluginException {
      // The permission channel is Android-only.
    } on PlatformException catch (error) {
      debugPrint('Could not request notification permission: ${error.code}');
    }
  }

  Future<void> _beginListening(Book target, {String? finishedReadingId}) async {
    _requireAccess();
    // An empty owner is a preview reader with local playback only.
    if (_owner!.isEmpty) return;
    final repo = _ref.read(sessionsRepositoryProvider);
    final current = _ref.read(activeSessionProvider).value;
    final active = current?.id == finishedReadingId && finishedReadingId != null
        ? null
        : current;
    if (active?.kind == SessionKind.read) {
      throw const AppException(AppStrings.sessionAlreadyActive);
    }
    if (_sessionId == null &&
        active?.id != _closedSessionId &&
        active != null) {
      if (active.bookId != target.id) {
        await _endSession(
          active.id,
          at: expiredListeningAt(active, _clock()),
          usePosition: false,
        );
      } else {
        _sessionId = active.id;
        _pausedAt ??= active.isPaused ? active.pauses.last.start : null;
        final cutoff = expiredListeningAt(active, _clock());
        if (cutoff != null) {
          await _endSession(active.id, at: cutoff, usePosition: false);
        }
      }
    }
    final now = _clock();
    if (_sessionId != null &&
        _pausedAt != null &&
        now.difference(_pausedAt!) >= pauseLimit) {
      await _endSession(_sessionId!, at: _pausedAt);
    }
    _requireAccess();
    try {
      if (_sessionId case final id?) {
        if (_pausedAt != null) await repo.resume(id, at: now);
      } else {
        final index = _validTrack;
        if (index == null) {
          throw const AppException(AppStrings.audioUnavailable);
        }
        final created = await repo.startListen(
          book: target,
          track: index,
          positionSec: player.position.inSeconds,
        );
        _requireAccess();
        _sessionId = created.id;
      }
    } on FirebaseException catch (error) {
      if (target.draft.audio?.source != 'local' ||
          !['unavailable', 'deadline-exceeded'].contains(error.code)) {
        rethrow;
      }
    }
    _pausedAt = null;
    _pauseLimit?.cancel();
  }

  String? _closedSessionId;

  static DateTime? expiredListeningAt(ReadingSession session, DateTime now) {
    if (session.kind != SessionKind.listen) return null;
    final marker = session.isPaused
        ? session.pauses.last.start
        : session.lastHeartbeatAt;
    return marker != null && now.difference(marker) >= pauseLimit
        ? marker
        : null;
  }

  Future<void> recover(ReadingSession session) => _background(() async {
    if (!_canUsePlayer ||
        _sessionId == session.id ||
        _closedSessionId == session.id) {
      return;
    }
    if (expiredListeningAt(session, _clock()) case final cutoff?) {
      await _endSession(session.id, at: cutoff, usePosition: false);
    }
  });

  Future<void> _recordPause() async {
    if (!_canUsePlayer || _finished) return;
    unawaited(_persist(sync: true));
    final id = _sessionId;
    if (id == null || _pausedAt != null) return;
    final at = _clock();
    _pausedAt = at;
    _pauseLimit?.cancel();
    _pauseLimit = Timer(pauseLimit, () {
      unawaited(
        _background(() async {
          if (_canUsePlayer &&
              _sessionId == id &&
              _pausedAt == at &&
              !player.playing) {
            await _endSession(id, at: at);
          }
        }),
      );
    });
    await _ref
        .read(sessionsRepositoryProvider)
        .pause(id, PauseReason.manual, at: at);
  }

  Future<void> _endSession(
    String id, {
    DateTime? at,
    bool usePosition = true,
  }) async {
    _requireAccess();
    final point = usePosition ? _positionSnapshot() : null;
    await _ref
        .read(sessionsRepositoryProvider)
        .end(
          id,
          at: at,
          endTrack: point?.track,
          endPositionSec: point?.position.inSeconds,
          playbackSpeed: point?.speed,
        );
    _closedSessionId = id;
    if (_sessionId == id) {
      _sessionId = null;
      _pausedAt = null;
      _pauseLimit?.cancel();
    }
  }

  Future<void> _finishBook() async {
    final current = book;
    if (!_canUsePlayer ||
        current == null ||
        _finished ||
        player.processingState != ProcessingState.completed) {
      return;
    }
    _finished = true;
    _finishedAt = _clock();
    await player.pause();
    await _persist(sync: true);
    sleepAfter(null);
    try {
      if (_sessionId case final id?) await _endSession(id, at: _finishedAt);
    } finally {
      if (_canUsePlayer) {
        _ref.read(finishedAudioBookProvider.notifier).set(current);
      }
    }
  }

  Future<void> flushPosition() => _persist(sync: true);

  Future<void> selectTrack(int index) => seekTo(Duration.zero, index: index);

  Future<void> seekTo(Duration position, {int? index}) {
    _cancelRelativeSeek();
    final target = book;
    final track = index ?? _validTrack;
    return _serialize(() async {
      if (!_canUsePlayer || !identical(book, target) || track == null) return;
      await _seek(position, track);
    });
  }

  Future<void> _seek(Duration position, int index) async {
    if (!_isValidIndex(index) || index >= player.audioSources.length) return;
    final previous = _validTrack;
    final duration = previous == index
        ? player.duration
        : Duration(seconds: book!.draft.audio!.tracks[index].durationSec);
    final target = position.isNegative
        ? Duration.zero
        : duration != null && duration > Duration.zero && position > duration
        ? duration
        : position;
    await _changeTimeline(
      () => player.seek(target, index: previous == index ? null : index),
    );
    if (previous != index) _saveTrackChange(index);
  }

  Future<void> retry() => _serialize(() async {
    if (!_canUsePlayer || book == null) return;
    await _changeTimeline(() async {
      await player.load();
    });
  });

  Future<void> _changeTimeline(Future<void> Function() change) async {
    _changingTimeline = true;
    try {
      await change();
    } catch (error) {
      debugPrint('Audio timeline change failed: ${error.runtimeType}');
      throw const AppException(AppStrings.audioUnavailable);
    } finally {
      _changingTimeline = false;
    }
  }

  Future<void> seekBy(int seconds) {
    final target = book;
    final track = _validTrack;
    if (!_canUsePlayer || track == null) return Future.value();

    final result = _relativeSeek ??= Completer<void>();
    _seekSeconds += seconds;
    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 120), () {
      final offset = _seekSeconds;
      _relativeSeek = null;
      _seekSeconds = 0;
      unawaited(
        _serialize(() async {
          if (!_canUsePlayer ||
              !identical(book, target) ||
              _validTrack != track ||
              player.processingState != ProcessingState.ready) {
            return;
          }
          final duration = player.duration ?? Duration.zero;
          if (duration <= Duration.zero || offset == 0) return;
          await _seek(player.position + Duration(seconds: offset), track);
        }).then(result.complete, onError: result.completeError),
      );
    });
    return result.future;
  }

  void _cancelRelativeSeek() {
    _seekTimer?.cancel();
    _relativeSeek?.complete();
    _relativeSeek = null;
    _seekSeconds = 0;
  }

  Future<void> setSpeed(double speed) => _serialize(() async {
    if (!_canUsePlayer || book == null) return;
    await player.setSpeed(speed);
    await _persist(sync: true);
  });

  void _saveTrackChange(int index) {
    if (!_canUsePlayer || _validTrack != index) return;
    _trackToSave = index;
    unawaited(_persist(sync: true, expectedTrack: index));
  }

  AudioPosition? _positionSnapshot({int? expectedTrack}) {
    if (!_canUsePlayer || _changingTimeline) return null;
    final track = _validTrack;
    final state = player.processingState;
    if (track == null ||
        (expectedTrack != null && track != expectedTrack) ||
        (state != ProcessingState.ready &&
            state != ProcessingState.completed)) {
      return null;
    }
    return AudioPosition(track, player.position, player.speed, _clock());
  }

  Future<void> _persist({bool sync = false, int? expectedTrack}) async {
    final id = book?.id;
    final point = _positionSnapshot(expectedTrack: expectedTrack);
    if (id == null || point == null) return;
    if (sync && _trackToSave == point.track) _trackToSave = null;
    final cache = _ref.read(audioPositionCacheProvider);
    final write = _localWrite.then((_) => cache.save(_owner!, id, point));
    _localWrite = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    if (sync) unawaited(_sync(id, point));
    await _localWrite;
  }

  Future<void> _sync(String id, AudioPosition point) async {
    if (!_canUsePlayer || _owner!.isEmpty) return;
    try {
      await _ref
          .read(audioProgressRepositoryProvider)
          .save(id, point.track, point.position, point.speed);
    } on Exception {
      // The local copy remains available.
    }
  }

  void sleepAfter(Duration? duration, {bool chapter = false}) {
    if (!_canUsePlayer) return;
    _sleep?.cancel();
    _fadeStart?.cancel();
    _fadeSteps?.cancel();
    unawaited(_chapterPosition?.cancel());
    _chapterPosition = null;
    _restoreVolume();
    _sleepMinutes = chapter ? -1 : duration?.inMinutes ?? 0;
    _sleepUntil = duration == null ? null : _clock().add(duration);
    const fade = Duration(seconds: 5);
    if (duration != null) {
      _sleep = Timer(duration, () => unawaited(_sleepNow()));
      _fadeStart = Timer(
        duration > fade ? duration - fade : Duration.zero,
        _startFade,
      );
    }
    if (chapter) {
      _chapterPosition = player.positionStream.listen((position) {
        final duration = player.duration;
        if (!player.playing || duration == null) return;
        final remaining = duration - position;
        if (remaining > Duration.zero &&
            remaining.inMilliseconds <= fade.inMilliseconds * player.speed) {
          _startFade();
        } else {
          _fadeSteps?.cancel();
          _restoreVolume();
        }
      });
    }
  }

  void _startFade() {
    if (_volumeBeforeFade != null || !player.playing) return;
    final volume = player.volume;
    _volumeBeforeFade = volume;
    unawaited(_setVolume(volume * 0.8));
    _fadeSteps = Timer.periodic(const Duration(seconds: 1), (timer) {
      unawaited(_setVolume(volume * (4 - timer.tick) / 5));
      if (timer.tick == 4) timer.cancel();
    });
  }

  Future<void> _setVolume(double volume) async {
    try {
      await player.setVolume(volume);
    } on Exception {
      // An interrupted player may reject a volume change.
    }
  }

  void _restoreVolume() {
    if (_volumeBeforeFade case final volume?) unawaited(_setVolume(volume));
    _volumeBeforeFade = null;
  }

  Future<void> _sleepNow() async {
    if (!_canUsePlayer || _sleepEnding) return;
    _sleepEnding = true;
    try {
      if (player.playing) await toggle();
    } on Exception {
      // The player has already paused even when session sync fails.
    } finally {
      sleepAfter(null);
      _sleepEnding = false;
    }
  }

  Future<void> stop() {
    _cancelRelativeSeek();
    return _serialize(_stop);
  }

  Future<void> _stop() async {
    if (!_canUsePlayer || book == null) return;
    await player.pause();
    await _persist(sync: true);
    if (!_canUsePlayer) return;
    if (_sessionId case final id?) {
      await _endSession(id, at: _finishedAt ?? _pausedAt);
    }
    if (!_canUsePlayer) return;
    await player.stop();
    book = null;
    _trackToSave = null;
    _ref.read(openedAudioBookProvider.notifier).set(null);
    _progress?.cancel();
    sleepAfter(null);
  }

  Future<void> dispose() async {
    _disposed = true;
    _lifecycle.dispose();
    _cancelRelativeSeek();
    _sessionId = null;
    book = null;
    _progress?.cancel();
    _pauseLimit?.cancel();
    _sleep?.cancel();
    _fadeStart?.cancel();
    _fadeSteps?.cancel();
    try {
      await Future.wait([
        _playing.cancel(),
        _advance.cancel(),
        _processing.cancel(),
        if (_chapterPosition case final subscription?) subscription.cancel(),
        player.dispose(),
      ]);
    } on Exception catch (error) {
      debugPrint('Could not release the audio player: ${error.runtimeType}');
    }
  }
}
