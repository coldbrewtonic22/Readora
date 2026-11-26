# 08 — Sách nói (AUDIO) (Nhi)

> Tính năng bổ sung theo yêu cầu giảng viên (18/11/2026). Đọc [SPEC.md](../SPEC.md) trước. Yêu cầu có mã `AUDIO-xx` nằm ở [01-features.md §13](01-features.md#13-audio--sách-nói-nhi). Màn hình U29–U32 ở [06-screens.md](06-screens.md). Interface code ở [09-module-contracts.md](09-module-contracts.md).

## 1. Phạm vi đã chốt

| Mã PA | Nội dung | Trạng thái |
|---|---|---|
| **A** | Trình nghe sách nói trong app, phát **file của người dùng** (mp3/m4a/m4b/aac/ogg/wav) lưu trên máy | ✅ Làm |
| **B** | Tìm và **phát trực tuyến** sách nói miền công cộng từ **LibriVox** | ✅ Làm |
| **C** | **Đánh dấu theo mốc thời gian** khi đang nghe → lưu thành entry trong Sổ tay; chạm entry → phát lại đúng đoạn | ✅ Làm |
| D | Góc đọc IoT điều khiển sách nói (tự tạm dừng khi rời góc đọc, chế độ đèn "đang nghe") | ❌ **Bỏ** — người dùng thường vừa nghe vừa làm việc khác, không ngồi trong góc đọc |
| E | Máy đọc to sổ tay (TTS) | ❌ **Bỏ** — không cần thiết |

**Hệ quả của việc bỏ D:** thiết bị ESP32 **không biết** gì về sách nói. Phiên nghe **không** publish MQTT, **không** tự tạm dừng theo `presence`. Không sửa firmware cho tính năng này.

## 2. Trải nghiệm người dùng

```
Thêm sách nói (U04 → lựa chọn "Sách nói")
├─ Tìm trên LibriVox (U29) → chọn → xem chi tiết (tên, tác giả, ngôn ngữ, tổng thời lượng, số chương)
│                         → [Thêm vào thư viện]  → books (format = audio, audio.source = librivox)
└─ Chọn file từ máy (U32) → chọn 1..n file → sắp xếp thứ tự chương → nhập tên/tác giả/bìa (tuỳ chọn)
                          → [Lưu]                → copy file vào bộ nhớ riêng của app
                                                 → books (format = audio, audio.source = local)

Nghe (U30 – Trình phát)
├─ ▶ Phát  → (chưa có phiên) tạo phiên kind = listen
├─ ⏸ Tạm dừng → phiên ghi một lần tạm dừng; tạm dừng ≥ 15 phút → phiên tự kết thúc tại thời điểm tạm dừng
├─ Tua −10s / +30s · tốc độ 0.75×…2× · hẹn giờ tắt · danh sách chương (U31)
├─ [Đánh dấu] → sheet: mốc "Chương 3 · 12:45", trích đoạn nghe được (tuỳ chọn), cảm nghĩ (tuỳ chọn) → entry có audioRef
└─ Hết sách → phiên kết thúc, hỏi "Đánh dấu là đã đọc xong?" → U08 (đánh giá + cảm nghĩ cuối)

Ra khỏi U30: Mini player hiện trên các màn có thanh điều hướng (trừ khi đang có phiên đọc — phiên đọc được ưu tiên, xem 06-screens §1); điều khiển được trên màn hình khoá / thông báo.
Sổ tay: entry có audioRef hiện chip "▶ Chương 3 · 12:45" → chạm → mở U30 tại đúng mốc.
```

## 3. Nguồn sách nói

### 3.1 File của người dùng (`audio.source = local`)

- Chọn file bằng `file_picker` (cho chọn nhiều, lọc phần mở rộng: `mp3, m4a, m4b, aac, ogg, wav`).
- **Copy** từng file vào thư mục riêng của app: `<ApplicationDocumentsDirectory>/audio/<bookId>/<index>_<tên file đã làm sạch>` (dùng `path_provider`). Không giữ đường dẫn gốc vì URI do hệ thống trả về có thể hết hạn.
- Mỗi file = một **track** (chương). File `.m4b` một khối được coi là **1 track** (không đọc chapter marker bên trong — ngoài phạm vi).
- Thời lượng mỗi track: đọc bằng `just_audio` (`setFilePath` → `duration`) khi thêm.
- Firestore chỉ lưu **metadata** (tên track, thời lượng, tên file). File **chỉ có trên máy đã thêm**. Mở sách này trên máy khác → hiện "File sách nói chỉ có trên thiết bị đã thêm" và nút "Chọn lại file".
- Dung lượng: cảnh báo nếu tổng > 500 MB; không chặn.
- Xoá sách → xoá thư mục `audio/<bookId>/`.

### 3.2 LibriVox (`audio.source = librivox`)

LibriVox là kho sách nói **miền công cộng** do tình nguyện viên thu âm, miễn phí, không cần API key. File MP3 nằm trên archive.org. Gần như toàn bộ là **tiếng Anh** — ghi rõ trong UI.

**Endpoint (cần POC xác nhận ở Sprint 1 — API chỉ có tài liệu không chính thức):**

```
GET https://librivox.org/api/feed/audiobooks/?format=json&extended=1&limit=20&title=^<từ khoá>
GET https://librivox.org/api/feed/audiobooks/?format=json&extended=1&limit=20&author=<họ tác giả>
GET https://librivox.org/api/feed/audiobooks/?format=json&extended=1&id=<librivoxId>
```

- `title=^war` = tên **bắt đầu bằng** "war". Từ khoá phải URL-encode.
- Tìm theo tên đầy đủ của tác giả. Nếu LibriVox trả 404, thử lại với họ ở cuối truy vấn và lọc theo tên đầy đủ để tránh trả sách của người khác cùng họ.
- Trường dùng: `id`, `title`, `authors[].first_name/last_name`, `language`, `totaltimesecs`, `num_sections`, `sections[]` (`section_number`, `title`, `listen_url`, `playtime` giây), `url_librivox`, `url_rss`.
- **Các điểm lạ đã biết — bắt buộc xử lý:**
  1. `sections` có thể là **object (map)** thay vì mảng → chuẩn hoá thành list, sắp theo `section_number`.
  2. `num_sections` có thể = 0 dù có chương → luôn đếm theo `sections` thực tế.
  3. `sections` rỗng hoặc `listen_url` rỗng → **dự phòng**: tải `url_rss` (RSS), lấy `enclosure url` của từng `item`.
  4. `listen_url` thường là `http://` → **đổi thành `https://`** (Android chặn HTTP thường theo mặc định). Không bật `usesCleartextTraffic`.
  5. `playtime` có thể là chuỗi → parse an toàn; thiếu thì để `null`, lấy thời lượng khi phát.
- Không có ảnh bìa ổn định → dùng **BookCover tự vẽ**.
- Kết quả tìm kiếm hiển thị: tên, tác giả, ngôn ngữ, tổng thời lượng (`hh giờ mm phút`), số chương. Có dòng ghi công: "Sách nói từ LibriVox — miền công cộng".
- Chỉ **phát trực tuyến** (không tải về). Mất mạng → báo lỗi rõ, giữ vị trí đang nghe.
- Mặc định gợi ý tìm theo tên gốc tiếng Anh. Ví dụ trong dữ liệu mẫu: *War and Peace*, *Crime and Punishment*, *The Brothers Karamazov*, *The Idiot*, *White Nights*, *Wuthering Heights*, *Nobody's Boy* (bản dịch tiếng Anh của *Không gia đình*).

## 4. Trình phát

### 4.1 Thư viện

- `just_audio` (phát) + `just_audio_background` (phát nền, thông báo media, điều khiển màn hình khoá, tai nghe Bluetooth).
- Khởi tạo `JustAudioBackground.init(androidNotificationChannelId: 'com.readora.app.audio', androidNotificationChannelName: 'Sách nói', androidNotificationOngoing: true)` trong `main()` **trước** `runApp`.
- Toàn app chỉ có **một** `AudioPlayer` (provider `audioPlayerProvider`, keepAlive).
- Playlist: `ConcatenatingAudioSource` gồm các track; mỗi `AudioSource` gắn `MediaItem(id: '<bookId>#<index>', title: <tên chương>, album: <tên sách>, artist: <tác giả>)`.
- Manifest: theo hướng dẫn của `just_audio_background` (service `AudioService`, receiver media button, quyền `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK`).

### 4.2 Điều khiển

| Điều khiển | Hành vi |
|---|---|
| Phát / Tạm dừng | Nút lớn giữa |
| Tua lùi 10 giây / tới 30 giây | Hai nút hai bên (`replay_10` / `forward_30` — Material Symbols không có `replay_15`) |
| Thanh tua | Kéo trong chương hiện tại; hiển thị `mm:ss` / `hh:mm:ss` |
| Chương trước / sau | Trong sheet U31 và nút nhỏ |
| Tốc độ | 0.75 · 1.0 · 1.25 · 1.5 · 1.75 · 2.0 — lưu theo sách (`audio.playbackSpeed`) |
| Hẹn giờ tắt | Tắt · 15 · 30 · 45 · 60 phút · Hết chương này. Khi hết giờ: giảm âm lượng dần 5 giây rồi tạm dừng |
| Đánh dấu | Mở sheet đánh dấu (§5) — **tự tạm dừng** khi mở sheet, phát tiếp khi đóng |
| Tai nghe rút ra | Tự tạm dừng (hành vi mặc định `just_audio` + `audio_session` "becoming noisy") |
| Cuộc gọi đến / app khác phát âm thanh | Tạm dừng theo audio focus |

### 4.3 Lưu vị trí nghe

- Ghi **cục bộ** (`shared_preferences`) mỗi 5 giây khi đang phát: `{bookId, trackIndex, positionSec}`.
- Ghi **Firestore** (`books.audio.currentTrack`, `books.audio.positionSec`, `books.audio.lastPlayedAt`) khi: tạm dừng, đổi chương, đóng trình phát, mỗi 60 giây khi đang phát. (Tiết kiệm lượt ghi của gói Spark.)
- Mở lại sách → phát tiếp từ vị trí mới nhất (so sánh `lastPlayedAt` cục bộ và Firestore, lấy cái mới hơn).
- Tiến độ sách = (tổng thời lượng các chương đã qua + `positionSec`) / `totalDurationSec`. Hiển thị dạng `%` và "còn 7 giờ 12 phút".

## 5. Đánh dấu theo mốc thời gian (PA C)

- Sheet đánh dấu (biến thể của U14, chế độ âm thanh):
  - Dòng mốc (chỉ đọc): **"Chương 3 · 12:45"** kèm nút ▶ nghe lại 10 giây trước mốc.
  - Ô "Câu bạn nghe được" (tuỳ chọn) → `content`.
  - Ô "Cảm nghĩ" (tuỳ chọn) → `reflection`.
  - Chọn loại: **Trích đoạn** (mặc định) / Ghi chú.
- Lưu entry: `type = quote` (hoặc `note` với `noteKind = during`), `audioRef = {trackIndex, trackTitle, positionSec}`, `source = audio`, `sessionId` = phiên nghe hiện tại.
- Cho phép lưu khi cả `content` và `reflection` trống (đánh dấu nhanh). Khi đó hiển thị thay thế: "Đánh dấu tại Chương 3 · 12:45".
- Mọi nơi hiển thị entry (U07 tab Sổ tay, U15, U16, U17) hiện chip **▶ Chương 3 · 12:45**; chạm chip → mở U30, nhảy tới `trackIndex`, `positionSec − 3 giây`, phát.
- Entry có `audioRef` vẫn được tìm kiếm như entry thường (theo `content`, `reflection`, tên sách, tên chương).

## 6. Phiên nghe & thống kê

Dùng **chung** `SessionRepository` của module SES (Lộc) với `kind = listen`. Nhi viết `ListeningSessionTracker` lắng nghe trạng thái trình phát và gọi repository.

| Sự kiện trình phát | Hành động với phiên |
|---|---|
| Bắt đầu phát, chưa có phiên `active` | Tạo phiên `kind = listen`, `trigger = player`, `startTrack`, `startPositionSec` |
| Bắt đầu phát, đang có phiên **đọc** (`kind = read`) `active` | Hỏi: "Bạn đang đọc *X*. Kết thúc phiên đọc và bắt đầu nghe?" — Có → kết thúc phiên đọc (mở U11) rồi phát; Không → không phát |
| Bắt đầu phát, đang có phiên **nghe sách khác** `active` | Kết thúc phiên cũ (không hỏi), tạo phiên mới |
| Tạm dừng | Thêm `pauses[] {start, reason: manual}` |
| Phát lại khi đang tạm dừng < 15 phút | Đóng lần tạm dừng (`end`) |
| Tạm dừng ≥ 15 phút (kiểm khi app quay lại hoặc khi bấm phát) | Kết thúc phiên tại `endedAt = pause.start`; nếu bấm phát → tạo phiên mới |
| Hẹn giờ tắt kích hoạt | Như tạm dừng |
| Hết chương cuối | Kết thúc phiên; hỏi đánh dấu đọc xong |
| Đóng app khi đang phát | Âm thanh vẫn phát (phát nền); phiên vẫn `active` |
| App bị hệ thống kill | Lần mở sau: phiên `active` quá 15 phút không có cập nhật vị trí → kết thúc tại `lastHeartbeatAt` |

- `activeSec` = thời gian **thực** nghe (đồng hồ treo tường, không nhân tốc độ).
- Phiên nghe < 60 giây khi kết thúc → **tự huỷ, không hỏi** (khác phiên đọc).
- Kết thúc phiên nghe → cập nhật `books.totalReadingSec`, `sessionCount`, `lastSessionAt`; cộng `checkins/{ngày}.autoListenSec`; gọi CHK-01 (tổng đọc + nghe ≥ 5 phút → ngày được tính streak).
- Phiên nghe **không** publish MQTT và **không** tự tạm dừng theo cảm biến.
- Thống kê (STAT): thời gian theo ngày/tuần chia **Đọc / Nghe**; thẻ "Giờ nghe năm nay"; tốc độ đọc (trang/giờ) **loại trừ** phiên nghe.

## 7. Liên quan module khác

| Module | Thay đổi |
|---|---|
| BOOK (Huy) | U04 thêm lựa chọn "Sách nói"; U07 biến thể sách nói (tiến độ theo thời lượng, nút "Nghe tiếp", tab Chương); lọc định dạng "Sách nói" |
| SES (Lộc) | Thêm `kind`, các trường audio, `lastHeartbeatAt`; U12 hiện biểu tượng tai nghe cho phiên nghe |
| CHK (Huy) | `checkins` tách `autoReadSec` / `autoListenSec` |
| QUOTE/NOTE (Quân/Lộc) | Entry có `audioRef`, `source = audio` |
| SRCH (Nhi) | Hiển thị chip mốc thời gian trong kết quả |
| STAT (Nhi) | Tách Đọc / Nghe |
| NFC (Quân) | Không đổi. Bookmark chỉ gán cho sách `paper` (sách nói không có bản giấy) — U22 lọc bỏ sách `audio` |
| IOT (Lộc) | **Không đổi** |

## 8. Màn hình

| ID | Tên | Ghi chú |
|---|---|---|
| U29 | Khám phá sách nói (LibriVox) | Ô tìm (theo tên/tác giả), gợi ý sẵn 7 tác phẩm cổ điển (10-sample-data §7), danh sách kết quả, chạm → sheet chi tiết + [Thêm vào thư viện] |
| U30 | Trình phát sách nói | Nền `--night` như U10 (cùng "góc đọc ban đêm"). Bìa L ở giữa, tên sách, tên chương, thanh tua, hàng điều khiển, hàng phụ: tốc độ · hẹn giờ · danh sách chương · Đánh dấu. Trạng thái: đang phát · tạm dừng · đang tải (buffering) · lỗi mạng · file không có trên máy này |
| U31 | Chương & hẹn giờ (bottom sheet) | Tab Chương (danh sách, chương đang nghe tô sáng, thời lượng từng chương, chương đã nghe xong có dấu ✓) / Tab Hẹn giờ |
| U32 | Thêm sách nói từ máy | Chọn file → danh sách track kéo thả sắp xếp, đổi tên chương → tên sách, tác giả, thể loại → Lưu. Trạng thái đang copy file |

Mini player: cùng khung với Mini session bar — thay LED Ring bằng **BookCover XS** (32×48) + tên sách + "Chương 3 · 12:45" + nút phát/tạm dừng (hình tròn 40, vùng chạm 48). Hiện ở đâu và khi nào: [06-screens.md §1](06-screens.md#1-bản-đồ-điều-hướng) — thứ tự ưu tiên **phiên đọc đang chạy > sách nói đang mở**, chỉ trên màn có thanh điều hướng.

## 9. Gói phụ thuộc thêm

`just_audio`, `just_audio_background`, `audio_session`, `file_picker`, `path_provider`.

## 10. POC (Sprint 1, Nhi — trước 24/11)

1. Gọi API LibriVox cho *War and Peace* và *White Nights*: in ra số chương, `listen_url` (đã đổi https), thời lượng. Ghi lại trường hợp `sections` là map/rỗng.
2. Phát 1 chương LibriVox bằng `just_audio`, tắt màn hình → vẫn phát, có điều khiển trên màn hình khoá.
3. Chọn 2 file mp3 trên máy → copy vào thư mục app → phát nối tiếp.
4. Đo: thời gian từ bấm phát đến có tiếng (mạng 4G) — mục tiêu ≤ 3 giây.

## 11. Ghi chú bản quyền & demo

- LibriVox: miền công cộng tại Mỹ; phát trực tuyến từ nguồn chính thức → an toàn cho demo.
- File của người dùng: người dùng chịu trách nhiệm; app không chia sẻ, không tải lên cloud.
- **Demo tiếng Việt:** nhóm tự thu âm đọc vài trang *Không gia đình* (bản **tự dịch** từ nguyên tác tiếng Pháp *Sans famille*, miền công cộng), xuất mp3, thêm qua U32.

## Ghi nhận U14, U15 và U16 — 19/11/2026

Từ U30, nút đánh dấu mở sheet U14 trên trình phát và giữ mốc tại lúc mở. “Nghe lại 10 giây” tua trên chương hiện tại. Sổ tay và chi tiết hiển thị chip mốc với nội dung trống hoặc có chữ. Chạm chip đưa đến chương tương ứng và lùi tối đa 3 giây so với mốc. Ảnh sheet dùng ngữ cảnh trình phát mô phỏng. Tua và phát lại trên Android thật cần kiểm tra trước nghiệm thu.

## Triển khai U29–U32 · 19/11/2026

- U29 dùng tên trong §7 của spec dữ liệu mẫu để gọi LibriVox, ưu tiên mục khớp tên, lọc trùng theo librivoxId và đánh dấu mục đã có. Sheet hiển thị ngôn ngữ, thời lượng theo chương, số chương và ba chương đầu. Kết quả thử nghiệm dùng MockClient.
- U30 dùng nền đêm và BookCover chung, có vòng tải ở nút phát, thử lại khi tải hoặc đang phát lỗi, và trạng thái thiếu file kèm lối vào U32. Lối này nhập file vào một sách mới. Việc gắn lại file cho sách cũ cần cơ chế lưu và quyền cập nhật dữ liệu riêng.
- U31 ghi nhớ lựa chọn hẹn giờ đang bật trong trình phát. Bộ hẹn giờ có cơ chế giảm âm 5 giây và khôi phục âm lượng khi kết thúc hoặc hủy. Dấu hoàn thành theo sự kiện phát hết chương trong lượt mở hiện tại. Chưa xác minh việc giảm âm và phát nền trên Android thật.
- U32 chọn file đúng định dạng, sắp lại thứ tự, đổi tên chương, chọn thể loại và hiện số file đã sao chép. Dùng thư mục riêng theo mã nhập hiện có để lưu file. Widget test xác nhận tiến độ và dữ liệu chuyển vào repository mô phỏng.

## Trình phát khi khoá hoặc đổi tài khoản · 19/11/2026

Cơ chế AUTH-05 tách việc giải phóng trình phát tại máy khỏi thao tác dừng phiên nghe thông thường. Khi mất quyền hoặc đổi UID, app huỷ timer và luồng theo dõi cũ, xoá tham chiếu sách/phiên trên máy và giải phóng AudioPlayer. Trình phát mới chờ dọn xong trình phát cũ trước khi mở nguồn. Nếu thao tác bắt đầu phiên đã chờ Firestore, kết quả tới sau khi mất quyền không được dùng để bật âm thanh.

## Chuyển từ nghe sang đọc · 19/11/2026

Sau khi người dùng xác nhận chuyển từ phiên nghe sang đọc, app dừng trình phát và ghi kết thúc phiên nghe trước khi khởi tạo phiên đọc. Nếu phiên nghe trên Firestore vẫn đang chạy và không có trình phát đang giữ phiên đó, app kết thúc phiên bằng vị trí nghe đã lưu của sách nếu có. Tổng phút nghe và check-in của phiên đã lưu được giữ.

## Hoàn thiện nhóm U29–U32 · 19/11/2026

- LibriVox dùng `sections` dạng danh sách hoặc map. Khi thiếu link chương, app đọc `item/enclosure` từ RSS và chuyển URL chương sang HTTPS. Khi tìm tên chính xác trả 404, app thử dạng tiền tố của LibriVox. Khi RSS lỗi, giữ các chương hợp lệ nhận từ API. [Tài liệu API LibriVox](https://librivox.org/api/info)
- App lưu vị trí cục bộ mỗi 5 giây khi phát. Bản Firestore được cập nhật mỗi 60 giây, khi tạm dừng, đổi chương hoặc rời U30. Mở lại so thời gian lưu trước khi chọn chương và vị trí.
- Tạm dừng 15 phút kết thúc phiên tại thời điểm tạm dừng. Phát tiếp mở phiên mới. Trường hợp app khởi động lại với phiên quá hạn dùng heartbeat cuối. Phiên nghe dưới 60 giây tiếp tục bị loại theo §6.
- Chạm mốc Sổ tay mở U30, lùi 3 giây trong đúng chương (tối thiểu 0), rồi phát. Nếu đang đọc, app hỏi xác nhận và mở U11 để lưu phiên đọc trước. Phát hết chương cuối kết thúc phiên và đề nghị mở màn đánh dấu đọc xong.
- U32 gắn file vào chính sách cũ khi xuất phát từ thông báo thiếu file. Người dùng chọn đủ file và sắp xếp theo thứ tự chương. Vị trí hiện tại, mốc ghi, tên chương và trạng thái sách được giữ. Tệp mới dùng thư mục riêng theo mã nhập hiện có.

## Xóa sách nói từ thư viện · 20/11/2026

U07 dừng sách nói được chọn nếu đang mở trước khi xác nhận xóa dữ liệu. File do app nhập được xóa trên máy hiện đang sở hữu bản sao. Dữ liệu đang xóa có thể được xử lý tiếp sau gián đoạn. Cần kiểm chứng trên Android thật với file đã nhập.

## Kiểm tra luồng sách nói · 20/11/2026

- LibriVox trả HTTP 404 khi tìm tác giả `Jane Austen` và có kết quả khi tìm `Austen`. Test hồi quy kiểm tra nhánh tìm lại và lọc đúng tác giả.
- Trên Android Emulator với Firebase Emulator, tìm `Pride and Prejudice`, thêm vào thư viện và phát chương đầu từ LibriVox. U31 hiển thị 37 chương và chuyển được sang mục chương thứ hai.
- U32 chọn một file WAV 70 giây trong Downloads, lưu sách và phát file đã sao chép. Android báo trình phát đang chạy và vị trí nghe tăng.
- `flutter analyze --no-pub` hoàn tất với 0 lỗi phân tích. Toàn bộ 92 test Flutter đạt. Điều khiển ở màn hình khoá và nghe qua loa vẫn cần nghiệm thu trên điện thoại thật.

## Phát sách nói ở chế độ đọc thử · 20/11/2026

Bản đọc thử phát LibriVox và file đã nhập bằng trình phát của Android. Tiến độ nghe được lưu trên máy. Bản đọc thử bỏ qua tạo phiên nghe và đồng bộ tiến độ lên Firebase. Bản đăng nhập thật tiếp tục ghi phiên nghe bằng Firebase theo mục 6.

Test hồi quy tái hiện lỗi truy cập repository Firebase trong nhánh Phát ở chế độ đọc thử. Sau khi sửa, test xác nhận phát, tạm dừng và lưu vị trí cục bộ. Flutter analyze hoàn tất với 0 lỗi phân tích và 93 test Flutter đạt.

Đã thử chính APK demo ARM64 với cuốn *Pride and Prejudice* của Jane Austen trên Pixel_10_2. Android xác nhận AudioTrack hoạt động cho luồng LibriVox và file MP3 phần chương 1–3 đã nhập. File dài 18:52. Cần xác nhận tiếng qua loa trên điện thoại thật. [Nguồn LibriVox](https://librivox.org/pride-and-prejudice-by-jane-austen/)

## Ổn định trình phát Android · 24/11/2026

- **AUDIO-03/04** U32 chỉ lưu mục sách sau khi sao chép và đóng mọi file. U30 kiểm tra đường dẫn trong bộ nhớ riêng trước khi nạp và báo thiếu nội dung bằng thông báo trong app nếu sách chưa có chương.
- **AUDIO-04/08** U30 và U31 đổi chương qua cùng một bộ điều khiển. Bộ điều khiển kiểm tra chỉ số và xử lý lỗi từ trình phát. Chỉ ghi vị trí khi chỉ số khớp và trình phát đã sẵn sàng. Các lần bấm tua liên tiếp trong 120 ms được gộp và vị trí được giới hạn ở đầu và cuối chương.
- **AUDIO-05** Bản release ngày 22/11 thiếu tài nguyên biểu tượng media trong bảng tài nguyên APK. Android giữ biểu tượng thông báo và nút media qua cấu hình Gradle. App yêu cầu quyền thông báo lúc bắt đầu nghe trên Android 13 trở lên và truyền thông tin chương, tên sách, tác giả và ảnh bìa khi có cho phiên media.
- **Kiểm thử** Flutter analyze báo 0 issues và 104 test đạt, gồm chuyển chương khi trình phát báo lỗi, lưu tiến độ qua trạng thái đệm, mở sách thiếu nguồn và tua liên tiếp. Cần xác nhận thông báo, chuyển chương và độ trễ tua trên Samsung Note 10 Lite.

## Danh sách gợi ý khi LibriVox gián đoạn · 25/11/2026

- U29 dựng bảy mục gợi ý từ `app/assets/audio/librivox_suggestions.json`, gồm ID LibriVox, tác giả, ngôn ngữ và danh sách chương. Các ID 722, 755, 743, 3142, 4419, 911 và 3581 lấy từ bản sao công khai, đã đối chiếu 288 tên tệp MP3 với metadata Internet Archive. Mục *War and Peace* là *Book 01: 1805*, mục *Idiot* là *Part 01 and 02*. File JSON chỉ chứa metadata. Phát âm thanh vẫn cần truy cập Internet Archive. [Bản sao API](https://meta.audiosilo.app/docs/api/#librivox) · [Bộ sưu tập bản thu](https://archive.org/details/librivoxaudio)
- Tìm theo tên hoặc tác giả vẫn gọi API LibriVox. Khi yêu cầu thất bại, U29 hiện thông báo danh mục gián đoạn cùng nút Thử lại và hiển thị kết quả khớp trong bảy mục gợi ý. Khi U29 vừa mở, danh sách gợi ý có sẵn ngay từ asset.
- Ba yêu cầu chẩn đoán trực tiếp tới LibriVox trả HTTP 522. Đã kiểm tra ba link chương đầu qua HTTPS và nhận HTTP 200 với kiểu nội dung `audio/mpeg`. [Ý nghĩa HTTP 522](https://developers.cloudflare.com/support/troubleshooting/http-status-codes/cloudflare-5xx-errors/error-522/)
