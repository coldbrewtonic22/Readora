import 'package:flutter_test/flutter_test.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';

void main() {
  test('calendar heat boundaries match the mockup', () {
    expect([0, 1, 14, 15, 29, 30, 59, 60].map(checkinHeat), [
      0,
      1,
      1,
      2,
      2,
      3,
      3,
      4,
    ]);
  });
  test('streak continues from yesterday and extends after saving today', () {
    final today = DateTime(2026, 11, 11);
    final dates = {
      for (var day = 30; day <= 41; day++)
        '2026-${day <= 31 ? '10-$day' : '11-${(day - 31).toString().padLeft(2, '0')}'}',
    };
    expect(computeStreak(dates, today), (current: 12, longest: 12));
    expect(computeStreak({...dates, '2026-11-11'}, today), (
      current: 13,
      longest: 13,
    ));
  });
  test('live minutes are separate and weekly totals exclude other years', () {
    final today = DateTime(2026, 1, 2, 10);
    final active = ReadingSession(
      id: 's',
      bookId: 'b',
      bookTitle: 'B',
      startedAt: today.subtract(const Duration(minutes: 42)),
      localDate: '2026-01-02',
      trigger: SessionTrigger.manual,
      kind: SessionKind.read,
      pauses: [],
    );
    const records = [
      Checkin(
        date: '2025-12-31',
        autoReadSec: 500,
        autoListenSec: 0,
        manualMinutes: 0,
        manualPages: 0,
        qualified: true,
      ),
      Checkin(
        date: '2026-01-02',
        autoReadSec: 120,
        autoListenSec: 300,
        manualMinutes: 5,
        manualPages: 0,
        qualified: true,
      ),
    ];
    final point = readingTimePoints(
      records: records,
      today: today,
      year: 2026,
      weekly: true,
      activeSession: active,
    ).last;
    expect(
      (point.read, point.listen, point.manual, point.active),
      (120, 300, 300, 2520),
    );
    expect(
      readingTimePoints(
        records: records,
        today: today,
        year: 2025,
        weekly: true,
        activeSession: active,
      ).last.active,
      0,
    );
  });
}
