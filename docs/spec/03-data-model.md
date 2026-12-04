# 03 — Mô hình dữ liệu Firestore & Security Rules

> **Nguồn chuẩn** về dữ liệu. Mọi thay đổi field/collection phải sửa file này, `firebase/firestore.rules`, `firebase/firestore.indexes.json` và model Dart (`09-module-contracts.md`) **trong cùng một PR**.
> Cột **Bắt buộc**: ✅ luôn có (có thể là `null` nếu ghi "nullable") · ⬜ có thể không có.
> Cột **Ghi bởi**: module chịu trách nhiệm ghi field đó (xem mã module ở [SPEC.md §6](../SPEC.md#6-module--phân-công)).

## 1. Tổng quan

```
users/{uid}                          hồ sơ + số liệu tổng hợp (admin đọc được)
  ├── books/{bookId}                 RIÊNG TƯ — sách giấy, ebook, sách nói
  ├── entries/{entryId}              RIÊNG TƯ — trích đoạn + ghi chú (+ mốc sách nói)
  ├── sessions/{sessionId}           RIÊNG TƯ — phiên đọc + phiên nghe
  └── checkins/{yyyy-MM-dd}          RIÊNG TƯ — check-in theo ngày
catalog/{isbn13}                     danh mục sách chung (theo ISBN)
genres/{genreId}                     thể loại (admin quản lý)
tags/{tagId}                         bookmark NFC
tagOrders/{orderId}                  đơn dịch vụ cấu hình bookmark
devices/{deviceId}                   thiết bị góc đọc ESP32
```

### Quy ước chung

1. Mọi document có `createdAt`, `updatedAt` (`Timestamp`, ghi bằng `FieldValue.serverTimestamp()`).
2. Field nullable **vẫn phải được ghi** với giá trị `null` (đặc biệt `tags.ownerUid`, `devices.ownerUid`) — Security Rules so sánh `== null`.
3. Field `*Norm` = `normalizeVi(field)` (chữ thường, bỏ dấu, giữ độ dài) — xem [02-architecture.md §6](02-architecture.md#6-tìm-kiếm-tiếng-việt).
4. Mọi văn bản người dùng nhập/OCR lưu ở dạng **Unicode NFC**.
5. Enum lưu dạng chuỗi tiếng Anh viết thường, `snake_case` nếu nhiều từ.
6. Thời lượng/thời gian tính bằng **giây** (`int`), hậu tố `Sec`.
7. Ngày theo lịch địa phương (dùng nhóm theo ngày) lưu chuỗi `yyyy-MM-dd`, hậu tố `Date` hoặc là doc id.
8. ID tự sinh: Firestore auto-id cho `books`, `entries`, `sessions`, `tagOrders`. ID đặc biệt: `tagId` (12 ký tự `[a-z0-9]`), `deviceId` (`rd-` + 12 ký tự), `checkins` (`yyyy-MM-dd`), `catalog` (ISBN-13), `genres` (slug).

---

## 2. Chi tiết collection

### `users/{uid}`

| Field | Kiểu | Bắt buộc | Mặc định | Ghi bởi | Ghi chú |
|---|---|---|---|---|---|
| `displayName` | string | ✅ | | AUTH | 1–50 ký tự |
| `displayNameNorm` | string | ✅ | | AUTH | tìm kiếm ở A02 |
| `email` | string | ✅ | | AUTH | user **không** được tự sửa qua Firestore |
| `photoUrl` | string? | ✅ nullable | `null` | AUTH | từ Google |
| `role` | `user` \| `admin` | ✅ | `user` | ADMIN | chỉ admin sửa |
| `status` | `active` \| `locked` | ✅ | `active` | ADMIN | chỉ admin sửa |
| `statusReason` | string? | ✅ nullable | `null` | ADMIN | bắt buộc khi khoá |
| `stats` | map | ✅ | xem dưới | nhiều module | số liệu tổng hợp, **admin đọc được** |
| `stats.totalBooks` | int | ✅ | 0 | BOOK | |
| `stats.finishedBooks` | int | ✅ | 0 | BOOK | |
| `stats.totalReadingSec` | int | ✅ | 0 | SES | chỉ phiên `read` |
| `stats.totalListeningSec` | int | ✅ | 0 | AUDIO | chỉ phiên `listen` |
| `stats.entryCount` | int | ✅ | 0 | QUOTE/NOTE | |
| `stats.currentStreak` | int | ✅ | 0 | CHK | |
| `stats.longestStreak` | int | ✅ | 0 | CHK | |
| `settings` | map | ✅ | xem dưới | profile | |
| `settings.autoPause` | bool | ✅ | `true` | SES | tự tạm dừng phiên **đọc** theo cảm biến |
| `settings.dailyGoalMinutes` | int | ✅ | 20 | CHK | 5–240 |
| `settings.themeMode` | `system` \| `light` \| `dark` | ✅ | `system` | profile | |
| `settings.defaultDeviceId` | string? | ✅ nullable | `null` | IOT | |
| `settings.reminderEnabled` | bool | ✅ | `false` | CHK | P2 |
| `lastActiveAt` | Timestamp | ✅ | | AUTH | cập nhật khi mở app, tối đa 1 lần/giờ |
| `createdAt`, `updatedAt` | Timestamp | ✅ | | | |

**Cập nhật `stats`:** dùng `FieldValue.increment(n)` khi có thể (thêm/xoá sách, entry, kết thúc phiên). `currentStreak`/`longestStreak` ghi giá trị tuyệt đối sau khi tính lại.

### `users/{uid}/books/{bookId}`

| Field | Kiểu | Bắt buộc | Mặc định | Ghi chú |
|---|---|---|---|---|
| `title`, `titleNorm` | string | ✅ | | 1–200 ký tự |
| `originalTitle` | string? | ✅ nullable | `null` | tên gốc (hiển thị phụ ở U07) |
| `authors` | string[] | ✅ | `[]` | |
| `authorsNorm` | string[] | ✅ | `[]` | U03, tìm kiếm |
| `isbn13` | string? | ✅ nullable | `null` | duy nhất trong thư viện (app kiểm); sách nói thường `null` |
| `coverUrl` | string? | ✅ nullable | `null` | https; `null` → BookCover tự vẽ |
| `pageCount` | int? | ✅ nullable | `null` | `null` với sách nói |
| `publisher` | string? | ⬜ | | |
| `publishedYear` | int? | ⬜ | | |
| `description` | string? | ⬜ | | |
| `language` | string? | ⬜ | | mã ISO 639-1, ví dụ `vi`, `en` |
| `format` | `paper` \| `ebook` \| `audio` | ✅ | `paper` | |
| `genreIds` | string[] | ✅ | `[]` | tham chiếu `genres` |
| `status` | `want` \| `reading` \| `finished` \| `abandoned` | ✅ | `want` | |
| `startedAt` | Timestamp? | ✅ nullable | `null` | đặt khi chuyển `reading` lần đầu hoặc phiên đầu tiên |
| `finishedAt` | Timestamp? | ✅ nullable | `null` | bắt buộc khi `status = finished` |
| `abandonedAt` | Timestamp? | ⬜ | | khi `status = abandoned` |
| `currentPage` | int | ✅ | 0 | sách `paper`/`ebook` |
| `rating` | int? | ✅ nullable | `null` | 1–5 |
| `totalReadingSec` | int | ✅ | 0 | cộng cả phiên đọc và phiên nghe của sách này |
| `sessionCount` | int | ✅ | 0 | |
| `lastSessionAt` | Timestamp? | ✅ nullable | `null` | |
| `tagId` | string? | ✅ nullable | `null` | bookmark đang gán (đồng bộ `tags.bookId`); luôn `null` với `audio` |
| `catalogId` | string? | ✅ nullable | `null` | = isbn13 nếu lấy từ catalog |
| `source` | `catalog` \| `google_books` \| `open_library` \| `librivox` \| `local_audio` \| `manual` | ✅ | `manual` | nguồn metadata |
| `audio` | map? | ✅ nullable | `null` | **chỉ khi `format = audio`** — xem dưới |

**`books.audio` (khi `format = audio`):**

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `audio.source` | `librivox` \| `local` | ✅ | |
| `audio.librivoxId` | string? | ✅ nullable | khi `source = librivox` |
| `audio.librivoxUrl` | string? | ⬜ | trang LibriVox (ghi công) |
| `audio.language` | string? | ⬜ | ví dụ `English` (theo LibriVox) |
| `audio.totalDurationSec` | int | ✅ | tổng các track (0 nếu chưa biết) |
| `audio.tracks` | array<map> | ✅ | tối đa ~500 phần tử |
| `audio.tracks[].index` | int | ✅ | 0-based, liên tục |
| `audio.tracks[].title` | string | ✅ | tên chương |
| `audio.tracks[].durationSec` | int? | ✅ nullable | |
| `audio.tracks[].url` | string? | ✅ nullable | https, chỉ `librivox` |
| `audio.tracks[].fileName` | string? | ✅ nullable | chỉ `local` — tên file trong `audio/<bookId>/` |
| `audio.currentTrack` | int | ✅ | 0 |
| `audio.positionSec` | int | ✅ | 0 — vị trí trong track hiện tại |
| `audio.playbackSpeed` | number | ✅ | 1.0 |
| `audio.lastPlayedAt` | Timestamp? | ✅ nullable | |
| `audio.localDeviceId` | string? | ✅ nullable | id cài đặt app (UUID lưu cục bộ) của máy có file — dùng báo "file chỉ có trên thiết bị đã thêm" |

### `users/{uid}/entries/{entryId}`

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `type` | `quote` \| `note` | ✅ | |
| `noteKind` | `during` \| `session_end` \| `final` \| null | ✅ nullable | chỉ với `note`; `null` với `quote` |
| `bookId` | string | ✅ | |
| `bookTitle` | string | ✅ | denormalize để hiển thị/tìm kiếm không cần join |
| `bookAuthors` | string[] | ✅ | denormalize |
| `bookFormat` | string | ✅ | denormalize |
| `content` | string | ✅ | có thể rỗng `""` **chỉ khi** có `audioRef` (đánh dấu nhanh) |
| `contentNorm` | string | ✅ | |
| `reflection` | string? | ✅ nullable | cảm nghĩ kèm quote/đánh dấu |
| `reflectionNorm` | string? | ✅ nullable | |
| `page` | int? | ✅ nullable | sách giấy/ebook |
| `audioRef` | map? | ✅ nullable | sách nói: `{trackIndex: int, trackTitle: string, positionSec: int}` |
| `sessionId` | string? | ✅ nullable | nếu tạo trong phiên |
| `source` | `manual` \| `ocr` \| `audio` | ✅ | |
| `favorite` | bool | ✅ | `false` (P2) |
| `tags` | string[] | ✅ | `[]` (P2) |

> Đổi tên sách → cập nhật `bookTitle` của các entries liên quan bằng `WriteBatch` (≤ 500 doc/batch).

### `users/{uid}/sessions/{sessionId}`

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `kind` | `read` \| `listen` | ✅ | `listen` = phiên nghe sách nói (module AUDIO) |
| `bookId`, `bookTitle` | string | ✅ | |
| `bookFormat` | string | ✅ | |
| `status` | `active` \| `completed` | ✅ | **tối đa 1 phiên `active` cho mỗi user** (cả đọc lẫn nghe) |
| `startedAt` | Timestamp | ✅ | |
| `endedAt` | Timestamp? | ✅ nullable | |
| `lastHeartbeatAt` | Timestamp | ✅ | cập nhật mỗi 60 giây khi phiên chạy — dùng khôi phục sau khi app bị kill |
| `pauses` | array<map> | ✅ | `[]`; phần tử `{start: Timestamp, end: Timestamp?, reason: manual \| away}` (`away` chỉ có ở phiên `read`) |
| `activeSec` | int | ✅ | 0 khi đang chạy; tính khi kết thúc = (endedAt − startedAt) − Σ(pause.end − pause.start) |
| `trigger` | `nfc` \| `manual` \| `player` | ✅ | `player` = bắt đầu do bấm phát |
| `localDate` | string | ✅ | `yyyy-MM-dd` lúc bắt đầu (giờ máy) |
| **Phiên `read`** | | | |
| `startPage`, `endPage` | int? | ✅ nullable | |
| `pagesRead` | int | ✅ | `max(0, endPage − startPage)`, 0 nếu không có |
| `tagId`, `deviceId` | string? | ✅ nullable | |
| **Phiên `listen`** | | | |
| `startTrack`, `startPositionSec` | int? | ✅ nullable | |
| `endTrack`, `endPositionSec` | int? | ✅ nullable | |
| `playbackSpeed` | number? | ✅ nullable | tốc độ lúc kết thúc |

### `users/{uid}/checkins/{yyyy-MM-dd}`

| Field | Kiểu | Bắt buộc | Ghi chú |
|---|---|---|---|
| `date` | string | ✅ | trùng doc id |
| `autoReadSec` | int | ✅ | tổng `activeSec` các phiên `read` hoàn tất trong ngày |
| `autoListenSec` | int | ✅ | tổng `activeSec` các phiên `listen` hoàn tất trong ngày |
| `manualMinutes` | int | ✅ | 0 — từ check-in thủ công |
| `manualPages` | int | ✅ | 0 |
| `bookIds` | string[] | ✅ | sách liên quan trong ngày |
| `note` | string? | ✅ nullable | |
| `qualified` | bool | ✅ | `autoReadSec + autoListenSec ≥ 300` **hoặc** `manualMinutes > 0` **hoặc** `manualPages > 0` |

### `catalog/{isbn13}`

| Field | Kiểu | Ghi chú |
|---|---|---|
| `isbn13` | string | = doc id |
| `isbn10` | string? | |
| `title`, `titleNorm`, `originalTitle`, `authors`, `coverUrl`, `pageCount`, `publisher`, `publishedYear`, `description`, `language` | | như `books` |
| `genreIds` | string[] | gợi ý thể loại khi thêm sách |
| `source` | `google_books` \| `open_library` \| `manual` | |
| `verified` | bool | admin đã kiểm |
| `createdBy`, `updatedBy` | string (uid) | |

> Sách nói LibriVox **không** ghi vào `catalog` (không có ISBN).

### `genres/{genreId}`

`name` (string), `order` (int), `active` (bool). Seed: xem [10-sample-data.md §2](10-sample-data.md#2-thể-loại-seed-genres).

### `tags/{tagId}`

| Field | Kiểu | Ghi chú |
|---|---|---|
| `ownerUid` | string? | `null` = thẻ kho chưa có chủ |
| `bookId` | string? | sách đang gán (trong thư viện của chủ); chỉ sách `paper` |
| `bookTitle` | string? | để admin/đơn hàng hiển thị |
| `label` | string? | tên do user đặt, ví dụ "Bookmark xanh" |
| `source` | `self` \| `stock` \| `order` | |
| `orderId` | string? | |
| `status` | `active` \| `revoked` | Chủ đang hoạt động có thể khôi phục thẻ đã thu hồi về `active` khi chưa gán sách. Thẻ thuộc đơn đã hủy không được khôi phục. |
| `tagUid` | string? | UID phần cứng (hex), tham khảo |
| `createdBy` | string | uid người ghi thẻ |
| `claimedAt` | Timestamp? | |

### `tagOrders/{orderId}`

| Field | Kiểu | Ghi chú |
|---|---|---|
| `code` | string | mã hiển thị `RD-0012` (tăng dần theo `createdAt`, app sinh từ 4 số cuối của timestamp nếu không có bộ đếm) |
| `uid`, `userName`, `userEmail` | string | |
| `items` | array<map> | `{bookId, bookTitle, tagId: string?}` |
| `extraBlank` | int | số bookmark trống đặt thêm |
| `contactName`, `contactPhone`, `address` | string | thông tin giao (mô phỏng) |
| `note` | string? | |
| `status` | `pending` \| `processing` \| `shipped` \| `completed` \| `cancelled` | |
| `history` | array<map> | `{status, at: Timestamp, by: uid, reason?: string}` |
| `handledBy` | string? | uid admin |

### `devices/{deviceId}`

| Field | Kiểu | Ghi chú |
|---|---|---|
| `name` | string | ví dụ "Góc đọc phòng ngủ" |
| `ownerUid` | string? | `null` = chưa liên kết |
| `settings` | map | `awayTimeoutSec` (120, 60–600), `luxThreshold` (50), `readingBrightness` (180, 0–255), `welcomeEnabled` (true). **Nơi lưu duy nhất** của `awayTimeoutSec` — firmware đếm thời gian vắng (04-iot §5.2); `users.settings` không có field này |
| `firmwareVersion` | string? | app cập nhật khi đọc `status` qua MQTT |
| `lastSeenAt` | Timestamp? | app cập nhật khi thấy online |
| `claimedAt` | Timestamp? | |
| `createdBy` | string | admin |

Trạng thái online/presence **không** lưu Firestore — lấy trực tiếp từ MQTT.

---

## 3. Dữ liệu chỉ lưu trên máy (không lên Firestore)

| Khoá / đường dẫn | Nơi lưu | Nội dung | Module |
|---|---|---|---|
| `install_id` | shared_preferences | UUID sinh lần đầu cài app (dùng cho `audio.localDeviceId`) | core |
| `active_session_cache` | shared_preferences | bản sao phiên `active` để khôi phục đồng hồ tức thì | SES |
| `audio_position/<bookId>` | shared_preferences | `{trackIndex, positionSec, savedAt}` mỗi 5 giây | AUDIO |
| `recent_searches` | shared_preferences | 10 truy vấn gần nhất | SRCH |
| `onboarding_done` | shared_preferences | bool | AUTH |
| `<AppDocs>/audio/<bookId>/` | bộ nhớ riêng app | file sách nói của người dùng | AUDIO |
| ảnh chụp OCR | thư mục cache tạm | xoá sau khi lưu quote | QUOTE |

---

## 4. Index tổng hợp (`firebase/firestore.indexes.json`)

| Collection | Field |
|---|---|
| `books` | `status` ASC, `updatedAt` DESC |
| `books` | `format` ASC, `updatedAt` DESC |
| `entries` | `bookId` ASC, `createdAt` DESC |
| `entries` | `type` ASC, `createdAt` DESC |
| `sessions` | `bookId` ASC, `startedAt` DESC |
| `sessions` | `status` ASC, `startedAt` DESC |
| `tags` | `ownerUid` ASC, `createdAt` DESC |
| `tags` | `source` ASC, `ownerUid` ASC, `createdAt` DESC |
| `tagOrders` | `uid` ASC, `createdAt` DESC |
| `tagOrders` | `status` ASC, `createdAt` ASC |
| `devices` | `ownerUid` ASC, `createdAt` DESC |
| `catalog` | `verified` ASC, `updatedAt` DESC |

Firestore báo lỗi "requires an index" kèm link → bấm link tạo index rồi **thêm vào bảng này và file JSON**.

---

## 5. Security Rules (`firebase/firestore.rules`)

Bản nháp — Quân hoàn thiện và kiểm bằng Emulator ở Sprint 1.

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function signedIn() { return request.auth != null; }
    function uid() { return request.auth.uid; }
    function me() { return get(/databases/$(database)/documents/users/$(uid())).data; }
    function isAdmin() { return signedIn() && me().role == 'admin'; }
    function isActive() { return signedIn() && me().status == 'active'; }
    function changed() { return request.resource.data.diff(resource.data).affectedKeys(); }
    function onlyChanges(keys) { return changed().hasOnly(keys); }
    function ownsBook(bookId) {
      return bookId == null
        || exists(/databases/$(database)/documents/users/$(uid())/books/$(bookId));
    }

    // ---------- users ----------
    match /users/{userId} {
      allow get: if signedIn() && (uid() == userId || isAdmin());
      allow list: if isAdmin();
      allow create: if signedIn() && uid() == userId
        && request.resource.data.role == 'user'
        && request.resource.data.status == 'active';
      allow update: if
        (uid() == userId && isActive()
          && !changed().hasAny(['role', 'status', 'statusReason', 'email']))
        || (isAdmin() && uid() != userId
          && onlyChanges(['role', 'status', 'statusReason', 'updatedAt']));
      allow delete: if false;

      // Dữ liệu nhật ký: CHỈ chủ tài khoản. Admin KHÔNG có quyền.
      match /{sub}/{docId} {
        allow read, write: if signedIn() && uid() == userId && isActive();
      }
    }

    // ---------- catalog & genres ----------
    match /catalog/{isbn} {
      allow read: if signedIn();
      allow create: if isActive() && request.resource.data.verified == false;
      allow update, delete: if isAdmin();
    }
    match /genres/{genreId} {
      allow read: if signedIn();
      allow write: if isAdmin();
    }

    // ---------- tags (bookmark NFC) ----------
    match /tags/{tagId} {
      allow get: if signedIn();
      allow list: if isAdmin() || (signedIn() && resource.data.ownerUid == uid());
      allow create: if isAdmin()
        || (isActive()
            && request.resource.data.ownerUid == uid()
            && request.resource.data.source == 'self'
            && ownsBook(request.resource.data.bookId));
      allow update: if isAdmin()
        || (isActive() && resource.data.ownerUid == uid()
            && onlyChanges(['bookId', 'bookTitle', 'label', 'status', 'updatedAt'])
            && ownsBook(request.resource.data.bookId))
        || (isActive() && resource.data.ownerUid == null
            && request.resource.data.ownerUid == uid()
            && onlyChanges(['ownerUid', 'bookId', 'bookTitle', 'status', 'claimedAt', 'updatedAt'])
            && ownsBook(request.resource.data.bookId));
      allow delete: if isAdmin();
    }

    // ---------- tagOrders ----------
    match /tagOrders/{orderId} {
      allow read: if isAdmin() || (signedIn() && resource.data.uid == uid());
      allow create: if isActive()
        && request.resource.data.uid == uid()
        && request.resource.data.status == 'pending';
      allow update: if isAdmin()
        || (isActive() && resource.data.uid == uid()
            && resource.data.status == 'pending'
            && request.resource.data.status == 'cancelled'
            && onlyChanges(['status', 'history', 'updatedAt']));
      allow delete: if false;
    }

    // ---------- devices ----------
    match /devices/{deviceId} {
      allow get: if signedIn();
      allow list: if isAdmin() || (signedIn() && resource.data.ownerUid == uid());
      allow create, delete: if isAdmin();
      allow update: if isAdmin()
        || (isActive() && resource.data.ownerUid == uid()
            && onlyChanges(['name', 'settings', 'ownerUid', 'firmwareVersion', 'lastSeenAt', 'updatedAt'])
            && (request.resource.data.ownerUid == uid() || request.resource.data.ownerUid == null))
        || (isActive() && resource.data.ownerUid == null
            && request.resource.data.ownerUid == uid()
            && onlyChanges(['ownerUid', 'name', 'claimedAt', 'updatedAt']));
    }
  }
}
```

**Giải thích (dùng khi trình bày):**
- `users/{uid}/{sub}/**` chỉ chủ tài khoản đọc/ghi → **admin không đọc được nhật ký** (D10).
- User không tự đổi `role`/`status`; admin không tự khoá/hạ quyền chính mình.
- `tags`/`devices`: `get` theo id cho mọi người đã đăng nhập (id khó đoán, nằm trên thẻ/QR) nhưng `list` chỉ thấy của mình → không dò được thẻ/thiết bị người khác.
- `ownsBook()` ngăn gán bookmark vào sách không thuộc thư viện của mình.
- Tài khoản `locked` không ghi được gì.

**Giới hạn đã biết (ghi vào báo cáo):** thông tin đăng nhập MQTT dùng chung trong app; không vô hiệu hoá được Firebase Auth khi khoá (cần Admin SDK); file sách nói của người dùng không đồng bộ giữa các máy (không dùng Cloud Storage).

## Ghi nhận dữ liệu sổ tay — 19/11/2026

- U14 tiếp tục dùng `entries` cho trích đoạn, ghi chú và dấu mốc sách nói. Nguồn `ocr` được lưu khi có văn bản nhận dạng. Trích đoạn gõ tay sau lỗi nhận dạng dùng `manual`. Android xử lý ảnh trên máy.
- `favorite` là trường bool đã có. Rules cho phép chính chủ tài khoản đang hoạt động cập nhật riêng `favorite` và `updatedAt`. Đọc, sửa nội dung và xóa vẫn áp dụng điều kiện chủ sở hữu đang hoạt động.
- Kiểm tra Firestore Emulator cho phép chính chủ đang hoạt động đổi giá trị bool và từ chối người khác, tài khoản khóa hoặc giá trị sai kiểu.
- Luồng U20/U24 và A07–A09 đọc trạng thái đơn/thẻ hiện có. Số 8/7/1 ở A09 và các mã RD trong ảnh là dữ liệu mẫu đối chiếu.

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

## Dữ liệu U18 và U19 trong Flutter · 19/11/2026

Lịch và cột thời gian dùng bản ghi check-in theo ngày. U19 truyền mã sách tùy chọn vào giao dịch check-in thủ công đang có. U18 lấy số phút đang chạy từ phiên active để hiển thị riêng, tổng giờ đọc/nghe dựa trên lịch sử phiên đã lưu và số sách hoàn thành dựa trên finishedAt của năm đang xem. Việc lưu currentStreak và longestStreak vào hồ sơ theo CHK-05 còn chờ triển khai.

## Xoá phiên đã lưu ở U12 · 19/11/2026

Giao dịch xoá phiên cập nhật tổng thời gian đọc hoặc nghe của hồ sơ, tổng thời gian và số phiên đọc của sách đối với phiên đọc, cùng số phút tự động và điều kiện check-in của ngày nếu bản ghi ngày tồn tại. Số liệu được chặn ở mức 0. Check-in thủ công, sách đã ghi tay vào ngày, ghi chú và trang hiện tại được giữ.

`users/{uid}.lastDeletedSessionId` là trường tuỳ chọn. Firestore Rules dùng ID này để kiểm tra bản ghi phiên bị xoá và các cập nhật số liệu trong cùng giao dịch. Tài liệu cũ tiếp tục đọc được và trường này được thêm ở lần xoá đầu tiên.

## Vị trí nghe, gắn lại file và phiên nghe · 19/11/2026

- SharedPreferences lưu `readora.audio.position/{uid}/{bookId}` với chương, số giây, tốc độ và thời điểm lưu. So thời điểm với `audio.lastPlayedAt` để chọn giá trị mới hơn.
- Gắn lại file cập nhật `audio.tracks`, `audio.localDeviceId`, `audio.totalSec` và `updatedAt` trên sách cũ. `totalSec` là khoá hiện có trong mã lưu Firestore. File được lưu ở thư mục riêng của app và đường dẫn tương đối nằm trong track. Số track giữ nguyên để bảo toàn chỉ số chương trong Sổ tay. Vị trí, tốc độ, trạng thái sách và ID sách được giữ.
- `sessions.bookTotalsApplied` là boolean tuỳ chọn, có giá trị `true` ở các phiên nghe mới đã cộng tổng thời gian và số phiên vào sách. Khi xoá, chỉ những phiên nghe có cờ này mới trừ số liệu sách. Phiên cũ vẫn trừ số liệu hồ sơ và ngày như trước. Trường này dùng trong giao dịch và Firestore Rules. Danh sách index tổng hợp theo §4.

## Streak và trạng thái nhắc check-in · 19/11/2026

Hai trường `users.stats.currentStreak` và `longestStreak` đã có trong schema. App ghi giá trị tuyệt đối từ tập ngày `qualified` trong cùng giao dịch sửa ngày. Firestore Rules chỉ cho tài khoản đang hoạt động ghi cặp số nguyên với `0 ≤ currentStreak ≤ longestStreak`. Giao dịch phiên vẫn kiểm tra các số liệu đọc/nghe và check-in theo luật hiện hành.

Android lưu cục bộ UID đang bật nhắc và ngày đủ điều kiện đã đồng bộ. Công cụ demo tạo bản sao riêng trong bộ nhớ cho U18/U19. Dữ liệu demo được tạo lại hoặc bỏ qua thao tác trên trang debug.

## Bổ sung cho trạng thái, nhãn và xóa sách · 20/11/2026

- Đọc được sách cũ thiếu ngày hoặc cờ xóa. Trường tùy chọn `books.deleting` được bật trước khi xóa dây chuyền. Luồng xóa kiểm tra phiên đang hoạt động của sách; luồng tạo phiên/entry từ chối sách đang xóa.
- Mỗi lần xóa entry trong dây chuyền cập nhật `stats.entryCount` và `lastDeletedBookEntryId` ở profile trong cùng giao dịch. Bước cuối gỡ bookmark, trừ `stats.totalBooks` và `stats.finishedBooks` theo trạng thái đã lưu rồi ghi `lastDeletedBookId`. Các bộ đếm được chặn dưới ở 0. Book/entry cũ chưa được cộng đầy đủ cần đối soát, xem lộ trình.
- `entries.tags` là mảng chuỗi có thể rỗng, tối đa 10 nhãn. Flutter cắt khoảng trắng, chuẩn hóa NFC và bỏ nhãn trùng, tối đa 40 ký tự mỗi nhãn. Rules kiểm tra kiểu mảng/số mục và độ dài tổng. Truy vấn gần đây lưu cục bộ theo UID.

## Bộ đếm thư viện và ghi chú cuối · 20/11/2026

- Profile dùng hai trường tùy chọn `lastCountedBookId` và `lastCountedEntryId` để Rules đối chiếu tài liệu tạo/chuyển trạng thái trong cùng commit. Hai trường chỉ dùng để xác minh giao dịch và được miễn index. `lastDeletedBookEntryId` cũng được dùng khi xóa một mục trực tiếp.
- `totalBooks` tăng khi tạo, giảm khi xóa. `finishedBooks` thay đổi khi hoàn thành hoặc chuyển ngược. `entryCount` tính trích đoạn và ghi chú, bao gồm note cuối sách và cuối phiên. Giá trị giảm được chặn ở 0.
- Note cuối mới có ID `final_{bookId}`. Sách cũ dùng lại note cuối gần nhất nếu chưa có ID cố định. Khi lưu lại từ U08, các note cuối cũ trùng được chuyển thành ghi chú thường, giữ nội dung và số lượng mục. U14 cho sửa nội dung của note cuối hiện có.
- [Công cụ đối soát](../../Readora_firmware/firebase/backfill-library-counts.ps1) dùng truy vấn đếm và điều kiện `updateTime`, mặc định chỉ báo số hồ sơ lệch. Khi triển khai, chuyển app và Rules đồng bộ trước khi chạy đối soát có ghi. Lượt này đã thử đọc, ghi và chạy lặp lại trên emulator. Dữ liệu Firebase thật chưa được đối soát.

## T14 và dữ liệu demo bền · 20/11/2026

- Hàng đợi trên Android dùng readora-outbox-{uid}.json và tệp tạm. Mỗi mục giữ ID, loại sách hoặc entry, dữ liệu và trạng thái lỗi. Bản ghi có ISBN mới dùng ID isbn_{isbn13}. Bản ghi ISBN cũ vẫn được tìm theo trường isbn13 và dùng khi đồng bộ.
- Tạo lại một ID đã có trả về tài liệu hiện hữu, tránh cộng lại totalBooks, finishedBooks và entryCount. Khi ID sách cũ khác ID chờ, các trích đoạn chờ được chuyển sang ID thực trước khi ghi.
- Seed emulator giữ tags, đơn hàng và thiết bị, từ chối thay thư viện có bookmark đang gắn. Seed dùng các collection hiện hành và tính lại stats từ 22 sách, 142 mục, phiên và lịch. Firestore Rules và index không thay đổi trong lượt này.

## Tệp gửi lại lệnh thiết bị · 20/11/2026

Tệp app support `readora-iot-<uid>.json` lưu cấu hình đang chờ theo deviceId và ID phiên đã chuẩn bị publish. App ghi tệp tạm và đổi tên trước khi publish trạng thái chạy. Firestore `devices.settings` tiếp tục là dữ liệu chuẩn, giao thức ghi và schema Firestore giữ các trường đã định nghĩa ở trên.

## Dữ liệu Readora v2

Các document con dưới đây chỉ dùng Firebase Auth và Cloud Firestore. Truy vấn giới hạn theo người đọc và dùng Security Rules kiểm tra quyền ngay tại máy chủ.

| Đường dẫn | Trường và quyền |
|---|---|
| `communityProfiles/{uid}` | `handle`, `name`, `nameNorm`, `bio`, `bioNorm`. Người dùng đăng nhập, đang hoạt động đọc được. Chủ hồ sơ tạo và sửa. |
| `communityProfiles/{uid}/followers/{followerUid}` | `createdAt`. Người theo dõi tạo/xóa quan hệ của mình. Hai tài khoản liên quan đọc trực tiếp. |
| `communityPosts/{postId}` | `authorId`, `authorName`, `visibility` (`public` hoặc `followers`), `kind` (`book`, `quote`, `reflection`), `title`, `titleNorm`, `authors`, `text`, `textNorm`, `book`, `createdAt`. `book` là null hoặc chứa `key`, `isbn`, `format`, `cover` HTTPS. Sửa quyền hoặc xóa bài áp dụng ngay với truy cập mới của bài và những tương tác con. |
| `communityPosts/{postId}/comments/{commentId}` | `authorId`, `authorName`, `text`, `textNorm`, `createdAt`. Quyền đọc và tạo đi qua bài cha. |
| `communityPosts/{postId}/reactions/{uid}` | `createdAt`. Chủ UID tạo, đọc trực tiếp hoặc xóa cảm xúc của mình trong phạm vi quyền bài cha. |
| `familyInvites/{code}` | `parentId`, `parentName`, `childId`, `expiresAt`, `claimedAt`. Mời một tài khoản cụ thể. Máy con đánh dấu đã dùng trong cùng giao dịch tạo liên kết. |
| `familyLinks/{childUid}` | `parentId`, `parentName`, `childName`, `inviteId`, `createdAt`. Mỗi con một liên kết. Hai bên có thể xóa. Danh sách phía phụ huynh lọc theo `parentId`. |
| `familyCorners/{childUid}` | `deviceId`, `assignmentId`, `timeZone`, `claimedAt`. `claimedAt` phải khớp lần nhận thiết bị hiện tại. Tài khoản con gán thiết bị của mình. Gateway đọc bằng token của bên yêu cầu và chỉ trả báo cáo nếu Rules xác nhận quyền. |
| `familyReminders/{childUid}/items/{reminderId}` | `authorId`, `linkId` (null cho lịch riêng), `hour`, `minute`, `days` (bit 0 là thứ Hai), `text`, `textNorm`, `version`, `ackVersion`, `exact`, `updatedAt`. Tác giả quản lý lịch. Máy con chỉ xác nhận phiên bản đã cài của lịch được giao. Lịch của liên kết cũ không còn truy cập được sau khi ngắt. |

Bảng tin lọc `visibility` và sắp xếp `createdAt` giảm dần. Trang tác giả lọc thêm `authorId`. Lịch lọc theo `authorId` và `linkId`. Khi thêm sách từ cộng đồng, dùng mã ISBN hiện có hoặc khóa ổn định từ nguồn bài để cùng một cuốn không được tạo hai lần. Sách mới đi qua transaction hiện có và bắt đầu ở trang 0.

Ebook giữ tệp trong thư mục ứng dụng theo tài khoản. SharedPreferences lưu định danh tệp và vị trí trang/chương/đoạn. Phiên dùng các trường v1, cho phép `kind=listen` với `bookFormat=ebook`, không gửi lệnh thiết bị khi nghe. `startTrack/endTrack` ghi chỉ số trang hoặc chương của ebook và vị trí đoạn vẫn nằm trên máy. Gateway dùng SQLite để lưu lần gán, lượt hiện diện và khoảng thiếu dữ liệu. Bộ đếm lượt và tổng thời gian theo phần giao với ngày địa phương được tính ở gateway.
