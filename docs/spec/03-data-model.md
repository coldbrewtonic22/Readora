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
| `status` | `active` \| `revoked` | |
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
