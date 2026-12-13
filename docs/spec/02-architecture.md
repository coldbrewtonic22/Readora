# 02 — Kiến trúc ứng dụng Flutter & quy ước code

> Viết cho nhóm **chưa có kinh nghiệm Flutter** và cho AI Agent. Mục tiêu: mọi tính năng được viết theo **một khuôn duy nhất** để ai đọc code của ai cũng hiểu.

## 1. Nguyên tắc

1. **Feature-first:** mỗi module là một thư mục trong `lib/features/`, chứa đủ model, repository, controller, màn hình của nó.
2. **Ba lớp, phụ thuộc một chiều:** `presentation` (widget) → `application` (controller/provider) → `data` (repository, gọi Firebase/API). Widget **không bao giờ** gọi `FirebaseFirestore.instance` trực tiếp.
3. **Riverpod** cho state và dependency injection. Không dùng code generation (không `build_runner`, không `freezed`) để nhóm mới học đỡ rối.
4. **Một nguồn sự thật:** dữ liệu lấy từ Firestore qua `Stream`; UI tự cập nhật. Không copy dữ liệu sang biến toàn cục.
5. **Logic thuần tách riêng** (chuẩn hoá tiếng Việt, tính streak, tính thời gian phiên, ISBN…) đặt trong `core/utils/` hoặc `features/x/domain/`, **không import Flutter** → viết unit test dễ.

## 2. Cấu trúc thư mục `app/`

```text
Readora_firmware/
├── app/lib/app/               # Khung app, điều hướng, thanh tab và theme
├── app/lib/core/              # Thành phần dùng chung và dịch vụ
├── app/lib/features/
│   ├── home/, books/, checkin/, profile/  # Huy, gồm A06 trong books
│   ├── sessions/, devices/               # Lộc, gồm A10–A11 trong devices
│   ├── stats/, audio/                    # Nhi, gồm A01 trong stats
│   ├── auth/, lookup/, nfc/               # Quân
│   ├── entries/                          # Quân, Lộc và Nhi dùng chung
│   └── offline/                          # Hàng đợi sách và sổ tay
├── app/test/                  # Kiểm thử Flutter
├── src/, include/, test/      # Firmware, cấu hình và test C++
├── mqtt_gateway/              # Gateway HTTPS, cấu hình broker và test
└── firebase/                  # Rules, index, Emulator và công cụ dữ liệu
```

Mỗi feature bên trong:

```
features/books/
├── domain/        # book.dart, book_draft.dart, book_genres.dart
├── data/          # books_repository.dart (CRUD Firestore)
├── application/   # books_providers.dart, book_form_controller.dart
└── presentation/  # library_screen.dart, book_detail_screen.dart, widgets/...
```

## 3. Khuôn mẫu code (copy theo)

### 3.1 Model

```dart
class Book {
  final String id;
  final String title;
  final List<String> authors;
  final BookStatus status;
  final DateTime? finishedAt;
  // ...

  const Book({required this.id, required this.title, required this.authors,
              required this.status, this.finishedAt});

  factory Book.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Book(
      id: doc.id,
      title: d['title'] as String,
      authors: List<String>.from(d['authors'] ?? const []),
      status: BookStatus.fromString(d['status'] as String),
      finishedAt: (d['finishedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
    'title': title,
    'titleNorm': normalizeVi(title),
    'authors': authors,
    'status': status.value,
    'finishedAt': finishedAt == null ? null : Timestamp.fromDate(finishedAt!),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Book copyWith({String? title, BookStatus? status /* ... */}) => /* ... */;
}
```

### 3.2 Repository

```dart
class BooksRepository {
  BooksRepository(this._db, this._uid);
  final FirebaseFirestore _db;
  final String _uid;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(FirestorePaths.books(_uid));

  Stream<List<Book>> watchAll() => _col
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Book.fromDoc).toList());

  Future<String> add(Book b) async => (await _col.add(b.toMap()..['createdAt'] = FieldValue.serverTimestamp())).id;
  Future<void> update(Book b) => _col.doc(b.id).update(b.toMap());
}
```

### 3.3 Provider & controller

```dart
final booksRepositoryProvider = Provider<BooksRepository>((ref) {
  final uid = ref.watch(currentUidProvider);          // từ features/auth
  return BooksRepository(FirebaseFirestore.instance, uid!);
});

final booksStreamProvider = StreamProvider<List<Book>>((ref) =>
    ref.watch(booksRepositoryProvider).watchAll());

// Lọc là state cục bộ của màn hình → Notifier nhỏ
class LibraryFilter extends Notifier<LibraryFilterState> { /* ... */ }
```

- Đọc dữ liệu: `StreamProvider` / `FutureProvider`.
- Hành động có trạng thái (lưu form, đang tải…): `Notifier` / `AsyncNotifier`. **Không dùng** `StateNotifier`, `ChangeNotifierProvider` (API cũ).
- Widget dùng `ConsumerWidget`, đọc bằng `ref.watch(...)`, xử lý `AsyncValue` bằng `.when(data:, loading:, error:)`.

### 3.4 Màn hình

```dart
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(filteredBooksProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.libraryTitle)),
      body: books.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(booksStreamProvider)),
        data: (list) => list.isEmpty
            ? const EmptyState.library()
            : BookGrid(books: list),
      ),
    );
  }
}
```

## 4. Điều hướng (go_router)

- `redirect` toàn cục: khách chưa đăng nhập vào C03 hoặc các màn xác thực công khai. `status == locked` chuyển `/locked`. Tài khoản User vào `/admin/**` chuyển `/home`.
- `AuthActions.signInAsAdmin` giữ trạng thái loading trong `appAccessProvider` và chưa công bố UID khi C07 đang kiểm tra hồ sơ theo UID từ máy chủ. Nếu quyền không đạt, đăng xuất phiên vừa tạo trước khi thả điều hướng. Hồ sơ Admin hợp lệ tiếp tục qua luồng theo dõi `currentUserProvider` để vào A01 hoặc C06. Firestore Rules tiếp tục kiểm tra quyền đọc, ghi trên dữ liệu.
- Thanh điều hướng dưới dùng `StatefulShellRoute` (User: 4 tab + nút "Đọc" ở giữa; Admin: 5 tab).
- Route **trong shell User** (có thanh điều hướng): `/home`, `/library`, `/library/authors`, `/books/:id`, `/entries`, `/entries/:id`, `/stats`, `/checkin`. Mọi route User khác khai báo `parentNavigatorKey: rootNavigatorKey` để mở toàn màn hình phía trên shell (không có thanh điều hướng, không có thanh mini).
- Thanh mini đặt trong widget shell của User (nên tự động chỉ hiện trên các route trong shell), đọc `activeSessionProvider` và `audioPlayerControllerProvider` theo thứ tự ưu tiên: phiên `kind = read` đang chạy → Mini session bar; không có, mà trình phát đang nạp một sách → Mini player; không có gì → ẩn. Nút Đọc dùng cùng logic ([06-screens.md §1](06-screens.md#1-bản-đồ-điều-hướng)).

| Route | Màn hình | Route | Màn hình |
|---|---|---|---|
| `/splash` | C01 | `/entries` | U15 |
| `/onboarding` | C02 | `/entries/new?type=&bookId=` | U14 |
| `/introduction` | C02 xem lại từ C03 hoặc U01 | | |
| `/login` | C03 | `/entries/:id` | U16 |
| `/login/admin` | C07 | `/forgot?from=admin` | C05, trở về C07 |
| `/register` | C04 | `/ocr?bookId=` | U13 |
| `/forgot` | C05 | `/search` | U17 |
| `/locked` | C06 | `/stats` | U18 |
| `/home` | U01 | `/checkin` | U19 |
| `/library` | U02 | `/bookmarks` | U20 |
| `/library/authors` | U03 | `/bookmarks/write` | U21 |
| `/books/add` | U04 | `/bookmarks/:tagId/bind` | U22 |
| `/books/scan` | U05 | `/bookmarks/orders/new` | U23 |
| `/books/form` | U06 | `/bookmarks/orders` | U24 |
| `/books/:id` | U07 | `/devices` | U25 |
| `/books/:id/finish` | U08 | `/devices/:id` | U26 |
| `/nfc/tag/:tagId` | U09 (sheet) | `/profile` | U27 |
| `/read` | U10 | `/settings` | U28 |
| `/read/end` | U11 | `/admin` | A01 |
| `/sessions` | U12 | `/admin/users`, `/admin/users/:uid` | A02, A03 |
| `/audio/discover` | U29 | `/admin/catalog`, `/admin/catalog/:isbn` | A04, A05 |
| `/audio/play/:bookId?track=&at=` | U30 (U31 là sheet) | `/admin/genres` | A06 |
| `/audio/local` | U32 | | |
| | | `/admin/orders`, `/admin/orders/:id` | A07, A08 |
| | | `/admin/stock` | A09 |
| | | `/admin/devices`, `/admin/devices/:id` | A10, A11 |

**NFC mở app:** `MainActivity.kt` nhận intent `NDEF_DISCOVERED` (cả `onCreate` và `onNewIntent`), lấy URI `readora://tag/<tagId>`, gửi sang Dart qua `MethodChannel("readora/nfc_intent")`. Dart điều hướng tới `/nfc/tag/<tagId>`. Tắt deep link mặc định của Flutter (`flutter_deeplinking_enabled = false`) để tránh xung đột. Chi tiết: [05-nfc.md](05-nfc.md).

## 5. Service dùng chung (`core/services/`)

| Service | Trách nhiệm | Chủ |
|---|---|---|
| `BookLookupService` | ISBN/tên → `BookDraft`; thứ tự catalog → Google Books → OpenLibrary | Quân |
| `OcrService` | `File` ảnh → danh sách dòng chữ (ML Kit, `TextRecognitionScript.latin`) | Quân |
| `NfcService` | Đọc/ghi NDEF trong app (`nfc_manager`), nhận intent mở app | Quân |
| `MqttService` | Kết nối HiveMQ (TLS 8883), tự kết nối lại, publish/subscribe, expose `Stream<DeviceState>` | Lộc |
| `SessionClock` | Logic thuần tính `activeSec` từ `startedAt` + danh sách `pauses` | Lộc |
| `ForegroundService` | Thông báo cố định khi có phiên **đọc** ở nền (phiên nghe đã có thông báo media của `just_audio_background`) | Lộc |
| `LibrivoxClient` | Gọi API LibriVox, chuẩn hoá chương, fallback RSS, `http`→`https` | Nhi |
| `LocalAudioImporter` | Chọn file, copy vào bộ nhớ app, đọc thời lượng | Nhi |
| `AudioPlayerController` | Một `AudioPlayer` duy nhất toàn app, playlist, tốc độ, hẹn giờ, lưu vị trí | Nhi |
| `ListeningSessionTracker` | Nối trạng thái trình phát với `SessionsRepository` (phiên `listen`) | Nhi |

Chữ ký đầy đủ của mọi service/repository: [09-module-contracts.md](09-module-contracts.md).

**Khởi tạo trong `main()` (thứ tự bắt buộc):** `WidgetsFlutterBinding.ensureInitialized()` → `Firebase.initializeApp()` → bật Firestore offline persistence → `JustAudioBackground.init(...)` → `runApp(ProviderScope(child: App()))`.

Service được cung cấp qua `Provider` để có thể thay bằng bản giả (fake) khi test hoặc khi chưa có phần cứng — ví dụ `FakeMqttService` phát `presence` theo nút bấm trong màn debug.

## 6. Tìm kiếm tiếng Việt

```dart
// core/utils/vi_normalizer.dart
const _groups = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final Map<String, String> _map = {
  for (final e in _groups.entries) for (final ch in e.value.split('')) ch: e.key,
};

/// Giữ nguyên độ dài chuỗi (1 ký tự → 1 ký tự) để vị trí tô sáng khớp bản gốc.
String normalizeVi(String input) {
  final lower = input.toLowerCase();
  final sb = StringBuffer();
  for (final ch in lower.split('')) {
    sb.write(_map[ch] ?? ch);
  }
  return sb.toString();
}
```

- **Bắt buộc:** trước khi lưu bất kỳ văn bản nào (quote, note, tên sách, tác giả), chuyển về **Unicode NFC** (dấu dựng sẵn) bằng package `unorm_dart`. Một số bàn phím và OCR sinh ra dấu tổ hợp (NFD) làm lệch vị trí tô sáng.
- Thuật toán: tách truy vấn thành từ (giữ cụm trong `"..."`), chuẩn hoá, mỗi entry kiểm tra `contentNorm.contains(token)` cho mọi token; ghi lại các khoảng `[start, end)` để tô sáng trên `content` gốc.
- Trường được tìm: `entries.content`, `entries.reflection`, `entries.bookTitle`, `entries.audioRef.trackTitle`, `books.title`, `books.originalTitle`, `books.authors`. Phạm vi "Tác giả" gom theo `authorsNorm`.
- Chạy trên isolate (`compute`) nếu > 2.000 entries.

## 7. Cấu hình & bí mật

- Firebase: `flutterfire configure` sinh `firebase_options.dart` (được commit, không phải bí mật). `google-services.json` cũng commit được với repo private.
- Bí mật khác (MQTT host/user/password, Google Books API key) để trong `app/env/dev.json`, **không commit**, chạy bằng:
  `flutter run --dart-define-from-file=env/dev.json`
  Đọc trong code: `const String.fromEnvironment('MQTT_HOST')`.
- Có `env/dev.example.json` (giá trị rỗng) để thành viên mới biết cần những khoá nào.

## 8. Cấu hình Android bắt buộc

- `minSdk 26`; `targetSdk` theo mặc định của Flutter stable.
- Quyền: `INTERNET`, `NFC`, `CAMERA`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC` (hoặc loại phù hợp với package foreground service đang dùng), `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK`, `POST_NOTIFICATIONS`.
- Sách nói: khai báo `AudioService` service + `MediaButtonReceiver` theo README của `just_audio_background`; `MainActivity` kế thừa `AudioServiceActivity` (yêu cầu của `audio_service` bên dưới `just_audio_background`) — **kiểm tra không xung đột với MethodChannel NFC** ở POC.
- **Không** bật `android:usesCleartextTraffic` — mọi URL (kể cả LibriVox) phải là `https`.
- Chọn file sách nói dùng `file_picker` (Storage Access Framework) → **không** cần quyền `READ_MEDIA_AUDIO`.
- `<uses-feature android:name="android.hardware.nfc" android:required="false"/>` (máy không NFC vẫn cài được, ẩn tính năng NFC).
- Intent filter trong `MainActivity`:

```xml
<intent-filter>
  <action android:name="android.nfc.action.NDEF_DISCOVERED"/>
  <category android:name="android.intent.category.DEFAULT"/>
  <data android:scheme="readora" android:host="tag"/>
</intent-filter>
```

- `android:launchMode="singleTop"` để chạm thẻ khi app đang mở không tạo màn hình chồng.

## 9. Gói phụ thuộc

Dùng bản ổn định mới nhất tại thời điểm tạo dự án; `pubspec.lock` được commit để cả nhóm cùng phiên bản. Phiên bản app: `version: 1.0.0+1` (U28 hiện "1.0.0"). Không tự ý thêm package mới — đề xuất trong nhóm chat trước.

| Nhóm | Package |
|---|---|
| Lõi | `flutter_riverpod`, `go_router`, `intl`, `shared_preferences`, `unorm_dart` |
| Firebase | `firebase_core`, `firebase_auth`, `cloud_firestore`, `google_sign_in` |
| Mạng | `http` |
| Camera/OCR | `mobile_scanner`, `image_picker`, `image_cropper`, `google_mlkit_text_recognition` |
| NFC | `nfc_manager` (+ `nfc_manager_ndef` nếu dùng v4) |
| IoT | `mqtt_client`, `flutter_foreground_task` |
| Sách nói | `just_audio`, `just_audio_background`, `audio_session`, `file_picker`, `path_provider` |
| Giao diện | `fl_chart`, `cached_network_image`, `qr_flutter` (A11), `material_symbols_icons`, `google_fonts` hoặc font đóng gói sẵn |
| Tuỳ chọn | `flutter_local_notifications` (CHK-06) |

## 10. Quy ước code

| Chủ đề | Quy ước |
|---|---|
| Ngôn ngữ | Code, tên biến, comment, commit: **tiếng Anh**. Chuỗi UI: tiếng Việt trong `AppStrings` |
| Đặt tên | File `snake_case.dart`; class `PascalCase`; provider kết thúc bằng `Provider`; màn hình kết thúc bằng `Screen` |
| Định dạng | `dart format .` trước khi commit; lint `flutter_lints`; không để warning |
| Màu, cỡ chữ, khoảng cách | **Chỉ lấy từ** `app/theme/tokens.dart` (khớp design tokens trong MOCKUP-SPEC). Cấm viết mã màu hex trong widget |
| Lỗi | Repository ném `AppException(message tiếng Việt, cause)`; UI hiển thị `message` |
| Ngày giờ | Lưu `Timestamp` (UTC), hiển thị giờ địa phương bằng `intl` locale `vi` |
| Collection path | Chỉ dùng hằng trong `FirestorePaths`, không viết chuỗi path rải rác |
| Widget | Một file ≤ ~300 dòng; tách widget con vào `presentation/widgets/` |

## 11. Cách thêm một tính năng mới (checklist)

1. Đọc yêu cầu trong [01-features.md](01-features.md) và màn hình trong [06-screens.md](06-screens.md) + mockup.
2. Tạo nhánh `feat/<module>-<mô-tả-ngắn>` từ `main`.
3. `domain/`: thêm/sửa model + `fromDoc`/`toMap`. Nếu đổi field Firestore → cập nhật [03-data-model.md](03-data-model.md) **trong cùng PR**.
4. `data/`: thêm hàm repository.
5. `application/`: provider/notifier.
6. `presentation/`: màn hình + widget, chỉ dùng token theme và component trong `core/widgets/`.
7. Thêm route vào `router.dart` nếu là màn hình mới.
8. Logic thuần → viết unit test trong `test/`.
9. Chạy trên máy thật, tự kiểm theo AC.
10. Mở PR: tiêu đề có mã yêu cầu, mô tả cách test, ảnh chụp màn hình. Một người khác review rồi mới merge.

## 12. Git

- Nhánh chính `main` luôn chạy được. Không push thẳng vào `main`.
- Nhánh: `feat/...`, `fix/...`, `docs/...`, `firmware/...`.
- Commit theo Conventional Commits: `feat(sessions): auto-pause on away [SES-04]`.
- Merge bằng "Squash and merge".

## 13. Kiểm thử

| Loại | Phạm vi | Bắt buộc |
|---|---|---|
| Unit test | `normalizeVi`, tìm kiếm + tô sáng, ISBN-10→13, tính streak, `computeActiveSec`, thống kê theo tháng/quý/tuần (khớp 10-sample-data), chuẩn hoá JSON LibriVox (sections map/list, http→https), luật kết thúc phiên nghe (tạm dừng ≥ 15 phút, < 60 giây) | P0 |
| Kiểm thử Security Rules | Firebase Emulator: user không đọc dữ liệu người khác, không tự nâng quyền, admin không đọc entries | P1 |
| Widget test | Vài màn hình chính (Library, Search) | P2 |
| Kiểm thử thủ công | Checklist AC từng module trên máy thật — xem [07-roadmap.md](07-roadmap.md#5-kiểm-thử--nghiệm-thu-nội-bộ) | P0 |

## Ghi nhận route và triển khai Flutter — 19/11/2026

| Màn | Route đang dùng trong bản Android |
|---|---|
| U13 | `/entry/capture?book=` |
| U14 | `/entry/new?book=&note=1` với `note=1` cho ghi chú. Đánh dấu sách nói mở sheet từ U30. |
| U15, U16 | `/entries`, `/entries/:id` trong nhánh Sổ tay. Link cũ `/entry/:id` chuyển sang `/entries/:id`. |
| U17 | `/search` toàn màn hình |
| U12, A09 | `/read/history`, `/admin/bookmark-stock` |

U13 dùng camera/thư viện Android qua `image_picker`, cắt ảnh bằng `image_cropper` và nhận dạng cục bộ bằng ML Kit Latin. U16 gọi Android Sharesheet qua `MethodChannel('readora/share')`. U17 dùng truy vấn Dart thuần, debounce 300 ms và giữ dấu ở văn bản hiển thị. Chế độ demo không khởi tạo lưu trữ trạng thái onboarding Firebase.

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

## Thông báo nền phiên đọc Android · 19/11/2026

ReadingTimerService hiển thị thông báo foreground cho phiên đọc. Flutter gửi ảnh chụp trạng thái phiên qua MethodChannel. Nút Tạm dừng hoặc Tiếp tục gửi lệnh về bộ điều khiển Flutter, còn Kết thúc mở U11 với ID phiên để xác thực trước khi lưu. App dừng thông báo khi tài khoản mất quyền hoặc phiên đọc kết thúc. Kiểm thử thao tác trên thiết bị thật được theo dõi trong [roadmap](07-roadmap.md).

## Vòng đời sách nói U29–U32 · 19/11/2026

`AudioController` đọc vị trí cục bộ theo UID, điều phối trình phát và một phiên nghe đang chạy. Android trả thông tin RSS qua MethodChannel bằng bộ đọc XML của hệ điều hành. App theo dõi phát/tạm dừng do media controls gửi về, và dùng thời điểm tạm dừng hoặc heartbeat cuối để kết thúc phiên quá hạn. ReaderShell dùng trạng thái cuốn đang mở để hiển thị mini player sau khi đã xét phiên đọc.

## Đồng bộ check-in và nhắc giờ Android · 19/11/2026

`/checkin` nằm trong nhánh Trang chủ của ReaderShell. Sheet chi tiết và nhập tay mở trên root navigator để phủ toàn màn. `CheckinStreakRepository` đọc ngày đủ điều kiện từ server và dùng phiên bản `users.updatedAt` để thử lại khi có cập nhật đồng thời. Giao dịch lưu ngày và hai trường streak cùng lúc.

`CheckinReminderReceiver` lên lịch một lần lúc 21:00 giờ máy, tự lên lịch ngày kế tiếp và đặt lại khi khởi động máy hoặc đổi giờ/múi giờ. Flutter đồng bộ UID đang hoạt động và trạng thái check-in đã biết. Android dùng báo thức chính xác khi được cấp quyền, nếu thiếu quyền thì dùng lịch gần 21:00. Tài khoản mất phiên hoặc tắt nhắc sẽ huỷ lịch. [Hành vi báo thức Android](https://developer.android.com/about/versions/14/changes/schedule-exact-alarms)

`/settings/debug` chỉ có ở bản debug và mở sau bảy lần chạm phiên bản trong 3 giây. U18 và U19 demo đọc bộ dữ liệu trong bộ nhớ và lưu thao tác check-in mẫu vào cùng bộ dữ liệu. Các route thông thường tiếp tục lấy dữ liệu tài khoản như cũ.

## Ranh giới dữ liệu khi xóa sách và xem thiết bị · 20/11/2026

U07 đánh dấu sách đang xóa trước, dọn phiên và entry có thể tiếp tục, sau đó gỡ bookmark và xóa tài liệu sách. Luồng cần kết nối Firestore. Khi hoàn thiện khả năng lưu ngoại tuyến T14, giữ nguyên yêu cầu chống bút toán trùng và kiểm tra tài khoản còn hoạt động lúc đồng bộ. A01/A10/A11 dùng luồng online riêng; ACL phân quyền ở broker cần kiểm chứng khi tích hợp.

## Ghi dữ liệu sách và sổ tay nhất quán · 20/11/2026

Repository ghi thay đổi sách/mục và số tổng hợp hồ sơ cùng một commit. Rules kiểm tra cả hai phía commit và chặn ghi lệch. A01 cộng bộ đếm hồ sơ mà quyền Admin được đọc. Quyền đọc thư viện và sổ tay riêng của người khác vẫn bị chặn. Việc lưu ngoại tuyến T14 là lượt riêng.

## Lưu ngoại tuyến, gateway IoT và release · 20/11/2026

T14 dùng tệp hàng đợi riêng cho mỗi UID trong thư mục hỗ trợ ứng dụng. Ghi tệp tạm rồi đổi tên trước khi thông báo lưu. U06 thử ghi giao dịch Firestore trước. Khi kết nối không khả dụng hoặc hết thời gian chờ, app đưa cùng ID vào hàng đợi và hiện thông báo chờ đồng bộ. App xem dữ liệu Firestore cache cùng hàng đợi, gọi giao dịch đồng bộ khi hồ sơ đầu xa còn active. API đồng bộ kiểm tra ID tồn tại trước khi cộng bộ đếm. Khi khớp ISBN của bản cũ, cập nhật tham chiếu trong các mục chờ trước khi gửi.

App gửi Firebase ID token qua HTTPS tới gateway IoT. Gateway xác minh danh tính với Firebase Auth và đọc Firestore bằng token của chính người gọi để quyết định quyền. Chỉ gateway và firmware giữ tài khoản MQTT, mỗi thiết bị dùng thông tin của riêng nó. Bản release lấy signing config từ môi trường hoặc android/key.properties, APK QA ký bằng khóa cục bộ riêng.

Seed U28 dùng helper loopback chỉ dành cho project demo-readora trên Firebase Emulator. Bộ dữ liệu được thay trong một Firestore commit, có kiểm tra phiên bản tài liệu. Rules thật giữ nguyên.

## Điều kiện mở luồng đọc khi khởi tạo hồ sơ · 20/11/2026

Repository, luồng phiên và check-in chỉ được mở sau khi hồ sơ của UID hiện tại đủ quyền hoạt động. Lúc đăng ký mới, Firebase Auth có thể báo UID trước khi Firestore tạo hồ sơ. Việc chờ hồ sơ đồng thời đóng lại luồng khi tài khoản khóa hoặc đổi người dùng.

## Tích hợp Android Readora v2

- Ebook dùng `file_picker`, `path_provider` và Android `PdfRenderer`. PDFBox Android `com.tom-roush:pdfbox-android:2.0.27.0` đã được duyệt để trích chữ trên Android API 26 trở lên. EPUB văn bản dùng ZIP spine và trình đọc Flutter. `TextToSpeech` dùng giọng hệ thống tiếng Việt.
- Lịch gia đình có receiver Android riêng. Ảnh Story trên Android 10 trở lên được lưu bằng MediaStore. Android 8/9 mở bộ chọn nơi lưu. `READORA_META_APP_ID` cấu hình chuyển ảnh sang Instagram sau khi tích hợp đã được kiểm thử trên máy thật.
- Đường dẫn cục bộ `readora://post/{postId}` mở bài qua router Android. Quyền luôn do Firestore quyết định. Có thể dán mã bài hoặc liên kết vào màn Cộng đồng. Triển khai liên kết HTTPS bên ngoài cần một domain được nhóm xác nhận.
