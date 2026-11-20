# 07 — Lộ trình, kiểm thử, demo & rủi ro

> Cập nhật **thứ Tư 18/11/2026**. Báo cáo tiến độ 1: **thứ Tư 25/11**. Nghiệm thu: **thứ Hai 14/12**. Phân công chi tiết từng người: [11-team-assignments.md](11-team-assignments.md).

## 1. Định nghĩa "Xong" (Definition of Done)

Một yêu cầu chỉ xong khi:
1. Mọi AC trong [01-features.md](01-features.md) đạt trên **máy Android thật**.
2. Code theo khuôn [02-architecture.md](02-architecture.md) và đúng chữ ký [09-module-contracts.md](09-module-contracts.md); `flutter analyze` không warning; `flutter test` xanh.
3. Giao diện dùng theme token và component chung. Mỗi lượt build hoặc sửa UI đối chiếu frame Figma trước khi code và so lại ảnh Flutter sau khi sửa ở cùng kích thước, dữ liệu và trạng thái. Lưu mã frame và ảnh Figma, Flutter trước (nếu có) và Flutter sau. Nếu chưa mở được frame hoặc chưa có ảnh xuất để so, ghi rõ đang chờ đối chiếu. Xem [quy trình Figma → Flutter](../FIGMA-REFERENCE.md#quy-trình-figma--flutter).
4. PR được người review (11 §2) duyệt và merge vào `main`.
5. Đổi dữ liệu → [03-data-model.md](03-data-model.md) + rules + index đã cập nhật cùng PR.
6. Mỗi lượt build ghi kết quả vào từng file spec liên quan, gồm mã tính năng hoặc màn hình, phần đã sửa, cách kiểm thử và phần còn mở. Với UI, ghi mã frame, liên kết bộ ảnh và các điểm còn lệch trong spec màn hình hoặc module tương ứng.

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

## Nhật ký build Flutter — 19/11/2026

| Lượt | Ảnh 360 × 800 | APK debug |
|---|---|---|
| U01, U10–U12 | [6 bộ đối chiếu](../../Readora_firmware/app/build/figma-review/Readora-Figma-U01-U10-U12.zip) | [APK U01/U10–U12](../../Readora_firmware/app/build/readora-figma-u01-u10-u12-debug.apk) |
| U20, U21, U24, A07–A09 | [12 bộ đối chiếu](../../Readora_firmware/app/build/bookmark-review/Readora-Figma-Bookmark.zip) | [APK bookmark](../../Readora_firmware/app/build/readora-figma-bookmarks-debug.apk) |
| U13–U17 | [Bộ đối chiếu sổ tay và tìm kiếm](../../Readora_firmware/app/build/notebook-review/Readora-Figma-U13-U17.zip) | [APK U13–U17](../../Readora_firmware/app/build/readora-figma-u13-u17-debug.apk) |

Các file build liên kết ở trên nằm trong thư mục build cục bộ của Readora. Dữ liệu ảnh là dữ liệu mẫu. APK U13–U17 dùng cấu hình Firebase Emulator cho Android Emulator. Kiểm thử OCR thực tế, NFC vật lý, IoT và phát sách nói trên thiết bị nằm ở lượt kiểm tra phần cứng.

- **Kiểm tra U13–U17:** 15 test của app và 11 lượt dựng giao diện. Lượt mô phỏng kiểm tra chọn/bỏ chọn dòng OCR, chuyển dữ liệu sang form, mở bộ lọc U17, tab Sổ tay ở U16 và dữ liệu gửi sang Android Sharesheet. Firestore Emulator pass bốn ca kiểm tra quyền yêu thích.
- **Bản debug có sẵn trước các lượt đối chiếu:** [APK tích hợp](../../Readora_firmware/app/build/readora-integrated-debug.apk), [APK A07](../../Readora_firmware/app/build/readora-a07-emulator.apk), [APK A09](../../Readora_firmware/app/build/readora-a09-emulator.apk).

## Lượt đối chiếu U22–U23 — 19/11/2026

U22 đã chỉnh bìa sách, trạng thái đang gán và nhãn bookmark từ đơn đang giao. Luồng chọn sách tiếp tục chỉ nhận sách giấy và ưu tiên nhóm đang đọc. U23 đã chỉnh bìa, checkbox chọn nhiều và khoảng cuộn form người nhận. Địa chỉ dùng ô hai dòng có thể cuộn khi nội dung dài hơn. Gửi yêu cầu tiếp tục dùng mã yêu cầu ổn định để thử lại.

Ba frame Figma dùng làm chuẩn là U22 74:21, U23 79:178 và U23 người nhận 79:262. Dữ liệu U23 minh họa lúc tạo RD-0009, khi Why We Sleep chưa có bookmark. Ảnh và thao tác dựng bằng widget test có dữ liệu mô phỏng.

- [Ảnh Figma · trước · sau](../../Readora_firmware/app/build/order-review/Readora-Figma-U22-U23.zip)
- [APK debug Android Emulator](../../Readora_firmware/app/build/readora-figma-u22-u23-debug.apk)
- Kiểm tra thực tế đổi liên kết bookmark và gửi đơn với Firestore/Android cần thực hiện trong lượt thử tích hợp.

Kiểm tra lượt U22–U23 đạt 15 test app và 3 lượt dựng ảnh 360 × 800. Flutter analyze không báo lỗi. Ảnh dùng dữ liệu mẫu và thao tác gán/gửi đơn trên dữ liệu thật còn ở lượt kiểm thử tích hợp.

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

## Bản build U09, U18 và U19 · 19/11/2026

Bản debug dùng cấu hình Firebase Emulator (`10.0.2.2`, Auth 9099 và Firestore 8080). Flutter Analyze sạch và 31 bài test đạt. Dữ liệu fixture kiểm tra điều hướng U09 đúng sách, check-in thủ công gửi đúng số phút và sách đã chọn, bộ lọc thời gian và số sách hoàn thành ở U18. Kiểm thử ghi và đồng bộ Firestore từ Android Emulator, chạm NFC vật lý và đối chiếu trực tiếp Figma tiếp tục ở lượt tích hợp.

- [APK debug U09, U18 và U19](../../Readora_firmware/app/build/readora-u09-u18-u19-debug.apk)
- [Log Flutter test](../../Readora_firmware/app/build/reading-review/tests.log)

## Bản build U25–U32 · 19/11/2026

Flutter Analyze sạch, 32 bài Flutter test đạt, gồm 12 ca U25–U32. Widget test dùng dữ liệu giả lập để rà điều hướng U25–U28, lệnh đèn, chi tiết và trạng thái tìm LibriVox, trình phát và nút thử lại, lựa chọn hẹn giờ, sắp thứ tự/đổi tên chương, thể loại và tiến độ nhập file. APK debug dùng cấu hình Firebase Emulator. Kiểm tra trên Android thật còn gồm quyền camera và QR, kết nối MQTT/ESP32, phát LibriVox thật ở nền, và âm thanh/metadata file thật.

- [APK debug U25–U32](../../Readora_firmware/app/build/readora-u25-u32-debug.apk)
- [Ảnh Flutter trước và sau](../../Readora_firmware/app/build/device-audio-review/Readora-U25-U32-Flutter.zip)
- [Log Flutter test](../../Readora_firmware/app/build/device-audio-review/tests.log)

## Bản build C06 và A03 · 19/11/2026

Flutter Analyze sạch, 39 bài Flutter test đạt gồm 7 ca tài khoản. Ca khoá, đăng xuất, đổi UID và khoá khi phiên nghe đang khởi tạo dùng trình phát mô phỏng. Firebase Emulator xác minh bốn ca: từ chối lý do trống; người bị khoá đọc được lý do; ghi trong trạng thái khoá bị chặn; mở khoá khôi phục quyền ghi. Các ca chạy trong project demo riêng. Kiểm tra âm thanh và thông báo phát nền trên Android thật, cùng thời gian xuất hiện C06 từ hai thiết bị, vẫn còn mở.

- [APK debug Firebase Emulator](../../Readora_firmware/app/build/readora-c06-a03-debug.apk)
- [Ảnh Figma · Flutter trước · Flutter sau](../../Readora_firmware/app/build/account-lock-review/Readora-C06-A03-Figma-Flutter.zip)
- [Log Flutter test](../../Readora_firmware/app/build/account-lock-review/tests.log)
- [Log Firebase Emulator](../../Readora_firmware/app/build/account-lock-review/emulator.log)

## Bản build U09–U12 · 19/11/2026

Flutter Analyze sạch. 46 Flutter test đạt, gồm 7 ca nhóm phiên đọc. Firebase Emulator đạt 3 ca xoá phiên: chặn xoá riêng lẻ, trừ số liệu phiên đọc trong cùng giao dịch và giữ check-in thủ công sau khi xoá phiên nghe. Đã build và kiểm tra chữ ký APK debug.

Kiểm thử trực tiếp thẻ NFC và nút trên thông báo nền Android, gồm xử lý khi cấp hoặc từ chối quyền thông báo, vẫn cần thực hiện. Firestore Rules mới đã chạy trên Emulator và còn chờ triển khai lên Firebase thật.

- [APK debug dùng Firebase Emulator](../../Readora_firmware/app/build/readora-u09-u12-debug.apk)
- [Ảnh Figma · Flutter trước · Flutter sau](../../Readora_firmware/app/build/session-flow-review/Readora-U09-U12-Figma-Flutter.zip)
- [Kết quả Flutter test](../../Readora_firmware/app/build/session-flow-review/tests-final.log)

## Bản build U29–U32 · 19/11/2026

Flutter Analyze sạch và 56 Flutter test đạt. Firebase Emulator kiểm tra bảy ca. Các ca mới gồm gắn file giữ tiến độ, từ chối sửa sai số chương hoặc tiến độ trong thao tác gắn file, lưu phiên nghe cùng số liệu và xoá phiên nghe có bảo toàn số liệu. Các test Flutter dùng trình phát, giờ, LibriVox và bộ lưu tệp mô phỏng. Bộ đối chiếu có 27 ảnh 360 × 800 từ Figma và hai lượt Flutter.

Android Emulator của máy báo thiếu executable ở chế độ headless và thiếu thư viện GLES khi thử chế độ Qt ẩn. Xác minh media controls, audio focus, chọn file Android thật, RSS bằng XML parser Android và phát nền trên thiết bị vẫn còn mở. Firestore Rules đã thử trên Emulator và còn chờ triển khai lên Firebase thật.

- [Ảnh Figma · Flutter trước · Flutter sau](../../Readora_firmware/app/build/audiobook-flow-review/Readora-U29-U32-Figma-Flutter.zip)
- [APK debug dùng Firebase Emulator](../../Readora_firmware/app/build/readora-u29-u32-debug.apk)
- [Kết quả Flutter test](../../Readora_firmware/app/build/audiobook-flow-review/tests-delivery.log)

## Bản build U18, U19 và U28 · 19/11/2026

Flutter Analyze sạch và 61 Flutter test đạt, gồm đổi năm, check-in tay, lưu công tắc nhắc và mở demo. Firebase Emulator kiểm tra 12 ca, gồm ghi streak khi check-in tay, phiên nghe đủ sáu phút, xoá phiên, từ chối đổi số liệu ngoài phạm vi và từ chối tài khoản đã khoá. Rules mới được thử trên Emulator và còn chờ triển khai lên Firebase thật. APK debug đã xác minh chữ ký. Smoke test JVM trên class Kotlin đạt các ca 21:00 theo giờ máy, bỏ qua ngày đã check-in, bỏ qua báo thức cũ và chuyển múi giờ mùa hè.

Cần kiểm thử thông báo thực tế lúc 21:00, quyền thông báo, trạng thái tiết kiệm pin, khởi động lại và mở U19 khi chạm thông báo trên Android. Nếu check-in ở thiết bị khác lúc app đã tắt, lịch cục bộ dùng trạng thái đồng bộ gần nhất của thiết bị này.

- [Flutter test](../../Readora_firmware/app/build/progress-flow-review/tests-verified.log)
- [Bộ ảnh đối chiếu Figma và Flutter](../../Readora_firmware/app/build/progress-flow-review/Readora-U18-U19-U28-Figma-Flutter.zip)
- [APK debug Firebase Emulator](../../Readora_firmware/app/build/readora-u18-u19-u28-debug.apk)

## Đối chiếu toàn bộ project · 20/11/2026

Đã rà các trang Auth, Home & Library, Reading, Notebook & Search, Stats, Bookmarks & Devices, Profile & Settings, Audiobook và Admin trong file Figma. Đối chiếu danh mục 49 màn C01–C06, U01–U32, A01–A11 với spec, route hoặc màn/sheet Flutter. Kiểm tra nội dung thiết kế trực tiếp ở 10 frame của lượt này. Danh mục màn hình đã có đường vào trong mã; lỗi hành vi, phụ thuộc thật và biến thể giao diện theo danh sách dưới đây.

| Ưu tiên | Hạng mục | Bằng chứng và tiêu chí để chốt |
| --- | --- | --- |
| P0 | Cấu hình nghiệm thu Android, quyền truy cập và bảo mật MQTT | APK hiện tại trỏ Firebase Emulator. Cần kiểm thử Google Sign-In trên Android, T1/T2/T15 với Rules/index đúng môi trường và dùng broker phân quyền theo thiết bị. App MQTT hiện nhận một bộ cấu hình xác thực lúc build. Kiểm tra hai tài khoản thật sự bị giới hạn theo quyền trên topic; admin chỉ được thấy status và gửi lệnh cho phép. |
| P0 | Đồng bộ dữ liệu sách, sổ tay và số tổng hợp | Việc xóa trừ giá trị đã lưu. Đường thêm sách, đánh dấu hoàn thành, tạo/xóa entry thường chưa cập nhật đồng nhất `totalBooks/finishedBooks/entryCount`. Cần cập nhật tham chiếu dữ liệu cũ, đối soát các bộ đếm khi ghi và sau xóa. A01 đang đếm số bản ghi danh mục thay vì tổng sách người dùng trong mẫu. |
| P0 | Hoàn thành BOOK-02/03 và NOTE-03 | Bắt đầu phiên đầu chưa tự chuyển sách `want` sang `reading` và ghi ngày bắt đầu. U08 đang tạo ID ghi chú mới mỗi lần lưu cảm nghĩ cuối; cần chỉ một note cuối cho mỗi sách, mở lại để sửa. U06 còn thiếu chỉnh ngày ngay trong form; hiện sửa ngày qua U07. |
| P0 | T14 lưu ngoại tuyến | Thêm sách và quote vẫn đi qua Firestore transaction đọc từ server. Cần lưu/vào hàng đợi khi mất mạng, đồng bộ một lần khi có mạng, xử lý ISBN trùng và xác thực tài khoản trước khi ghi. |
| P0 | Kiểm thử trên Android và góc đọc thật | T3 ISBN, T4/T5/T13 NFC user–admin, T6–T8 ESP32 và khôi phục phiên, T9 OCR ảnh tiếng Việt, T16–T22 nghe/nền/file/cạnh tranh phiên. Bổ sung đổi Wi-Fi, thử sai mật khẩu, giữ nút, khởi động lại, hai ngưỡng BH1750, LWT và kiểm tra báo thức check-in 21:00. |
| P1 | Khớp yêu cầu MQTT và firmware | ESP32 đang dùng PubSubClient gửi status/presence/light state ở QoS 0; spec yêu cầu QoS 1. Bổ sung cảnh báo LED đỏ khi mất MQTT quá 60 giây và xác nhận trên broker. A10/A11 đang lấy phiên bản firmware từ bản ghi thiết bị; đối chiếu với `status.fw` từ ESP32. |
| P1–P2 | Dữ liệu demo và rà giao diện còn lại | Seed U28 hiện dùng dữ liệu preview độc lập. Chốt lại chênh lệch với yêu cầu seed tài khoản demo ở 10-sample-data §9. Rà Figma–Flutter 360 × 800 cho các biến thể theo §5 của 06-screens, nhất là loading, lỗi mạng và trạng thái rỗng; dùng cùng fixture 10-sample-data để kiểm số liệu. |

Thứ tự đề xuất cho lượt build tiếp theo là hoàn thiện tính nhất quán dữ liệu sách/sổ tay và T14, song song chuẩn bị cấu hình nghiệm thu. Sau đó kiểm tra quyền truy cập và chạy T1–T22 trên bộ thiết bị thật trước khi chốt APK báo cáo.

### Kết quả kiểm thử lượt 20/11/2026

| Phần | Kết quả |
| --- | --- |
| Flutter | 71 test qua, `flutter analyze` không báo lỗi. Đã kiểm tra luồng chuyển ngược trạng thái và ngày, nhãn ở U15/U16, tìm có kết quả U17 và điều hướng U25/U26/A10/A11. |
| Firebase Emulator | 15 phép thử Rules qua, gồm quyền tài khoản bị khóa, ngày không hợp lệ, nhãn entry và xóa dây chuyền có gỡ bookmark. |
| ESP32 | PlatformIO `esp32dev` build thành công. Test C++ cục bộ về logic hiện diện và phiên đọc qua. Portal, nút 5 giây, BH1750 và thử đèn cần chạy trên bo thật. |
| Android | APK debug dùng Firebase Emulator qua `10.0.2.2`. Android Emulator tại máy hiện thiếu chương trình headless và báo lỗi renderer GLES `swiftshader` ở chế độ ẩn, nên lần này chưa chạy smoke test APK trên máy ảo. |
| Ảnh đối chiếu | 10 frame Figma, 11 ảnh Flutter mới 360 × 800 gồm sheet trạng thái U07, 8 ảnh Flutter trước và ảnh tổng hợp. Fixture Flutter có khác dữ liệu mẫu ở một số màn. |

### Dấu vết checklist nghiệm thu

- T1/T2 có widget test chặn tài khoản và dừng trình phát. T15 và các giao dịch trên emulator cần xác nhận lại cùng môi trường triển khai.
- T3–T9 và T13 có màn hoặc luồng giả lập. Camera, NFC và ESP32 cần kiểm thử phần cứng cùng thiết bị thật.
- T10–T12 có test tìm kiếm, số liệu demo và check-in tự động/thủ công. Đối soát dữ liệu tài khoản sau đồng bộ trong lượt tích hợp.
- T14 còn thiếu cách ghi khi ngoại tuyến. T16–T22 có test trình phát hoặc tình huống mô phỏng ở các lượt trước; vẫn cần nghe trên Android, đổi mạng và xác nhận điều khiển nền.

## Lượt tính nhất quán dữ liệu sách và sổ tay · 20/11/2026

Đã xử lý các mục bộ đếm, ngày đọc U06, ngày phiên đầu, chỉnh ghi chú cuối U08 và số tổng hợp A01 trong bảng rà tổng. Có công cụ backfill cho hồ sơ cũ. APK debug dùng Firebase Emulator. Lượt kế tiếp là T14 lưu ngoại tuyến. Triển khai Rules/index và backfill cho dữ liệu thật thuộc lượt nghiệm thu trên môi trường đích.

- Flutter test qua 74 ca. U06 mở bộ chọn ngày, U08 mở lại cảm nghĩ đã lưu, A01 hiện 85 sách với fixture.
- Firebase Emulator qua 20 nhóm kiểm tra Rules, gồm từ chối ghi lệch bộ đếm và từ chối tạo note cuối trùng. Công cụ đối soát vượt qua thử dry-run, áp dụng với hồ sơ cũ và chạy lặp lại.
- [Bộ ảnh Figma và Flutter 360 × 800](../../Readora_firmware/app/build/library-consistency/Readora-Figma-Flutter-U06-U08-A01.zip) có ảnh trước của U06/U08 và ảnh mới của U06/U08/A01. [APK debug đã xác minh chữ ký](../../Readora_firmware/app/build/readora-library-consistency-debug.apk).

## Lượt T14, MQTT, firmware, release và seed U28 · 20/11/2026

- Hoàn tất mã T14 cho sách mới và trích đoạn gõ tay/OCR, gồm hàng đợi theo UID, trạng thái chờ/lỗi, gửi lại an toàn và gộp ISBN.
- Thêm gateway IoT và ACL mẫu, firmware QoS 1 và giao diện trạng thái kết nối lại/firmware từ thiết bị.
- Thêm nhận diện Google cho C03 và đường build ký khóa release. Bản release QA không chứa thông tin Firebase thật.
- Seed U28 ghi vào tài khoản demo chỉ định trên Firebase Emulator. Bộ duyệt tự động từ chối phương án nới Rules để seed hoặc xóa hàng loạt, vì sẽ cấp quyền ghi đè bền vững. Triển khai trên Firebase thật cần project demo và phạm vi cấp quyền riêng.

Các hạng mục nghiệm thu trên Android/ESP32 thật, OAuth Google của nhóm và broker đích cần môi trường tương ứng.

### Kết quả kiểm thử và bản build

Flutter analyze sạch, 79 Flutter test qua. Test gồm hàng đợi qua khởi động lại, gộp ISBN, gửi lại cùng ID và xác nhận hai lần ở U28. Bốn test gateway qua. Test tích hợp Auth/Firestore Emulator xác nhận người dùng được cấp quyền, Admin, tài khoản khóa và thu hồi liên kết. Seed chạy hai lần vẫn có 22 sách, 142 mục và streak 12/21. Firmware ESP32 build và test logic C++ qua. Bản biên dịch riêng với cấu hình MQTT giả xác nhận liên kết ESP-MQTT và dùng 78,5% phân vùng chương trình. Bản debug trỏ Firebase Emulator, bản release QA ARM64 dùng khóa ký cục bộ. Cả hai APK đã qua apksigner verify.

- [APK debug Firebase Emulator](../../Readora_firmware/app/build/readora-five-debug.apk)
- [APK release QA ARM64](../../Readora_firmware/app/build/readora-five-qa-release.apk)
- [Ảnh đối chiếu Figma/Flutter 360 × 800](../../Readora_firmware/app/build/five-deliverables/Readora-Figma-Flutter-Five-Deliverables.zip)

APK QA xác minh quy trình đóng gói và ký. Lượt chạy trên Android thật cần kiểm tra chế độ máy bay, tài khoản Google của nhóm và broker/ESP32 đích.

## Kiểm thử tổng thể sau năm nhóm · 20/11/2026

Lượt này kiểm kê 49 mã màn theo Figma, spec và đường vào Flutter. Đối chiếu 9 frame trực tiếp. Sửa C01 gồm splash Android, U01 người dùng mới, A01 và A06. Sửa đăng ký mới mở stream phiên trước hồ sơ, hiện diện chưa nhận bị hiểu nhầm là vắng, chọn góc đọc khi danh sách tải chậm và gửi lại trạng thái phiên khi MQTT kết nối lại.

| Phạm vi | Kết quả |
| --- | --- |
| Flutter | `flutter analyze` sạch, 82 test qua. Gồm các luồng tài khoản/đổi phiên, đọc/nghe, thư viện, sổ tay/tìm kiếm, NFC/đơn với mô phỏng, IoT và seed. A01 và A06 đã thử ở rộng 320 dp và hệ số chữ 1,35. |
| Android Emulator + Firebase Emulator | T1 đăng ký tài khoản thứ hai và xác nhận không thấy sổ tay của người dùng thứ nhất. Dừng trình phát khi chuyển tài khoản có widget test. T2 khóa tài khoản đang mở và hiện lý do trên C06. T14 bật chế độ máy bay để lưu sách ISBN và quote, dừng/mở app, rồi bật mạng. Firestore trước đồng bộ là 0/0, sau đồng bộ đúng 1 sách, 1 quote liên kết và cả hai bộ đếm bằng 1. U01 mở được U25. A06 seed từ APK tạo đúng 13 thể loại theo thứ tự 1–13. |
| Firestore và seed U28 | T15 từ chối cả Admin và tài khoản khác đọc private entries. Seed hai lần trên tài khoản Emulator riêng giữ đúng 22 sách, 142 mục sổ tay và streak 12/21. |
| IoT | 5 test gateway qua, gồm phân biệt trạng thái chưa nhận với vắng. Kiểm thử với Auth và Firestore Emulator qua các tình huống chủ thiết bị, Admin, khóa và thu hồi. PlatformIO `esp32dev` build thành công, test C++ bộ lọc hiện diện và trạng thái đọc qua. |
| Đóng gói | APK debug chạy với Firebase Emulator. Release QA ARM64 ký bằng khóa QA cục bộ. |

### Phần còn cần build hoặc nghiệm thu sau lượt kiểm thử tổng thể

Tình trạng mới hơn của hai hạng mục IoT và release ở mục cuối trang và trong [spec triển khai](12-release.md).

1. **P0 IoT.** Hoàn thiện gửi lại cấu hình U26 đã lưu lúc ESP32 offline và đồng bộ lệnh kết thúc khi đường MQTT gián đoạn. Triển khai gateway HTTPS, xác nhận ACL topic của broker đích theo từng bo, kiểm tải lượng truy vấn từ gateway rồi thử QoS, Wi-Fi, LED và cảm biến trên bo thật.
2. **P0 Android release.** Chỉ định Firebase đích, áp dụng Rules/index và kiểm số liệu hồ sơ trước backfill. Cấu hình Google OAuth với chứng chỉ ký của nhóm, sau đó test đăng nhập Google trên APK release có cấu hình đích.
3. **P0/P1 nghiệm thu Android thật.** Chạy T3, T4/T5, T6–T9 và T13 trên điện thoại, thẻ NFC và ESP32. Rà lại OCR tiếng Việt, quét ISBN, thông báo đọc và nhắc check-in 21:00. Chạy T16–T22 cho audio file, LibriVox, màn hình khóa và mất mạng. Các tương tác điều hướng hoặc nhiều trạng thái đã có widget test.
4. **Demo theo nhu cầu báo cáo.** U28 đã có đầu ra trên Firebase Emulator. Seed trên Firebase thật cần project demo riêng và quyền giới hạn cho tài khoản được chỉ định.

- [APK debug](../../Readora_firmware/app/build/total-qa/Readora-QA-Debug.apk) · [APK release QA ARM64](../../Readora_firmware/app/build/total-qa/Readora-QA-Release-ARM64.apk)
- [Ảnh trước/sau, Figma và kiểm thử Android](../../Readora_firmware/app/build/total-qa/Readora-QA-Figma-Android.zip)
- [Log Flutter](../../Readora_firmware/app/build/total-qa/flutter-test.log) · [Tích hợp Firebase](../../Readora_firmware/app/build/total-qa/firebase-integration.log) · [PlatformIO](../../Readora_firmware/app/build/total-qa/firmware-build.log)

## Build đồng bộ IoT và chuẩn bị release · 20/11/2026

Đã bổ sung gửi bù U26 và lệnh kết thúc phiên, firmware 1.0.2, gateway giữ cấu hình QoS 1 và đối chiếu phiên active. Kiểm thử cục bộ gồm 85 test Flutter, broker Mosquitto TLS với hai client mô phỏng, Auth/Firestore Emulator và biên dịch ESP32. Firebase đích, Google thật, máy chủ gateway, broker và bo thật được để lại tới lượt nhóm cung cấp môi trường.

Xem [spec cấu hình và nghiệm thu](12-release.md). [APK debug](../../Readora_firmware/app/build/iot-release/Readora-IoT-Debug.apk) · [APK QA ARM64](../../Readora_firmware/app/build/iot-release/Readora-IoT-QA-ARM64.apk).

## Tách cấu trúc mã theo phân công · 20/11/2026

Đưa các màn và phần dữ liệu về module phụ trách. U18, U19, A01, A06, hồ sơ, cài đặt và tra cứu ISBN có đường dẫn riêng. Các thư viện phiên đọc, sổ tay và sách nói có file cho từng nhóm màn. Xem [bản đồ đọc mã của bốn thành viên](11-team-assignments.md#bản-đồ-đọc-mã-khi-bảo-vệ--20112026).

Flutter analyze sạch và 85 test qua. Tám test gateway gồm HTTPS và MQTT TLS qua. Auth/Firestore Emulator và build ESP32 qua. [APK debug Firebase Emulator đã xác minh chữ ký](../../Readora_firmware/app/build/team-structure/Readora-Team-Debug.apk).
