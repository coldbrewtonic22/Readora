import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/strings/app_strings.dart';

import '../../books/domain/book.dart';
import '../../checkin/application/checkin_service.dart';
import '../../entries/data/entries_repository.dart';
import '../../sessions/data/sessions_repository.dart';
import '../../sessions/domain/reading_session.dart';

final progressDemoProvider = NotifierProvider<ProgressDemo, ProgressDemoData?>(
  ProgressDemo.new,
);

class ProgressDemo extends Notifier<ProgressDemoData?> {
  @override
  ProgressDemoData? build() =>
      kDebugMode && const bool.fromEnvironment('SEED_DEMO')
      ? ProgressDemoData.seed(ref.read(readingClockProvider)())
      : null;

  void seed() {
    if (kDebugMode) {
      state = ProgressDemoData.seed(ref.read(readingClockProvider)());
    }
  }

  void clear() => state = null;

  void checkin(String date, int minutes, int pages, String note) {
    final demo = state;
    if (demo == null ||
        minutes < 0 ||
        pages < 0 ||
        (minutes == 0 && pages == 0)) {
      throw const AppException(AppStrings.checkinInvalid);
    }
    final old = demo.checkins
        .where((record) => record.date == date)
        .firstOrNull;
    final minuteTotal = (old?.manualMinutes ?? 0) + minutes;
    final pageTotal = (old?.manualPages ?? 0) + pages;
    if (minuteTotal > 1440 || pageTotal > 100000) {
      throw const AppException(AppStrings.checkinInvalid);
    }
    state = ProgressDemoData(
      now: demo.now,
      books: demo.books,
      sessions: demo.sessions,
      entries: demo.entries,
      active: demo.active,
      checkins: [
        ...demo.checkins.where((record) => record.date != date),
        Checkin(
          date: date,
          autoReadSec: old?.autoReadSec ?? 0,
          autoListenSec: old?.autoListenSec ?? 0,
          manualMinutes: minuteTotal,
          manualPages: pageTotal,
          qualified: true,
          note: note.trim().isNotEmpty ? note.trim() : old?.note,
        ),
      ],
    );
  }
}

class ProgressDemoData {
  const ProgressDemoData({
    required this.now,
    required this.books,
    required this.sessions,
    required this.checkins,
    required this.entries,
    required this.active,
  });
  final DateTime now;
  final List<Book> books;
  final List<ReadingSession> sessions;
  final List<Checkin> checkins;
  final List<Entry> entries;
  final ReadingSession active;

  factory ProgressDemoData.seed(DateTime clock) {
    // Keep the demo timeline within a complete sample year if it is run early.
    final now = clock.month < 11
        ? DateTime(clock.year, 11, 11, 20, 15)
        : DateTime(clock.year, clock.month, clock.day, 20, 15);
    final year = now.year;
    DateTime relative(int shift) => DateTime(year, now.month, now.day + shift);
    final books = [
      for (final (index, seed) in _catalog.indexed)
        seed.book('seed-${index + 1}', year),
    ];
    final minutes = <DateTime, ({int read, int listen, int manual})>{};

    // The source table ends two days into its final week. Work backwards from
    // that point so the last seven days follow the demo date.
    const weeks = [
      (510, 0, 0, '4434434'),
      (170, 0, 0, '3023203'),
      (170, 0, 0, '2303032'),
      (170, 40, 0, '3203033'),
      (0, 210, 0, '3303333'),
      (0, 210, 0, '3333033'),
      (275, 220, 0, '4444343'),
      (275, 40, 0, '4333033'),
      (370, 30, 0, '3344343'),
      (415, 160, 0, '4440444'),
      (445, 188, 15, '4444344'),
    ];
    const lastSix = [
      (read: 52, listen: 25, manual: 0),
      (read: 40, listen: 0, manual: 0),
      (read: 75, listen: 30, manual: 0),
      (read: 60, listen: 0, manual: 15),
      (read: 38, listen: 0, manual: 0),
      (read: 65, listen: 22, manual: 0),
    ];
    for (final (index, value) in lastSix.indexed) {
      minutes[relative(index - 6)] = value;
    }
    const floors = [0, 5, 15, 30, 60];
    const ceilings = [0, 14, 29, 59, 1440];
    for (final (index, week) in weeks.indexed) {
      final days = List.generate(7, (day) => relative(-79 + index * 7 + day));
      final levels = week.$4.split('').map(int.parse).toList();
      final unknown = <int>[
        for (var day = 0; day < 7; day++)
          if (!minutes.containsKey(days[day])) day,
      ];
      var read = week.$1, listen = week.$2, manual = week.$3;
      for (final day in days) {
        if (minutes[day] case final preset?) {
          read -= preset.read;
          listen -= preset.listen;
          manual -= preset.manual;
        }
      }
      final amounts = {for (final day in unknown) day: floors[levels[day]]};
      var extra =
          read +
          listen +
          manual -
          amounts.values.fold(0, (total, value) => total + value);
      for (final day in unknown) {
        final step = extra
            .clamp(0, ceilings[levels[day]] - amounts[day]!)
            .toInt();
        amounts[day] = amounts[day]! + step;
        extra -= step;
      }
      for (final day in unknown) {
        final length = amounts[day]!;
        if (length == 0) continue;
        final listening = length.clamp(0, listen);
        final reading = (length - listening).clamp(0, read);
        final entered = length - listening - reading;
        listen -= listening;
        read -= reading;
        manual -= entered;
        minutes[days[day]] = (
          read: reading,
          listen: listening,
          manual: entered,
        );
      }
    }

    final firstRecent = relative(-79);
    final historic = [
      for (
        var date = DateTime(year);
        date.isBefore(firstRecent);
        date = DateTime(date.year, date.month, date.day + 7)
      )
        if (!date.isAfter(DateTime(year, 6, 28)) ||
            date.isAfter(DateTime(year, 7, 22)))
          date,
      for (var day = 1; day <= 21; day++) DateTime(year, 7, day),
    ]..sort();
    final historicReading =
        172 * 60 - minutes.values.fold(0, (total, day) => total + day.read);
    if (historic.isNotEmpty) {
      for (final (index, date) in historic.indexed) {
        final read =
            historicReading * (index + 1) ~/ historic.length -
            historicReading * index ~/ historic.length;
        minutes[date] = (read: read, listen: 0, manual: 0);
      }
    }

    final dates = minutes.keys.toList()..sort();
    final recentReading = dates
        .where((day) => !day.isBefore(relative(-29)))
        .fold(0, (total, date) => total + minutes[date]!.read);
    final recentPages = (recentReading * 38 / 60).round();
    final olderReading = 172 * 60 - recentReading;
    final records = <Checkin>[];
    final sessions = <ReadingSession>[];
    var previousMinutes = 0, recentMinutes = 0;
    void session(
      DateTime date,
      Book book,
      int mins,
      int pages, {
      int hour = 19,
      int minute = 0,
      bool manual = false,
    }) {
      if (mins == 0) return;
      final start = DateTime(date.year, date.month, date.day, hour, minute);
      final audio = book.format == BookFormat.audio;
      sessions.add(
        ReadingSession(
          id: 'seed-session-${sessions.length}',
          bookId: book.id,
          bookTitle: book.title,
          startedAt: start,
          endedAt: start.add(Duration(minutes: mins)),
          localDate: sessionLocalDate(date),
          trigger: audio
              ? SessionTrigger.player
              : manual
              ? SessionTrigger.manual
              : SessionTrigger.nfc,
          kind: audio ? SessionKind.listen : SessionKind.read,
          pauses: const [],
          activeSec: mins * 60,
          startPage: audio ? null : 0,
          endPage: audio ? null : pages,
        ),
      );
    }

    for (final date in dates) {
      final value = minutes[date]!;
      final recent = !date.isBefore(relative(-29));
      final pages = recent
          ? (recentReading == 0
                ? 0
                : recentPages * (recentMinutes + value.read) ~/ recentReading -
                      recentPages * recentMinutes ~/ recentReading)
          : (6535 - recentPages) *
                    (previousMinutes + value.read) ~/
                    olderReading -
                (6535 - recentPages) * previousMinutes ~/ olderReading;
      if (recent) {
        recentMinutes += value.read;
      } else {
        previousMinutes += value.read;
      }
      records.add(
        Checkin(
          date: sessionLocalDate(date),
          autoReadSec: value.read * 60,
          autoListenSec: value.listen * 60,
          manualMinutes: value.manual,
          manualPages: 0,
          qualified: value.read + value.listen >= 5 || value.manual > 0,
        ),
      );
      if (date == relative(-1)) {
        session(date, books[5], value.listen, 0, hour: 7, minute: 10);
        session(
          date,
          books[7],
          20,
          pages ~/ 3,
          hour: 12,
          minute: 30,
          manual: true,
        );
        session(date, books[12], 45, pages - pages ~/ 3, hour: 20, minute: 5);
      } else {
        session(date, books[12], value.read, pages);
        session(
          date,
          date.isBefore(relative(-22)) ? books[18] : books[5],
          value.listen,
          0,
          hour: 7,
        );
      }
    }
    Entry sample(String id, Book book, EntryDraft draft, DateTime date) =>
        Entry(
          id: id,
          draft: draft,
          bookTitle: book.title,
          bookAuthors: book.authors,
          bookFormat: book.format.name,
          createdAt: date,
          updatedAt: date,
          favorite: false,
          tags: const [],
        );
    Book named(String title) => books.firstWhere((book) => book.title == title);
    final karamazov = books[12];
    final whiteNights = named('Đêm trắng');
    final war = books[5];
    final twoLives = named('Hai số phận');
    final homeless = books.first;
    final wuthering = named('Đồi gió hú');
    final idiot = named('Chàng ngốc');
    final dystopia = named('1984');
    final crime = named('Tội ác và hình phạt');
    final yesterday = relative(-1);
    final sampleEntries = [
      sample(
        'seed-ocr',
        karamazov,
        EntryDraft(
          type: EntryType.quote,
          bookId: karamazov.id,
          page: 54,
          sessionId: 'seed-active',
          content: 'Trên hết, đừng tự dối lòng mình.',
          reflection: 'Câu ngắn nhất mà khó làm nhất.',
          source: EntrySource.ocr,
        ),
        now,
      ),
      sample(
        'seed-mid-note',
        karamazov,
        EntryDraft(
          type: EntryType.note,
          bookId: karamazov.id,
          page: 287,
          noteKind: NoteKind.during,
          content: 'Ivan nói như thể đang tự cãi với chính mình. Đọc lại đoạn này sau.',
          sessionId: sessions
              .where(
                (s) =>
                    s.bookId == karamazov.id &&
                    s.localDate == sessionLocalDate(yesterday),
              )
              .firstOrNull
              ?.id,
        ),
        DateTime(year, yesterday.month, yesterday.day, 20, 31),
      ),
      sample(
        'seed-audio-mark',
        war,
        EntryDraft(
          type: EntryType.quote,
          bookId: war.id,
          content: '',
          source: EntrySource.audio,
          audioRef: const EntryAudioRef(11, 'Book One: Chapter XII', 1122),
          sessionId: sessions
              .where(
                (s) =>
                    s.bookId == war.id &&
                    s.localDate == sessionLocalDate(yesterday),
              )
              .firstOrNull
              ?.id,
        ),
        DateTime(year, yesterday.month, yesterday.day, 7, 32),
      ),
      sample(
        'final_${twoLives.id}',
        twoLives,
        EntryDraft(
          type: EntryType.note,
          bookId: twoLives.id,
          noteKind: NoteKind.finalNote,
          content: 'Hai cuộc đời song song, kết thúc gọn gàng. 5 sao.',
        ),
        twoLives.finishedAt!,
      ),
      sample(
        'seed-white-nights',
        whiteNights,
        EntryDraft(
          type: EntryType.quote,
          bookId: whiteNights.id,
          page: 118,
          content: 'Trời ơi! Trọn một khoảnh khắc hạnh phúc! Chẳng lẽ thế còn chưa đủ cho cả một đời người sao?',
          reflection: 'Kết thúc buồn mà dịu dàng.',
        ),
        whiteNights.finishedAt!,
      ),
      sample(
        'final_${homeless.id}',
        homeless,
        EntryDraft(
          type: EntryType.note,
          bookId: homeless.id,
          page: 12,
          noteKind: NoteKind.finalNote,
          content: 'Cuốn sách tuổi thơ. Đọc lại vẫn khóc ở đoạn cụ Vitalis.',
        ),
        homeless.finishedAt!,
      ),
      sample(
        'seed-war-note',
        war,
        EntryDraft(
          type: EntryType.note,
          bookId: war.id,
          noteKind: NoteKind.during,
          source: EntrySource.audio,
          audioRef: const EntryAudioRef(2, 'Book One: Chapter III', 435),
          content: 'Buổi dạ tiệc nhà Anna Pavlovna giới thiệu gần hết nhân vật — nên ghi lại tên.',
        ),
        DateTime(year, 10, 26),
      ),
      sample(
        'seed-wuthering-quote',
        wuthering,
        EntryDraft(
          type: EntryType.quote,
          bookId: wuthering.id,
          source: EntrySource.audio,
          audioRef: const EntryAudioRef(8, 'Chapter IX', 872),
          content: 'Dù linh hồn chúng ta làm bằng gì, linh hồn anh ấy và của tôi là một.',
          reflection: 'Câu nổi tiếng nhất, nghe bằng giọng đọc lại thấm hơn.',
        ),
        DateTime(year, 9, 27),
      ),
      sample(
        'seed-idiot-quote',
        idiot,
        EntryDraft(
          type: EntryType.quote,
          bookId: idiot.id,
          page: 402,
          content: 'Cái đẹp sẽ cứu rỗi thế giới.',
        ),
        DateTime(year, 8, 26),
      ),
      sample(
        'seed-dystopia-quote',
        dystopia,
        EntryDraft(
          type: EntryType.quote,
          bookId: dystopia.id,
          page: 44,
          content: 'Ai kiểm soát quá khứ thì kiểm soát tương lai; ai kiểm soát hiện tại thì kiểm soát quá khứ.',
        ),
        DateTime(year, 7, 2),
      ),
      sample(
        'seed-crime-quote',
        crime,
        EntryDraft(
          type: EntryType.quote,
          bookId: crime.id,
          page: 311,
          source: EntrySource.ocr,
          content: 'Đau khổ và giày vò luôn là điều không tránh khỏi với một trí tuệ lớn và một trái tim sâu sắc.',
          reflection: 'Raskolnikov tự hành hạ mình nhiều hơn mọi hình phạt.',
        ),
        DateTime(year, 5, 3),
      ),
    ];
    final entries = [
      ...sampleEntries,
      for (var index = 0; index < 142 - sampleEntries.length; index++)
        Entry(
          id: 'seed-entry-$index',
          draft: EntryDraft(
            type: index < 89 ? EntryType.quote : EntryType.note,
            bookId: books[index % books.length].id,
            content: AppStrings.profileDemoEntry,
          ),
          bookTitle: books[index % books.length].title,
          bookAuthors: books[index % books.length].authors,
          bookFormat: books[index % books.length].format.name,
          createdAt: relative(-10 - index),
          updatedAt: relative(-10 - index),
          favorite: false,
          tags: const [],
        ),
    ];
    return ProgressDemoData(
      now: now,
      books: books,
      sessions: sessions,
      checkins: records,
      entries: entries,
      active: ReadingSession(
        id: 'seed-active',
        bookId: books[12].id,
        bookTitle: books[12].title,
        startedAt: now.subtract(const Duration(minutes: 42, seconds: 18)),
        localDate: sessionLocalDate(now),
        trigger: SessionTrigger.nfc,
        kind: SessionKind.read,
        pauses: const [],
        startPage: 298,
      ),
    );
  }
}

class _BookSample {
  const _BookSample(
    this.title,
    this.author,
    this.genreIds,
    this.pages,
    this.status, {
    this.month,
    this.day,
    this.rating,
    this.prior = false,
    this.format = BookFormat.paper,
  });
  final String title, author;
  final String genreIds;
  final int? pages, month, day, rating;
  final BookStatus status;
  final bool prior;
  final BookFormat format;

  Book book(String id, int year) => Book(
    id,
    BookDraft(
      title: title,
      authors: [author],
      genreIds: genreIds.split(','),
      pageCount: pages,
      format: format,
    ),
    status,
    rating: rating,
    currentPage: status == BookStatus.finished ? pages ?? 0 : 0,
    finishedAt: month == null
        ? null
        : DateTime(prior ? year - 1 : year, month!, day!),
  );
}

const _catalog = [
  _BookSample(
    'Không gia đình',
    'Hector Malot',
    'world-lit,children',
    520,
    BookStatus.finished,
    month: 3,
    day: 28,
    rating: 5,
    prior: true,
  ),
  _BookSample(
    'Bố già',
    'Mario Puzo',
    'world-lit,mystery',
    600,
    BookStatus.finished,
    month: 2,
    day: 14,
    rating: 5,
  ),
  _BookSample(
    'Nhà giả kim',
    'Paulo Coelho',
    'world-lit,philosophy',
    228,
    BookStatus.finished,
    month: 2,
    day: 22,
    rating: 4,
  ),
  _BookSample(
    'Kafka bên bờ biển',
    'Haruki Murakami',
    'world-lit',
    620,
    BookStatus.finished,
    month: 10,
    day: 30,
    rating: 4,
    prior: true,
    format: BookFormat.ebook,
  ),
  _BookSample(
    'Atomic Habits',
    'James Clear',
    'self-help,psychology',
    320,
    BookStatus.finished,
    month: 1,
    day: 17,
    rating: 5,
  ),
  _BookSample(
    'Chiến tranh và hòa bình',
    'Lev Tolstoy',
    'world-lit,history',
    null,
    BookStatus.reading,
    format: BookFormat.audio,
  ),
  _BookSample(
    'Suối nguồn',
    'Ayn Rand',
    'world-lit,philosophy',
    1200,
    BookStatus.abandoned,
  ),
  _BookSample(
    'Sapiens: Lược sử loài người',
    'Yuval Noah Harari',
    'history,science',
    560,
    BookStatus.reading,
  ),
  _BookSample(
    'Why We Sleep',
    'Matthew Walker',
    'science,psychology',
    368,
    BookStatus.want,
  ),
  _BookSample(
    'Đêm trắng',
    'Fyodor Dostoevsky',
    'world-lit',
    120,
    BookStatus.finished,
    month: 4,
    day: 11,
    rating: 5,
  ),
  _BookSample(
    'Chàng ngốc',
    'Fyodor Dostoevsky',
    'world-lit,philosophy',
    760,
    BookStatus.finished,
    month: 9,
    day: 19,
    rating: 4,
  ),
  _BookSample(
    'Tội ác và hình phạt',
    'Fyodor Dostoevsky',
    'world-lit,psychology',
    680,
    BookStatus.finished,
    month: 5,
    day: 26,
    rating: 5,
  ),
  _BookSample(
    'Anh em nhà Karamazov',
    'Fyodor Dostoevsky',
    'world-lit,philosophy',
    980,
    BookStatus.reading,
  ),
  _BookSample(
    'The Song of Achilles',
    'Madeline Miller',
    'world-lit',
    416,
    BookStatus.want,
    format: BookFormat.ebook,
  ),
  _BookSample(
    'Tư duy nhanh và chậm',
    'Daniel Kahneman',
    'psychology,business',
    610,
    BookStatus.finished,
    month: 3,
    day: 30,
    rating: 4,
  ),
  _BookSample(
    'Algorithms to Live By',
    'Brian Christian, Tom Griffiths',
    'science,tech',
    368,
    BookStatus.want,
  ),
  _BookSample(
    'Hai số phận',
    'Jeffrey Archer',
    'world-lit',
    744,
    BookStatus.finished,
    month: 11,
    day: 3,
    rating: 5,
  ),
  _BookSample(
    'Trăm năm cô đơn',
    'Gabriel García Márquez',
    'world-lit',
    520,
    BookStatus.finished,
    month: 7,
    day: 20,
    rating: 5,
    prior: true,
  ),
  _BookSample(
    'Đồi gió hú',
    'Emily Brontë',
    'world-lit',
    null,
    BookStatus.finished,
    month: 10,
    day: 12,
    rating: 4,
    format: BookFormat.audio,
  ),
  _BookSample(
    'Bạch dạ hành',
    'Keigo Higashino',
    'mystery,world-lit',
    864,
    BookStatus.finished,
    month: 8,
    day: 28,
    rating: 5,
  ),
  _BookSample(
    '1984',
    'George Orwell',
    'world-lit,philosophy',
    400,
    BookStatus.finished,
    month: 7,
    day: 15,
    rating: 5,
  ),
  _BookSample(
    'Rừng Na Uy',
    'Haruki Murakami',
    'world-lit',
    556,
    BookStatus.finished,
    month: 7,
    day: 31,
    rating: 4,
  ),
];
