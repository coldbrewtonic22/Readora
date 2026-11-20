enum SessionKind { read, listen }

enum SessionTrigger { nfc, manual, player }

enum PauseReason { manual, away }

class SessionPause {
  const SessionPause(this.start, this.end, this.reason);
  final DateTime start;
  final DateTime? end;
  final PauseReason reason;
}

class ReadingSession {
  const ReadingSession({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.startedAt,
    required this.localDate,
    required this.trigger,
    required this.kind,
    required this.pauses,
    this.activeSec = 0,
    this.startPage,
    this.endPage,
    this.endedAt,
    this.tagId,
    this.deviceId,
    this.startTrack,
    this.endTrack,
    this.lastHeartbeatAt,
    this.bookTotalsApplied = false,
  });

  final String id, bookId, bookTitle, localDate;
  final String? tagId, deviceId;
  final SessionKind kind;
  final SessionTrigger trigger;
  final int activeSec;
  final int? startPage, endPage, startTrack, endTrack;
  final DateTime startedAt;
  final DateTime? endedAt, lastHeartbeatAt;
  final bool bookTotalsApplied;
  final List<SessionPause> pauses;

  bool get isPaused => pauses.lastOrNull?.end == null && pauses.isNotEmpty;
  bool get isActive => endedAt == null;

  int elapsedAt(DateTime now) =>
      endedAt == null ? computeActiveSec(startedAt, now, pauses) : activeSec;
}

int computeActiveSec(
  DateTime startedAt,
  DateTime endedAt,
  List<SessionPause> pauses,
) {
  final elapsed = endedAt.difference(startedAt).inSeconds;
  if (elapsed <= 0) return 0;
  final paused = pauses.fold<int>(0, (sum, pause) {
    final start = pause.start.isBefore(startedAt) ? startedAt : pause.start;
    final end = pause.end == null || pause.end!.isAfter(endedAt)
        ? endedAt
        : pause.end!;
    return sum + end.difference(start).inSeconds.clamp(0, elapsed);
  });
  return (elapsed - paused).clamp(0, elapsed);
}
