import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../audio/application/audio_controller.dart';
import '../../books/domain/book.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';

final ebookSessionFactoryProvider = Provider<EbookSession Function(Book)>((
  ref,
) {
  return (book) {
    final enabled = ref.read(firebaseEnabledProvider);
    return EbookSession(
      book,
      repository: enabled ? ref.read(sessionsRepositoryProvider) : null,
      activeSession: () => ref.read(activeSessionProvider.future),
      stopAudio: () => ref.read(audioControllerProvider).stop(),
    );
  };
});

class EbookSession {
  EbookSession(
    this.book, {
    required this.repository,
    required this.activeSession,
    required this.stopAudio,
  });

  final Book book;
  final SessionsRepository? repository;
  final Future<ReadingSession?> Function() activeSession;
  final Future<void> Function() stopAudio;
  ReadingSession? _session;
  Timer? _heartbeat;
  Future<void> _operation = Future.value();

  Future<void> _queue(Future<void> Function() work) {
    final next = _operation.then((_) => work());
    _operation = next.catchError((Object _) {});
    return next;
  }

  Future<void> begin(SessionKind kind, int section, int paragraph) =>
      _queue(() async {
        final repo = repository;
        if (repo == null || _session?.kind == kind) return;
        if (_session == null) {
          final current = await activeSession();
          if (current?.bookId == book.id && current?.kind == kind) {
            _session = current;
            if (current!.isPaused) await repo.resume(current.id);
            _startHeartbeat(repo);
            return;
          }
          if (current?.kind == SessionKind.read && current?.bookId != book.id) {
            throw const AppException(AppStrings.sessionAlreadyActive);
          }
          if (current?.kind == SessionKind.listen) {
            await stopAudio();
          }
          if (current != null) {
            await repo.end(current.id);
          }
        }
        await _finish(section, paragraph);
        _session = switch (kind) {
          SessionKind.read => await repo.startRead(
            book: book,
            startPage: book.currentPage,
            trigger: SessionTrigger.manual,
          ),
          SessionKind.listen => await repo.startListen(
            book: book,
            track: section,
            positionSec: 0,
          ),
        };
        _startHeartbeat(repo);
      });

  void _startHeartbeat(SessionsRepository repo) {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_session case final session?) {
        unawaited(repo.heartbeat(session.id).catchError((Object _) {}));
      }
    });
  }

  Future<void> pause() => _queue(() async {
    if (_session case final session?) {
      await repository?.pause(session.id, PauseReason.manual);
    }
  });

  Future<void> resume() => _queue(() async {
    if (_session case final session?) await repository?.resume(session.id);
  });

  Future<void> close(int section, int paragraph, {double? rate}) =>
      _queue(() => _finish(section, paragraph, rate: rate));

  Future<void> _finish(int section, int paragraph, {double? rate}) async {
    _heartbeat?.cancel();
    final session = _session;
    if (session == null) return;
    final reading = session.kind == SessionKind.read;
    await repository?.end(
      session.id,
      endPage: reading ? session.startPage : null,
      endTrack: reading ? null : section,
      endPositionSec: reading ? null : 0,
      playbackSpeed: reading ? null : rate,
    );
    _session = null;
  }
}
