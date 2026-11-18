# 07 — Lộ trình, kiểm thử, demo & rủi ro

> Cập nhật **thứ Tư 18/11/2026**. Báo cáo tiến độ 1: **thứ Tư 25/11**. Nghiệm thu: **thứ Hai 14/12**. Phân công chi tiết từng người: [11-team-assignments.md](11-team-assignments.md).

## 1. Định nghĩa "Xong" (Definition of Done)

Một yêu cầu chỉ xong khi:
1. Mọi AC trong [01-features.md](01-features.md) đạt trên **máy Android thật**.
2. Code theo khuôn [02-architecture.md](02-architecture.md) và đúng chữ ký [09-module-contracts.md](09-module-contracts.md); `flutter analyze` không warning; `flutter test` xanh.
3. Giao diện khớp Figma; chỉ dùng theme token và component chung.
4. PR được người review (11 §2) duyệt và merge vào `main`.
5. Đổi dữ liệu → [03-data-model.md](03-data-model.md) + rules + index đã cập nhật cùng PR.

## 2. Kế hoạch theo sprint

### Sprint 0 — 11/11 → 17/11: Nền móng *(đã qua — phần chưa xong dồn sang đầu Sprint 1)*

| Ai | Việc | Trạng thái cần kiểm |
|---|---|---|
| Cả nhóm | Cài Flutter SDK + Android Studio + extension VSCode; chạy app mẫu trên máy thật; học Dart/Flutter/Riverpod cơ bản | Ai cũng chạy được |
| Claude Chat | Cover + Design System + U · Reading + U · Home & Library | ✅ Đã có trong Figma (Design System cần sửa chèn khung) |
| Quân | Repo GitHub, Firebase, khung Flutter, POC NFC + OCR | Hoàn tất trước **20/11** |
| Lộc | Mua linh kiện, POC firmware | |
| Huy | Khảo sát Google Books với ISBN sách mẫu | |
| Nhi | `normalizeVi` + `search()` + hàm thống kê + unit test | Hoàn tất trước **20/11** |

### Sprint 1 — 18/11 → 24/11: Khung chạy được + POC sách nói

| Ai | Việc |
|---|---|
| **Claude Chat** | Sửa Design System; cập nhật dữ liệu mẫu theo [10-sample-data.md](10-sample-data.md) ở 2 trang đã làm; dựng **U · Audiobook**, C · Auth, U · Notebook & Search, U · Stats & Check-in (ưu tiên các trang cần cho báo cáo 25/11) |
| **Quân** | Khung app (đến 20/11); AUTH-01→05; redirect theo role; Rules v1 + test Emulator; LOOKUP-01→04; `EntriesRepository` (23/11) |
| **Huy** | `BooksRepository` (22/11); seed `genres`; U02, U06, U07 bản đầu |
| **Lộc** | Firmware v1; `MqttService` + màn debug; `computeActiveSec` + test; `SessionsRepository` gồm `startListen` (24/11) |
| **Nhi** | Hoàn tất search/stats thuần (20/11); **POC sách nói** ([08 §10](08-audiobook.md#10-poc-sprint-1-nhi--trước-2411)) |
| **24/11** | Cả nhóm chuẩn bị báo cáo 1 |

### 🏁 Báo cáo tiến độ 1 — 25/11

1. Spec (`docs/`), kiến trúc, mô hình dữ liệu, thiết kế IoT, **thiết kế tính năng sách nói**, phân công.
2. Figma: Design System + các trang đã xong (tối thiểu U · Reading, U · Home & Library, U · Audiobook, C · Auth).
3. Demo: đăng nhập + điều hướng theo role; thêm sách bằng quét ISBN; chạm thẻ NFC mở app; OCR một trang; ESP32 → MQTT → app; **phát một chương LibriVox ở chế độ nền**.
4. Kết quả POC (OCR tiếng Việt, khảo sát Google Books, LibriVox) và kế hoạch còn lại.

### Sprint 2 — 25/11 → 01/12: Tính năng lõi

| Ai | Việc |
|---|---|
| **Claude Chat** | Hoàn tất mọi trang Figma còn lại (U · Bookmarks & Devices, U · Profile & Settings, A · Admin) trước **28/11** |
| **Huy** | BOOK-07→10 (U01, U03, U04 có Sách nói, lọc), CHK-01→05 (`CheckinService` 27/11, U19) |
| **Quân** | QUOTE-01→03 (U13, U14), NFC-01→06, NFC-09 (U09, U20–U22) |
| **Lộc** | SES-01→06, SES-08 (U10–U12), NOTE-01→04 |
| **Nhi** | SRCH-01→05, 09 (U15–U17); AUDIO-01→06, 08, 09 (U29–U31); AUDIO-10 `ListeningSessionTracker` |

### Sprint 3 — 02/12 → 08/12: Tích hợp & quản trị

| Ai | Việc |
|---|---|
| **Lộc** | IOT-06→09 (U25, U26), SES-04, SES-07, A10–A11, hộp thiết bị |
| **Quân** | ADMIN-02, 03, 05, 06 (A02–A05, A07–A09), NFC-07, 08 (U23, U24), Rules bản cuối |
| **Huy** | U08, U07 biến thể sách nói, U27, U28, A06, hoàn thiện U01 |
| **Nhi** | STAT-01→09 (U18), A01, AUDIO-03 (U32), AUDIO-07, 11→14, công cụ seed demo, SRCH-06→07 |
| **08/12** | **Đóng băng tính năng** — sau ngày này chỉ sửa lỗi |

### Ổn định — 09/12 → 13/12

| Ngày | Việc |
|---|---|
| 09/12 | Kiểm thử chéo theo §5 (Huy → module Nhi, Nhi → Huy, Lộc → Quân, Quân → Lộc); ghi lỗi vào GitHub Issues |
| 10/12 | Sửa lỗi P0; viết báo cáo cuối kỳ |
| 11/12 | Sửa lỗi còn lại; slide; build APK release |
| 12/12 | Tài khoản demo + seed dữ liệu; thu âm file sách nói tiếng Việt cho demo; tập dượt lần 1 với phần cứng |
| 13/12 | Tập dượt lần 2; **quay video demo dự phòng** |
| **14/12** | 🏁 **Nghiệm thu** |

## 3. Nếu bị trễ — thứ tự cắt bỏ

1. **P2:** CHK-06, QUOTE-05, NOTE-05, STAT-07, SRCH-08, IOT-04, AUTH-07.
2. **P1 ít ảnh hưởng demo:** SRCH-06/07, STAT-06, SES-09, AUDIO-07 (hẹn giờ tắt), AUDIO-13 (mini player), ADMIN-03.
3. **P1 còn lại:** NFC-07, NFC-08 (dịch vụ bookmark), ADMIN-05/06, SES-07.
4. **Không cắt:** chạm bookmark → phiên đọc → tự tạm dừng → kết thúc; OCR; tìm kiếm không dấu; thống kê tháng/quý; phân quyền + khoá user; **sách nói: LibriVox + file từ máy + đánh dấu theo mốc + phiên nghe** (nhiệm vụ giảng viên giao thêm).

## 4. Học Flutter nhanh

- Bắt đầu từ phần **Dart thuần** của module mình (model, logic, test) rồi mới tới widget.
- Giao CodeX theo mã yêu cầu ([11 §5.1](11-team-assignments.md#51-giao-việc-cho-codex)), sau đó **đọc hiểu từng dòng** trước khi merge.
- Hot reload (`r`) và Flutter DevTools để xem UI và state.

## 5. Kiểm thử & nghiệm thu nội bộ

### 5.1 Tự động

`flutter test` xanh trước khi merge. Danh sách unit test bắt buộc: [02-architecture.md §13](02-architecture.md#13-kiểm-thử).

### 5.2 Checklist thủ công

| # | Kịch bản | Mong đợi | Module |
|---|---|---|---|
| T1 | User A tạo tài khoản, đăng xuất, đăng nhập User B | B không thấy dữ liệu A; trình phát dừng | AUTH |
| T2 | Admin khoá B khi B đang mở app | B thấy C06 ≤ 5 giây | AUTH |
| T3 | Quét ISBN sách có trên Google Books | Form điền sẵn ≤ 3 giây | LOOKUP |
| T4 | Ghi bookmark mới, tắt app, chạm thẻ | App mở, U09 đúng sách | NFC |
| T5 | Chạm bookmark của tài khoản khác | "Bookmark thuộc tài khoản khác" | NFC |
| T6 | Phiên đọc: tạm dừng tay, rời góc đọc, quay lại, kết thúc | `activeSec` đúng AC SES | SES/IOT |
| T7 | Kill app giữa phiên đọc, mở lại | Đồng hồ khôi phục đúng | SES |
| T8 | Rút điện ESP32 giữa phiên | App báo offline, phiên vẫn chạy thủ công | IOT |
| T9 | OCR trang sách tiếng Việt | Chọn dòng, sửa, lưu quote | QUOTE |
| T10 | Tìm `hanh phuc` | Ra *Đêm trắng*, tô đúng "hạnh phúc" | SRCH |
| T11 | Seed dữ liệu demo | Biểu đồ 2026 tháng `1,2,1,1,1,0,2,1,1,1,1,0`, quý `4,2,4,2` | STAT |
| T12 | Check-in tay hôm qua và hôm nay | Streak tăng đúng | CHK |
| T13 | Đặt đơn bookmark → admin ghi thẻ → user chạm | Dùng được ngay, đúng sách | NFC/ADMIN |
| T14 | Chế độ máy bay: thêm sách, quote | Lưu được, đồng bộ khi có mạng | chung |
| T15 | Admin đọc `users/{B}/entries` (Emulator) | Bị từ chối | Rules |
| T16 | Tìm *War and Peace* trên LibriVox → thêm → phát | Có tiếng ≤ 3 giây (4G) | AUDIO |
| T17 | Đang nghe → tắt màn hình 5 phút → điều khiển từ màn hình khoá | Vẫn phát, điều khiển được | AUDIO |
| T18 | Thêm 3 file mp3 từ máy, sắp xếp lại → phát nối tiếp | Đúng thứ tự chương | AUDIO |
| T19 | Đánh dấu tại một mốc → mở Sổ tay → chạm chip | Phát đúng mốc (−3 giây) | AUDIO/SRCH |
| T20 | Nghe 6 phút → tạm dừng 20 phút → mở app | 1 phiên `listen` hoàn tất ≈ 6 phút; hôm nay qualified | AUDIO/CHK |
| T21 | Đang phát LibriVox → tắt mạng | "Mất kết nối. Đã giữ vị trí nghe." | AUDIO |
| T22 | Đang có phiên đọc → bấm phát sách nói | Hỏi kết thúc phiên đọc trước | SES/AUDIO |

## 6. Kịch bản demo nghiệm thu (~14 phút)

| Bước | Người trình bày | Nội dung |
|---|---|---|
| 1 | Quân | Bài toán, kiến trúc, phân quyền. Đăng nhập tài khoản User (Lan Chi, đã seed) |
| 2 | Huy | Trang chủ, thư viện 22 cuốn, lọc định dạng/thể loại, xem theo tác giả (Dostoevsky · 4). Thêm sách bằng quét ISBN |
| 3 | Quân | Ghi bookmark mới cho sách vừa thêm |
| 4 | Lộc | Bước vào góc đọc → đèn chào. Chạm bookmark → app mở → bắt đầu phiên → đèn chế độ đọc |
| 5 | Quân | Trong phiên: chụp trang → OCR → lưu trích đoạn kèm cảm nghĩ |
| 6 | Lộc | Rời góc đọc → tự tạm dừng → quay lại → tự tiếp tục. Kết thúc, nhập trang cuối, cảm nghĩ sau phiên |
| 7 | Huy | Check-in tự động, streak, lịch. Đánh dấu một sách đọc xong → sao + cảm nghĩ cuối |
| 8 | **Nhi** | **Sách nói:** tìm *White Nights* trên LibriVox → thêm → phát; tắt màn hình vẫn nghe; đánh dấu một mốc kèm cảm nghĩ; mở file tiếng Việt nhóm tự thu (U32) |
| 9 | Nhi | Tìm `hanh phuc` → tô sáng; chạm chip mốc sách nói → phát đúng chỗ. Dashboard: tháng/quý, Đọc/Nghe, streak, tốc độ |
| 10 | Quân | Chuyển Admin: khoá/mở người dùng, danh mục, xử lý đơn bookmark (ghi thẻ) |
| 11 | Lộc · Nhi | Quản lý thiết bị (online, thử đèn) · Tổng quan hệ thống |

**Chuẩn bị:** `awayTimeoutSec = 60`; hotspot điện thoại; 2 điện thoại (User + Admin); thẻ NFC dự phòng; tai nghe/loa Bluetooth cho phần sách nói; file mp3 tiếng Việt đã thêm sẵn; video dự phòng; `FakeMqttService`.

## 7. Rủi ro

| Rủi ro | Khả năng | Ảnh hưởng | Giảm thiểu |
|---|---|---|---|
| Nhóm chưa quen Flutter | Cao | Cao | Khuôn code + interface cố định (09), CodeX theo spec, bắt đầu bằng Dart thuần |
| Thêm tính năng sách nói làm quá tải | Trung bình | Cao | Giao Nhi (ít việc nhất); dùng lại SES; cắt AUDIO-07/13 nếu trễ |
| API LibriVox không ổn định / định dạng lạ | Trung bình | Trung bình | POC tuần này; chuẩn hoá + fallback RSS; demo có file tiếng Việt tự thu dự phòng |
| `just_audio_background` xung đột `MainActivity` (NFC MethodChannel) | Trung bình | Trung bình | POC sớm; nếu xung đột, chuyển MethodChannel vào `AudioServiceActivity` |
| OCR tiếng Việt sai dấu | Trung bình | Trung bình | POC; luôn có bước sửa tay |
| Google Books thiếu sách tiếng Việt | Cao | Thấp | OpenLibrary → nhập tay → catalog admin hiệu chỉnh |
| WiFi trường chặn MQTT/TLS | Cao | Cao | Hotspot; video; FakeMqttService |
| LD2410C báo sai | Trung bình | Trung bình | Chỉnh độ nhạy, hướng radar, `awayTimeoutSec` |
| Linh kiện chậm/hỏng | Thấp | Cao | Mua dư, PIR dự phòng |
| Security Rules sai | Trung bình | Cao | Test Emulator từ Sprint 1 |
| Xung đột code | Trung bình | Trung bình | Feature-first, PR nhỏ, interface ở 09 |
| Mockup chậm hơn code | Trung bình | Trung bình | Claude Chat ưu tiên trang theo sprint ở §2; code dùng MOCKUP-SPEC khi chưa có frame |
