# 09 — Hợp đồng giữa các module (interface Dart)

> **Mục đích:** 4 thành viên (và CodeX) code song song mà vẫn ghép được. File này cố định **tên file, tên class, chữ ký hàm, tên provider** mà module khác sẽ gọi. Thân hàm do chủ module tự viết.
> **Luật:** đổi chữ ký trong file này = phải báo cả nhóm và sửa file này **trước**. Module khác chỉ được gọi những gì có ở đây.
> Kiểu dữ liệu khớp [03-data-model.md](03-data-model.md). Khuôn code khớp [02-architecture.md](02-architecture.md).

## 0. Lõi dùng chung (`lib/core/`) — chủ: Quân (dựng khung Sprint 0)

```dart
// core/firebase/firestore_paths.dart
abstract final class FirestorePaths {
  static String user(String uid) => 'users/$uid';
  static String books(String uid) => 'users/$uid/books';
  static String entries(String uid) => 'users/$uid/entries';
  static String sessions(String uid) => 'users/$uid/sessions';
  static String checkins(String uid) => 'users/$uid/checkins';
  static const catalog = 'catalog';
  static const genres = 'genres';
  static const tags = 'tags';
  static const tagOrders = 'tagOrders';
  static const devices = 'devices';
}

// core/errors/app_exception.dart
class AppException implements Exception {
  const AppException(this.message, {this.code, this.cause});
  final String message;   // tiếng Việt, hiển thị thẳng cho người dùng
  final String? code;     // ví dụ 'nfc_write_failed', 'librivox_unavailable'
  final Object? cause;
}

// core/utils/vi_normalizer.dart
String normalizeVi(String input);          // giữ nguyên độ dài
String toNfc(String input);                // chuẩn hoá Unicode NFC (unorm_dart)

// core/utils/isbn.dart
String? normalizeIsbn(String raw);          // trả ISBN-13 hợp lệ hoặc null
bool isValidIsbn13(String isbn13);

// core/utils/date_x.dart
String localDateKey(DateTime dt);           // 'yyyy-MM-dd' theo giờ máy
DateTime startOfWeek(DateTime dt);          // thứ Hai
int quarterOf(DateTime dt);                 // 1..4

// core/utils/id_gen.dart
String newTagId();                          // 12 ký tự [a-z0-9], Random.secure()
String newDeviceId();                       // 'rd-' + 12 ký tự
String installId();                         // UUID lưu shared_preferences (tạo nếu chưa có)

// core/utils/duration_format.dart
String formatClock(int sec);                // 42:18 hoặc 1:02:15
String formatDurationVi(int sec);           // "6 giờ 40 phút", "45 phút"
```

## 1. AUTH — Quân

```dart
// features/auth/domain/app_user.dart
enum UserRole { user, admin }
enum UserStatus { active, locked }
class UserStats { final int totalBooks, finishedBooks, totalReadingSec, totalListeningSec,
                  entryCount, currentStreak, longestStreak; /* fromMap/toMap */ }
class UserSettings { final bool autoPause; final int dailyGoalMinutes;   // awayTimeoutSec nằm ở devices.settings
                     final ThemeMode themeMode; final String? defaultDeviceId; final bool reminderEnabled; }
class AppUser { final String uid, displayName, email; final String? photoUrl;
                final UserRole role; final UserStatus status; final String? statusReason;
                final UserStats stats; final UserSettings settings; }

// features/auth/application/auth_providers.dart
final authStateProvider      = StreamProvider<User?>(...);          // FirebaseAuth
final currentUidProvider     = Provider<String?>(...);
final currentUserProvider    = StreamProvider<AppUser?>(...);       // users/{uid}
final isAdminProvider        = Provider<bool>(...);

// features/auth/data/user_repository.dart
class UserRepository {
  Stream<AppUser?> watch(String uid);
  Future<void> updateSettings(String uid, UserSettings settings);
  Future<void> updateProfile(String uid, {String? displayName});
  Future<void> incrementStats(String uid, {int books = 0, int finished = 0,
      int readingSec = 0, int listeningSec = 0, int entries = 0});
  Future<void> setStreak(String uid, {required int current, required int longest});
}
final userRepositoryProvider = Provider<UserRepository>(...);
```

## 2. BOOK — Huy

```dart
// features/books/domain/book.dart
enum BookFormat { paper, ebook, audio }
enum BookStatus { want, reading, finished, abandoned }
enum BookSource { catalog, googleBooks, openLibrary, librivox, localAudio, manual } // lưu snake_case
class AudioTrack { final int index; final String title; final int? durationSec;
                   final String? url; final String? fileName; }
class AudioInfo { final String source; /* 'librivox' | 'local' */ final String? librivoxId, librivoxUrl, language, localDeviceId;
                  final int totalDurationSec; final List<AudioTrack> tracks;
                  final int currentTrack; final int positionSec; final double playbackSpeed;
                  final DateTime? lastPlayedAt; }
class Book { final String id, title; final String? originalTitle; final List<String> authors;
             final String? isbn13, coverUrl, publisher, description, language, tagId, catalogId;
             final int? pageCount, publishedYear, rating; final BookFormat format;
             final List<String> genreIds; final BookStatus status;
             final DateTime? startedAt, finishedAt, abandonedAt, lastSessionAt;
             final int currentPage, totalReadingSec, sessionCount; final BookSource source;
             final AudioInfo? audio;
             double get progress;   // 0..1 — theo trang hoặc theo thời lượng (audio)
}

// features/books/domain/book_draft.dart  (đầu ra của LOOKUP & AUDIO, đầu vào form U06)
class BookDraft { final String title; final String? originalTitle; final List<String> authors;
                  final String? isbn13, coverUrl, publisher, description, language;
                  final int? pageCount, publishedYear; final List<String> genreIds;
                  final BookFormat format; final BookSource source; final AudioInfo? audio; }

// features/books/data/books_repository.dart
class BooksRepository {
  Stream<List<Book>> watchAll();
  Stream<Book?> watch(String bookId);
  Future<Book?> findByIsbn(String isbn13);
  Future<String> create(BookDraft draft, {BookStatus status = BookStatus.want});
  Future<void> update(Book book);
  Future<void> setStatus(String bookId, BookStatus status, {DateTime? at});  // tự đặt startedAt/finishedAt
  Future<void> setCurrentPage(String bookId, int page);
  Future<void> setRating(String bookId, int? rating);
  Future<void> setTag(String bookId, String? tagId);                        // gọi bởi NFC
  Future<void> applySessionResult(String bookId, {required int activeSec,
      int? endPage, DateTime? endedAt});                                    // gọi bởi SES/AUDIO
  Future<void> saveAudioPosition(String bookId, {required int track,
      required int positionSec, double? speed});                           // gọi bởi AUDIO
  Future<void> delete(String bookId);                                       // xoá kèm entries, sessions, gỡ tag
}
final booksRepositoryProvider = Provider<BooksRepository>(...);
final booksStreamProvider     = StreamProvider<List<Book>>(...);
final bookProvider            = StreamProvider.family<Book?, String>(...);
final readingBooksProvider    = Provider<AsyncValue<List<Book>>>(...);   // status = reading

// features/books/data/genres_repository.dart
class Genre { final String id, name; final int order; final bool active; }
final genresProvider = StreamProvider<List<Genre>>(...);   // chỉ active, theo order
```

## 3. LOOKUP — Quân

```dart
// core/services/book_lookup_service.dart
class BookLookupService {
  /// catalog → Google Books → OpenLibrary. null nếu không tìm thấy (UI mở form nhập tay).
  Future<BookDraft?> byIsbn(String isbn13);
  /// Google Books, tối đa 20 kết quả.
  Future<List<BookDraft>> search(String query);
  /// Ghi catalog/{isbn13} (verified = false) nếu chưa có. Gọi sau khi user lưu sách.
  Future<void> cacheToCatalog(BookDraft draft, String uid);
}
final bookLookupServiceProvider = Provider<BookLookupService>(...);
```

## 4. ENTRIES (QUOTE — Quân, NOTE — Lộc; repository chung)

```dart
// features/entries/domain/entry.dart
enum EntryType { quote, note }
enum NoteKind { during, sessionEnd, finalThoughts }       // lưu 'during' | 'session_end' | 'final'
enum EntrySource { manual, ocr, audio }
class AudioRef { final int trackIndex; final String trackTitle; final int positionSec; }
class Entry { final String id, bookId, bookTitle, content; final List<String> bookAuthors;
              final String bookFormat; final EntryType type; final NoteKind? noteKind;
              final String? reflection, sessionId; final int? page; final AudioRef? audioRef;
              final EntrySource source; final bool favorite; final List<String> tags;
              final DateTime createdAt, updatedAt; }

// features/entries/data/entries_repository.dart
class EntriesRepository {
  Stream<List<Entry>> watchAll();                               // dùng cho SRCH, U15
  Stream<List<Entry>> watchByBook(String bookId);
  Future<Entry?> latestNoteForBook(String bookId);              // U09
  Future<Entry?> finalNoteForBook(String bookId);               // NOTE-03
  Future<String> create(EntryDraft draft);                      // tự ghi *Norm, NFC, tăng stats.entryCount
  Future<void> update(Entry entry);
  Future<void> delete(String entryId);
  Future<void> renameBook(String bookId, String newTitle);      // batch cập nhật bookTitle
}
class EntryDraft { final EntryType type; final NoteKind? noteKind; final String bookId;
                   final String content; final String? reflection, sessionId; final int? page;
                   final AudioRef? audioRef; final EntrySource source; }
final entriesRepositoryProvider = Provider<EntriesRepository>(...);
final entriesStreamProvider     = StreamProvider<List<Entry>>(...);
```

## 5. SES — Lộc (dùng chung cho đọc và nghe)

```dart
// features/sessions/domain/session.dart
enum SessionKind { read, listen }
enum SessionStatus { active, completed }
enum SessionTrigger { nfc, manual, player }
enum PauseReason { manual, away }
class SessionPause { final DateTime start; final DateTime? end; final PauseReason reason; }
class ReadingSession { final String id, bookId, bookTitle, bookFormat, localDate;
    final SessionKind kind; final SessionStatus status; final SessionTrigger trigger;
    final DateTime startedAt; final DateTime? endedAt; final DateTime lastHeartbeatAt;
    final List<SessionPause> pauses; final int activeSec;
    final int? startPage, endPage; final int pagesRead; final String? tagId, deviceId;
    final int? startTrack, startPositionSec, endTrack, endPositionSec; final double? playbackSpeed;
    bool get isPaused; }

// features/sessions/domain/session_clock.dart  (Dart thuần, có unit test)
int computeActiveSec({required DateTime startedAt, required DateTime now,
                      required List<SessionPause> pauses});

// features/sessions/data/sessions_repository.dart
class SessionsRepository {
  Stream<ReadingSession?> watchActive();
  Stream<List<ReadingSession>> watchRange(DateTime from, DateTime to);   // STAT, U12
  Stream<List<ReadingSession>> watchByBook(String bookId);
  Future<ReadingSession> startRead({required Book book, required int startPage,
      required SessionTrigger trigger, String? tagId, String? deviceId});
  Future<ReadingSession> startListen({required Book book, required int track,
      required int positionSec});
  Future<void> pause(String sessionId, PauseReason reason, {DateTime? at});
  Future<void> resume(String sessionId, {DateTime? at});
  Future<void> heartbeat(String sessionId);
  /// Kết thúc: tính activeSec, ghi session, gọi BooksRepository.applySessionResult,
  /// UserRepository.incrementStats, CheckinService.recordSession. Trả về session đã lưu
  /// hoặc null nếu bị huỷ (listen < 60s).
  Future<ReadingSession?> end(String sessionId, {DateTime? at, int? endPage,
      int? endTrack, int? endPositionSec, double? playbackSpeed});
  Future<void> discard(String sessionId);
  Future<void> delete(String sessionId);                                  // U12, trừ lại số liệu
}
final sessionsRepositoryProvider = Provider<SessionsRepository>(...);
final activeSessionProvider      = StreamProvider<ReadingSession?>(...);

// features/sessions/application/reading_session_controller.dart  (Lộc)
// Điều phối phiên ĐỌC: bắt đầu từ NFC/nút, lắng nghe DeviceState để tự tạm dừng (chỉ kind = read),
// publish MQTT session state, foreground notification.
class ReadingSessionController extends Notifier<ReadingSessionUiState> {
  Future<void> startFromBook(Book book, {SessionTrigger trigger = SessionTrigger.manual, String? tagId});
  Future<void> togglePause();
  Future<void> finish({required int endPage, String? reflection});
}
```

## 6. CHK — Huy

```dart
// features/checkin/domain/checkin.dart
class Checkin { final String date; final int autoReadSec, autoListenSec, manualMinutes, manualPages;
                final List<String> bookIds; final String? note; final bool qualified; }

// features/checkin/domain/streak.dart   (Dart thuần, unit test)
({int current, int longest}) computeStreak(Set<String> qualifiedDates, DateTime today);

// features/checkin/application/checkin_service.dart
class CheckinService {
  /// Gọi bởi SessionsRepository.end — cộng activeSec vào autoReadSec/autoListenSec của ngày localDate,
  /// cập nhật qualified, tính lại streak, ghi users.stats.
  Future<void> recordSession(ReadingSession session);
  Future<void> manualCheckin({required String date, int minutes = 0, int pages = 0,
      String? bookId, String? note});   // chỉ hôm nay/hôm qua
  Stream<List<Checkin>> watchRange(String fromDate, String toDate);
}
final checkinServiceProvider = Provider<CheckinService>(...);
final todayProgressProvider  = Provider<AsyncValue<({int minutes, int goal})>>(...);  // U01, LED ring
```

## 7. NFC — Quân

```dart
// core/services/nfc_service.dart
sealed class TagReadResult {}
class ReadoraTag extends TagReadResult { final String tagId; final String? tagUid; }
class BlankTag extends TagReadResult { final String? tagUid; }
class ForeignTag extends TagReadResult {}               // NDEF nhưng không phải Readora
class NfcService {
  Future<bool> isAvailable();
  Stream<String> launchTagIds();                        // tagId từ intent mở app (MethodChannel)
  Future<TagReadResult> readOnce({Duration timeout});   // app đang mở
  Future<String?> writeReadoraTag(String tagId);        // ghi URI + AAR, đọc lại kiểm tra, trả tagUid
}

// features/nfc/domain/bookmark_tag.dart
enum TagSource { self, stock, order }
enum TagStatus { active, revoked }
class BookmarkTag { final String id; final String? ownerUid, bookId, bookTitle, label, orderId, tagUid;
                    final TagSource source; final TagStatus status; }

// features/nfc/application/tag_router.dart
sealed class TagRoute {}   // Invalid | Revoked | Claimable | Foreign | Unbound | Bound(book, activeSession)
Future<TagRoute> resolveTag(String tagId);              // 05-nfc.md §3
```

## 8. IOT — Lộc

```dart
// core/services/mqtt_service.dart
enum LightMode { off, welcome, reading, auto, test }
class DeviceState { final String deviceId; final bool online; final bool present;
                    final DateTime? presentSince; final LightMode? lightMode; final int? brightness;
                    final int? lux; final String? firmware; }
abstract class MqttService {
  Future<void> connect(); Future<void> disconnect();
  Stream<DeviceState> watch(String deviceId);
  Stream<Map<String, bool>> watchAllOnline();             // admin A10: deviceId → online
  Future<void> publishSession(String deviceId, {required String state, String? sessionId, String? bookTitle});
  Future<void> setLight(String deviceId, LightMode mode, {int? brightness});
  Future<void> pushConfig(String deviceId, Map<String, Object> config);
}
class HiveMqttService implements MqttService { ... }     // thật
class FakeMqttService implements MqttService { ... }     // bản dev, nút giả lập
final mqttServiceProvider        = Provider<MqttService>(...);
final defaultDeviceStateProvider = StreamProvider<DeviceState?>(...);   // U01, U10

// features/devices/domain/brightness.dart — MQTT/Firestore lưu 0–255, UI (U10, U26) hiện %
int brightnessToPercent(int value) => (value * 100 / 255).round();      // 180 → 71
int percentToBrightness(int percent) => (percent.clamp(1, 100) * 255 / 100).round();
```

## 9. AUDIO — Nhi

```dart
// features/audio/data/librivox_client.dart
class LibrivoxBook { final String id, title, language; final List<String> authors;
                     final int totalDurationSec; final List<AudioTrack> tracks; final String? pageUrl; }
class LibrivoxClient {
  Future<List<LibrivoxBook>> searchByTitle(String query, {int limit = 20});
  Future<List<LibrivoxBook>> searchByAuthor(String lastName, {int limit = 20});
  Future<LibrivoxBook> getById(String id);          // chuẩn hoá sections map/list, fallback RSS, http→https
}

// features/audio/data/local_audio_importer.dart
class LocalAudioImporter {
  Future<List<PlatformFile>> pickFiles();                       // file_picker, nhiều file
  /// Copy vào <AppDocs>/audio/<bookId>/, đọc thời lượng, trả danh sách track theo thứ tự đã sắp.
  Future<List<AudioTrack>> importFiles(String bookId, List<PlatformFile> orderedFiles);
  Future<bool> filesAvailable(Book book);                       // kiểm file còn trên máy
  Future<void> deleteFiles(String bookId);
}

// features/audio/application/audio_player_controller.dart
class AudioPlayerState { final Book? book; final int track; final Duration position, duration;
                         final bool playing, buffering; final double speed;
                         final DateTime? sleepAt; final bool sleepAtEndOfTrack; final String? error; }
class AudioPlayerController extends Notifier<AudioPlayerState> {
  Future<void> open(Book book, {int? track, int? positionSec, bool autoplay = true});
  Future<void> play(); Future<void> pause();
  Future<void> seek(Duration position); Future<void> seekRelative(int seconds);   // −10 / +30
  Future<void> jumpTo(AudioRef ref);                     // từ chip mốc trong Sổ tay
  Future<void> setSpeed(double speed);
  void setSleepTimer(Duration? after, {bool endOfTrack = false});
  Future<void> nextTrack(); Future<void> previousTrack(); Future<void> selectTrack(int index);
  AudioRef currentRef();                                 // cho sheet Đánh dấu
}
final audioPlayerProvider           = Provider<AudioPlayer>(...);   // keepAlive, một instance
final audioPlayerControllerProvider = NotifierProvider<AudioPlayerController, AudioPlayerState>(...);

// features/audio/application/listening_session_tracker.dart
// Lắng nghe AudioPlayerState → gọi SessionsRepository.startListen/pause/resume/end theo 08-audiobook.md §6.
class ListeningSessionTracker { void attach(); void dispose(); }
```

## 10. SRCH & STAT — Nhi

```dart
// features/search/domain/search_engine.dart  (Dart thuần, unit test)
enum SearchScope { all, quotes, notes, titles, authors }
class TextMatch { final int start, end; }                       // trên chuỗi GỐC
class SearchHit { final String kind;  // 'entry' | 'book' | 'author'
                  final String id; final String text; final List<TextMatch> matches; final int rank; }
List<SearchHit> search(String query, {required SearchScope scope,
    required List<Entry> entries, required List<Book> books, SearchFilters? filters});

// features/stats/domain/stats_calculator.dart  (Dart thuần, unit test)
Map<int, int> finishedByMonth(List<Book> books, int year);       // 1..12 → số sách
Map<int, int> finishedByQuarter(List<Book> books, int year);     // 1..4
// s chỉ gồm phiên completed; active (nếu có) chỉ cộng vào liveSec của ngày/tuần chứa `now` (STAT-10)
List<({String date, int readSec, int listenSec, int manualSec, int liveSec})> timeByDay(
    List<ReadingSession> s, List<Checkin> c, DateTime from, DateTime to,
    {ReadingSession? active, required DateTime now});
List<({DateTime weekStart, int readSec, int listenSec, int manualSec, int liveSec})> timeByWeek(
    List<ReadingSession> s, List<Checkin> c, DateTime from, DateTime to,
    {ReadingSession? active, required DateTime now});
double pagesPerHour(List<ReadingSession> sessions);               // bỏ kind = listen
int pagesReadInYear(List<ReadingSession> sessions, int year);     // tổng pagesRead phiên read
Map<String, int> genreDistribution(List<Book> books, int year);
Map<int, int> ratingDistribution(List<Book> books, int year);     // 1..5 → số sách xong trong năm
```

## 11. ADMIN — Quân (điều phối)

```dart
// features/admin/data/admin_repository.dart
class AdminRepository {
  Stream<List<AppUser>> watchUsers();                              // list users (rules: admin)
  Future<void> setUserStatus(String uid, UserStatus status, {String? reason});
  Future<void> setUserRole(String uid, UserRole role);
  Stream<List<CatalogBook>> watchCatalog({bool? verified});
  Future<void> updateCatalog(CatalogBook book);
  Future<void> deleteCatalog(String isbn13);
  Stream<List<TagOrder>> watchOrders({TagOrderStatus? status});
  Future<void> setOrderStatus(String orderId, TagOrderStatus status, {String? reason});
  Future<void> attachTagToOrderItem(String orderId, int itemIndex, String tagId);
  Future<String> createStockTag({String? tagUid});                 // A09
  Stream<List<Device>> watchDevices();                             // Lộc dùng ở A10
  Future<String> registerDevice(String name);                      // Lộc, A11
}
```
