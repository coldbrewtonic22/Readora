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
  /// catalog → Google Books → OpenLibrary. null nếu cả hai nguồn ngoài đều không có kết quả.
  /// Nếu chưa tìm được và có lỗi nguồn, trả lỗi để UI hiện cách nhập tay.
  Future<BookDraft?> byIsbn(String isbn13);
  /// Google Books, tối đa 20 kết quả. Query nhận Unicode đã nhập.
  /// Lỗi 429/403 giữ mã HTTP trong AppException để U04 nêu đúng nguyên nhân.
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

## Ghi nhận tích hợp U13–U17 — 19/11/2026

- `EntryComposeScreen` tiếp tục gọi `EntriesRepository.create(EntryDraft)` và `update(Entry)` qua provider. Màn chi tiết đóng dấu yêu thích qua phương thức bổ sung `setFavorite(String entryId, bool favorite)` trên cùng repository.
- `EntrySearchQuery` là logic Dart thuần trong `features/entries/domain/`. Nhận truy vấn gốc, chấm khớp cụm/đủ từ và trả vị trí tô sáng cho văn bản hiển thị Unicode NFC.
- U13 lấy các dòng Unicode NFC từ `OcrService`, ghép các dòng đã chọn bằng khoảng trắng rồi đưa vào ô sửa nhiều dòng của U14. U30 truyền `EntryAudioRef` vào sheet U14 và cung cấp callback phát lại. Vai trò, quyền đọc và định dạng tài liệu Firestore tuân theo [03-data-model.md](03-data-model.md).

## Lượt triển khai U02–U08 — 19/11/2026

- U02 có lọc định dạng/thể loại, đổi lưới/danh sách, sắp cập nhật gần nhất và mở danh sách tác giả. Kính lúp mở U17.
- U03 và U07 nằm trong nhánh Thư viện để giữ thanh điều hướng và mini session khi có phiên đọc.
- U04 có lựa chọn ISBN, tìm tên, nhập tay và sheet LibriVox/file từ máy. U05 dùng khung SVG từ Figma trên camera và giữ luồng nhập ISBN tay.
- U06 dùng form tạo và sửa thông tin sách. Mở sửa từ menu U07. Các trường tiến độ, đánh giá và ngày hoàn thành tiếp tục được xử lý ở luồng chuyên biệt.
- U07 hiển thị thông tin, tiến độ, số liệu tính từ phiên đọc, liên kết bookmark và tab sổ tay/phiên/chương. Số liệu thay đổi theo dữ liệu tài khoản.
- U08 có đánh giá, cảm nghĩ, ngày hoàn thành, Lưu và Bỏ qua. Gợi ý chuyển bookmark xuất hiện sau khi lưu đối với sách có bookmark.

Kiểm tra đạt 17 test app và 11 lượt dựng ảnh 360 × 800. Hai test bổ sung kiểm tra sửa thông tin giữ tiến độ/đánh giá/ngày hoàn thành, từ chối số trang vượt giới hạn và ISBN trùng. Firestore Emulator đạt sáu ca cho cập nhật trang, sửa metadata và từ chối truy cập từ tài khoản khác.

Ảnh trước dùng fixture thư viện giản lược. Ảnh sau đã bổ sung đủ 22 đầu sách, 19 tác giả và 12 sách hoàn thành năm 2026 theo spec. Lịch sử phiên và chương sách nói vẫn là dữ liệu mô phỏng. Màu bìa dự phòng có thể khác các bìa mẫu Figma. U05 trong widget test hiển thị trạng thái camera giả lập. Quét ISBN, quyền camera và tra cứu qua mạng trên Android thật cần kiểm tra tích hợp.

- [Ảnh Figma · trước · sau U02–U08](../../Readora_firmware/app/build/books-review/Readora-Figma-U02-U08.zip)
- [APK debug cho Android Emulator](../../Readora_firmware/app/build/readora-figma-u02-u08-debug.apk)


Repository có phương thức bổ sung `updatePage(bookId, page)` và `updateMetadata(bookId, draft)`. Sửa thông tin giữ nguyên trạng thái, ngày hoàn thành, tiến độ, nguồn và định dạng. Tên bookmark được cập nhật cùng transaction lưu metadata. Các bản sao thông tin sách trong entries được đồng bộ theo từng nhóm và đọc metadata mới nhất khi thử lại. Rules giới hạn thay đổi ở các trường metadata hoặc currentPage tương ứng, kiểm tra tài khoản chính chủ đang hoạt động.

## Tích hợp U09, U18 và U19 · 19/11/2026

U09 lọc mục note gần nhất của đúng bookId từ stream sổ tay đã sắp theo ngày tạo. U19 gọi manualCheckin với ngày, thời lượng, trang, sách và ghi chú nếu có. U18 lấy thời gian theo các nhóm 7 ngày, 30 ngày hoặc 12 tuần, giữ phút phiên đang chạy riêng khỏi các số liệu đã lưu. Widget test kiểm tra tham số gửi từ form bằng service mô phỏng.

## Tích hợp U25–U32 · 19/11/2026

U28 lấy devicesProvider(false) và defaultDeviceId từ hồ sơ để dẫn đến U26. Mốc tự tạm dừng đọc từ thiết lập của thiết bị. U29 thêm qua BooksRepository.create với trạng thái reading. U32 dùng LocalAudioImporter qua provider, nhận phản hồi theo số file sao chép và lưu qua repository sách. U30 đọc errorStream của trình phát để hiện lỗi và gọi load để thử lại nguồn đã mở.

## Vòng đời theo tài khoản · 19/11/2026

App theo dõi định danh tài khoản đang hoạt động từ quyền truy cập và UID. Khi định danh hết hiệu lực, provider trình phát và MQTT được làm mới. AudioController giải phóng tài nguyên cục bộ qua dispose, còn stop dành cho yêu cầu kết thúc phiên lúc quyền vẫn hợp lệ. Đồng bộ góc đọc chỉ chạy khi hồ sơ đang active và UID khớp.

## Hợp đồng phiên đọc U09–U12 · 19/11/2026

`SessionsRepository.delete(sessionId)` chỉ xoá phiên đã lưu. Thao tác có thể thử lại khi phiên đã bị xoá. Số liệu hồ sơ, sách và ngày được cập nhật theo kiểu phiên trong cùng giao dịch. Màn U11 nhận ID phiên kỳ vọng khi mở từ thông báo hoặc luồng chuyển sách để chỉ lưu phiên tương ứng.

## Tích hợp vị trí và phiên nghe · 19/11/2026

`LibrivoxClient.search` tiếp tục trả dữ liệu sách, kể cả khi chương đi qua RSS. `AudioPositionCache` đọc/ghi vị trí theo UID và bookId. `AudioProgressRepository.attachLocal` thay đường dẫn các track theo cùng chỉ số trong một giao dịch và giữ tiến độ. U30 dùng `track`, `at` và `play=1` cho mốc Sổ tay. Trình phát phát tín hiệu nghe hết cho app, và app hỏi trước khi mở màn hoàn thành sách đang có.

## Hợp đồng đồng bộ streak và thống kê · 19/11/2026

`CheckinService.manualCheckin` giữ chữ ký hiện có và ghi streak cùng giao dịch. `SessionsRepository.end/delete` dùng cùng bộ tính streak khi thay đổi ngày. `genreDistribution` và `ratingDistribution` chỉ dùng sách có trạng thái `finished` và ngày hoàn thành thuộc năm được chọn. Sách có nhiều thể loại được tính một lần vào từng thể loại. Biểu đồ sao giữ năm nhóm từ một đến năm.

## Hợp đồng triển khai của lượt 20/11/2026

- `BooksRepository.updateReadingStatus(bookId, status, startedAt, endedAt)` điều chỉnh trạng thái và ngày, bảo toàn trang. `BooksRepository.delete(bookId)` đánh dấu xóa rồi dọn theo từng giao dịch có thể lặp lại. Dọn phiên dùng cùng hợp đồng của `SessionsRepository.delete` để cập nhật thời lượng và check-in.
- `EntryDraft.tags` mang nhãn từ U14. `recentSearchesProvider` dùng `SharedPreferencesAsync` với khóa theo UID.
- `adminDeviceOnlineProvider` dùng `MqttService.watchAllOnline()` cho A01/A10/A11. Hồ sơ chủ lấy theo `devices.ownerUid` với quyền quản trị. `deviceStateProvider(id)` dùng trong luồng của chủ thiết bị.

## Hợp đồng bộ đếm thư viện · 20/11/2026

`BookDraft.readingDates` tùy chọn mang trạng thái và ngày chỉnh từ U06, giữ nguyên chữ ký các phương thức repository. `BooksRepository.finish` tra note cuối hiện có trước khi quyết định tạo mới. `EntriesRepository.create/delete` giữ bộ đếm sổ tay cùng tài liệu. `SessionsRepository` đặt ngày đầu khi bắt đầu và cộng bộ đếm nếu lưu note cuối phiên.

## Đồng bộ T14 và giao tiếp IoT · 20/11/2026

T14 thêm LibraryOutbox dùng ID tài liệu ổn định. Các phương thức create hiện có giữ chữ ký. Cổng HTTPS bọc bên trong MqttService để giữ các màn gọi giao thức chung. Lệnh Admin được mở rộng riêng qua testRegisteredDevice. Provider adminDeviceStatusProvider trả bản ghi online và firmware cho A10/A11.

## Gửi lệnh thiết bị qua lần khởi động lại · 20/11/2026

Các phương thức `MqttService.pushConfig` và `publishSession` giữ chữ ký trong module contract. `DeviceDelivery` lưu lệnh và gọi lại khi mạng trở lại. Gateway dùng bản cấu hình Firestore và đối chiếu trạng thái phiên trước khi publish. Mẫu chạy live ở [12-release.md](12-release.md).

## Hợp đồng mới trong Readora v2

- `EbookRepository.pick()` trả `EbookDocument?`. Hủy chọn trả null. `open(bookId)` mở tệp của tài khoản hiện tại hoặc trả null. `attach(bookId, document, resetPosition: ...)` lưu tệp cục bộ. `readPosition(bookId)` và `savePosition(bookId, position)` dùng cặp chỉ số section/paragraph.
- Ebook gọi `SessionsRepository.startRead`, `startListen`, `pause`, `resume`, `heartbeat` và `end` bằng chữ ký v1. Phiên nghe ebook tham gia cùng khóa phiên hoạt động. Không có ghi MQTT từ trình phát ebook.
- `FamilyRepository` quản lý `invite`, `accept`, `unlink`, `assignCorner`, `report`, `watchReminders`, `saveReminder`, `deleteReminder` và `acknowledge`. Gateway thêm POST `/v1/family-assign` và POST `/v1/family-report`. Báo cáo nhận `childUid`, `date` (YYYY-MM-DD), và `period` (`day`, `month`, `quarter`).
- `CommunityRepository` quản lý hồ sơ, theo dõi, bài đăng, bình luận và cảm xúc. `saveBook(postId)` đọc bản chụp đã chia sẻ từ máy chủ rồi dùng luồng tạo sách của tài khoản hiện tại. `StoryExport` nhận PNG tại máy và lưu hoặc bàn giao cho trình soạn Story.
