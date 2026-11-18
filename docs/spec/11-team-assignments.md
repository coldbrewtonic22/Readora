# 11 — Phân công nhiệm vụ

> Cập nhật 18/11/2026. Ai làm gì, sở hữu thư mục nào, phụ thuộc vào ai, nộp gì vào ngày nào, trình bày gì. Lịch tổng: [07-roadmap.md](07-roadmap.md). Yêu cầu: [01-features.md](01-features.md). Interface: [09-module-contracts.md](09-module-contracts.md).

## 1. Vai trò

### 1.1 Con người

| Thành viên | Vai trò chính | Module sở hữu |
|---|---|---|
| **Quân** | Trưởng nhóm · tích hợp · Security Rules · review cuối | AUTH, LOOKUP, QUOTE (+OCR), NFC (+dịch vụ bookmark), ADMIN (điều phối) |
| **Huy** | Chủ trải nghiệm thư viện | BOOK (+phân loại), CHK, Trang chủ, Hồ sơ/Cài đặt, Thể loại (admin) |
| **Lộc** | Chủ phần cứng & thời gian đọc | IOT (firmware + MQTT + thiết bị user/admin), SES, NOTE |
| **Nhi** | Chủ dữ liệu & sách nói | SRCH, STAT (+tổng quan admin, seed demo), **AUDIO** |

"Sở hữu" = hiểu sâu, chịu trách nhiệm chất lượng, trình bày, review mọi PR chạm vào module. Khi code thì **ai làm cũng được** (theo thoả thuận của nhóm), kể cả giao cho CodeX.

### 1.2 AI

| AI | Vai trò | Được làm | Không được làm |
|---|---|---|---|
| **Claude Chat** (claude.ai + Figma connector) | Thiết kế mockup trong Figma; **tư vấn thiết kế & kiến trúc chính** | Dựng/sửa Figma theo MOCKUP-SPEC; đề xuất thay đổi design system, kiến trúc, data model (dưới dạng đề xuất sửa spec) | Tự đổi spec mà không qua trưởng nhóm; viết code vào repo |
| **CodeX** | Viết code Flutter, firmware, rules, test | Code theo spec + mockup, mở PR, viết unit test | Đổi kiến trúc, đổi data model, thêm package, đổi interface ở 09 khi chưa được duyệt |
| **Claude Code** (VSCode) | Duy trì spec, rà Figma qua Figma MCP, rà code | Cập nhật `docs/`, kiểm tra mockup khớp spec, review PR | Quyết định thay nhóm |

**Nguồn sự thật:** quy tắc → `docs/` (spec) · hình ảnh → Figma · code → `main`. Lệch nhau thì sửa spec trước, rồi sửa hai bên còn lại.

## 2. Tổng hợp phân công

| | Huy | Lộc | Nhi | Quân |
|---|---|---|---|---|
| **Mã yêu cầu** | BOOK-01→10, CHK-01→06, ADMIN-04, AUTH-06, AUTH-08 | IOT-01→09, SES-01→09, NOTE-01→05, ADMIN-07 | SRCH-01→09, STAT-01→09, AUDIO-01→14, ADMIN-01 | AUTH-01→05, AUTH-07, LOOKUP-01→06, QUOTE-01→05, NFC-01→09, ADMIN-02→03, ADMIN-05→06 |
| **Màn hình** | U01–U04, U06–U08, U19, U27, U28, A06 (11) | U10–U12, U14 (note), U25, U26, A10, A11 (8) | U14 (đánh dấu sách nói), U15–U18, U29–U32, A01 (10) | C01–C06, U05, U09, U13, U14 (quote), U20–U24, A02–A05, A07–A09 (22) |
| **Thư mục code** | `features/books`, `checkin`, `home`, `profile`, `admin/genres` | `firmware/`, `core/services/mqtt_service.dart`, `features/sessions`, `devices`, `entries` (phần note), `admin/devices` | `features/search`, `stats`, `audio`, `admin/overview`, `core/utils/vi_normalizer.dart` | `app/` khung, `core/` (trừ phần của người khác), `features/auth`, `lookup`, `entries` (repository + quote), `nfc`, `admin/*` còn lại, `firebase/` |
| **Người review dự phòng** | Nhi | Quân | Huy | Lộc |

> Khối lượng: Quân nhiều nhất (kiêm trưởng nhóm). Khi bị chậm, Nhi hỗ trợ màn hình Admin (dùng lại component thống kê/danh sách), Huy hỗ trợ U20–U24 (danh sách bookmark/đơn là màn CRUD đơn giản).

## 3. Chi tiết từng thành viên

### 3.1 Huy — Thư viện, phân loại, check-in

**Trách nhiệm:** mọi thứ người dùng thấy về "tủ sách": thêm/sửa/xoá sách, trạng thái, định dạng, thể loại, tác giả, đánh giá sao, Trang chủ, check-in hằng ngày và streak, Hồ sơ/Cài đặt, quản lý thể loại (admin).

**Cung cấp cho người khác (09 §2, §6):** `BooksRepository`, `booksStreamProvider`, `bookProvider`, `genresProvider`, `CheckinService`, `todayProgressProvider`, `computeStreak()`.

**Phụ thuộc:** `currentUidProvider` (Quân, Sprint 0) · `BookLookupService` (Quân) cho U04/U05 · `SessionsRepository` (Lộc) cho U07 tab Phiên đọc · `EntriesRepository` (Quân) cho U07 tab Sổ tay · `AudioPlayerController` (Nhi) cho nút "Nghe tiếp" ở U07 biến thể sách nói.

**Việc theo sprint:**

| Sprint | Việc | Xong khi |
|---|---|---|
| S1 (18–24/11) | Model `Book`/`BookDraft` + `BooksRepository`; seed `genres` (10-sample-data §2); U02 Thư viện (tab + lọc định dạng/thể loại); U06 form; U07 bản đầu | Thêm sách tay → hiện trong Thư viện, lọc đúng |
| S2 (25/11–01/12) | U01 Trang chủ; U03 Tác giả; U04 (có lựa chọn Sách nói → U29/U32); BOOK-07→10; `CheckinService` + `computeStreak` + test; U19 | AC của BOOK và CHK đạt |
| S3 (02–08/12) | U08 Đọc xong (sao + gọi NOTE-03); U07 biến thể sách nói; U27, U28; A06 Thể loại | Luồng đọc xong → thống kê tăng |
| Ổn định | Test chéo module của Nhi; sửa lỗi | |

**Trình bày (≥ 2):** ① Quản lý sách & phân loại (định dạng/thể loại/tác giả, đánh giá sao) — demo thêm sách bằng ISBN, lọc, xem theo tác giả. ② Check-in hằng ngày & streak — giải thích quy tắc "≥ 5 phút hoặc check-in tay", demo lịch check-in.

### 3.2 Lộc — IoT, phiên đọc, ghi chú cảm nghĩ

**Trách nhiệm:** toàn bộ phần cứng và firmware; MQTT phía app; liên kết/điều khiển thiết bị (user + admin); phiên đọc (bấm giờ, tạm dừng, tự tạm dừng khi rời góc đọc, foreground service, lịch sử); ghi chú cảm nghĩ (giữa chừng, cuối phiên, đọc xong); **cung cấp `SessionsRepository` cho phiên nghe** của Nhi.

**Cung cấp:** `SessionsRepository`, `activeSessionProvider`, `computeActiveSec()`, `ReadingSessionController`, `MqttService` (+ `FakeMqttService`), `defaultDeviceStateProvider`, phần note của `EntriesRepository` dùng chung.

**Phụ thuộc:** `BooksRepository.applySessionResult` (Huy) · `CheckinService.recordSession` (Huy) · `EntriesRepository` (Quân) · `resolveTag` (Quân) để mở luồng kết thúc phiên khi chạm thẻ.

**Việc theo sprint:**

| Sprint | Việc | Xong khi |
|---|---|---|
| S1 | Firmware v1 (máy trạng thái, topic MQTT, LED 5 chế độ, LD2410C debounce); `MqttService` + màn debug; model `ReadingSession` (cả trường listen) + `computeActiveSec` + test; `SessionsRepository` bản đầu (start/pause/resume/end) | MQTTX thấy `presence`; app debug hiện có người/vắng; test đồng hồ xanh |
| S2 | U10, U11, U12; SES-01→06, SES-08; NOTE-01→04 (U14 chế độ ghi chú, ô cảm nghĩ ở U11) | AC của SES (trừ SES-04, 07) và NOTE đạt |
| S3 | SES-04 tự tạm dừng; SES-07 foreground; U25, U26, A10, A11; hộp thiết bị + dán QR | Kịch bản T6, T8 đạt với phần cứng thật |
| Ổn định | Test chéo module của Quân; chuẩn bị phần cứng demo + phương án dự phòng | |

**Trình bày (≥ 2):** ① Hệ thống IoT góc đọc (sơ đồ nối dây, máy trạng thái, MQTT, quản lý thiết bị). ② Phiên đọc & tính thời gian đọc (tính theo mốc thời gian, tự tạm dừng/tiếp tục). ③ Ghi chú cảm nghĩ.

### 3.3 Nhi — Tìm kiếm, thống kê, sách nói

**Trách nhiệm:** tìm kiếm không dấu + tô sáng; Sổ tay (danh sách entries); dashboard thống kê; tổng quan hệ thống (admin); công cụ seed dữ liệu demo; **toàn bộ tính năng sách nói** (LibriVox, file từ máy, trình phát, đánh dấu theo mốc thời gian, phiên nghe).

**Cung cấp:** `normalizeVi()` (đã dùng khắp app — làm **đầu tiên**), `search()`, các hàm `stats_calculator`, `LibrivoxClient`, `LocalAudioImporter`, `AudioPlayerController`, `ListeningSessionTracker`, mini player.

**Phụ thuộc:** `EntriesRepository` (Quân), `BooksRepository` (Huy), `SessionsRepository` (Lộc — cần `startListen`), `CheckinService` (Huy).

**Việc theo sprint:**

| Sprint | Việc | Xong khi |
|---|---|---|
| S1 | `normalizeVi` + `search()` + tô sáng + test; hàm thống kê + test; **POC sách nói** (08-audiobook §10) | Test xanh; POC phát được LibriVox + file máy ở nền |
| S2 | U15, U16, U17 (SRCH-01→05, 09); U29, U30, U31 (AUDIO-01→09); `ListeningSessionTracker` | Tìm "hanh phuc" ra đúng; nghe sách LibriVox tạo phiên `listen` |
| S3 | U18 (STAT-01→09); U32 + đánh dấu theo mốc (AUDIO-10→14); A01; công cụ seed demo; SRCH-06→07 | Biểu đồ khớp 10-sample-data; chạm chip mốc phát đúng chỗ |
| Ổn định | Test chéo module của Huy; chạy seed cho tài khoản demo | |

**Trình bày (≥ 2):** ① Tìm kiếm quotes/tác giả/tên sách (thuật toán bỏ dấu giữ vị trí để tô sáng). ② Dashboard thống kê (tháng/quý, Đọc/Nghe, streak, tốc độ). ③ **Sách nói** (LibriVox, file từ máy, đánh dấu theo mốc thời gian, phiên nghe tự ghi).

### 3.4 Quân — Nền tảng, OCR, NFC, API, phân quyền

**Trách nhiệm:** khung dự án và `core/`; Firebase project; Security Rules + index; đăng nhập/phân quyền/khoá; tra cứu sách (Google Books, OpenLibrary, catalog); trích đoạn + Camera OCR; NFC (đọc/ghi, 3 cách cấp bookmark, đơn dịch vụ); điều phối phân hệ Admin; tích hợp cuối, build APK.

**Cung cấp:** khung app (router, theme tokens, `AppStrings`, `FirestorePaths`, `AppException`), `currentUidProvider`, `currentUserProvider`, `UserRepository`, `BookLookupService`, `EntriesRepository`, `NfcService`, `resolveTag`, `AdminRepository`.

**Phụ thuộc:** `BooksRepository` (Huy) cho gán bookmark; `SessionsRepository` (Lộc) cho luồng chạm thẻ khi đang đọc.

**Việc theo sprint:**

| Sprint | Việc | Xong khi |
|---|---|---|
| S0 (đã qua) → hoàn tất trước 20/11 | Repo, Firebase, khung app, `CLAUDE.md`/`AGENTS.md`; POC NFC + OCR tiếng Việt | Cả nhóm chạy được khung trên máy |
| S1 | AUTH-01→05 (C01–C06), redirect theo role; Rules v1 + test Emulator; LOOKUP-01→04 (U05); `EntriesRepository` | Đăng nhập Google, user/admin vào đúng màn; quét ISBN điền form |
| S2 | QUOTE-01→03 (U13, U14 quote); NFC-01→06, 09 (U09, U20–U22) | Chạm thẻ mở app đúng sách; OCR lưu quote |
| S3 | ADMIN-02, 03, 05, 06 (A02–A05, A07–A09); NFC-07, 08 (U23, U24); Rules bản cuối | Kịch bản T2, T13, T15 đạt |
| Ổn định | Test chéo module của Lộc; build APK release; điều phối báo cáo | |

**Trình bày (≥ 2):** ① Camera + OCR trích đoạn. ② NFC & dịch vụ bookmark (3 cách cấp). ③ Tích hợp API sách (catalog → Google Books → OpenLibrary). ④ Xác thực & phân quyền User/Admin (Security Rules, admin không đọc được nhật ký).

## 4. Thứ tự phụ thuộc (ai cần gì trước)

```
Quân: khung app + currentUidProvider ─┬─► mọi người
Nhi: normalizeVi ─────────────────────┼─► Huy (titleNorm), Quân (contentNorm), Nhi (search)
Huy: BooksRepository ─────────────────┼─► Lộc (applySessionResult), Quân (NFC gán sách), Nhi (audio, stats)
Quân: EntriesRepository ──────────────┼─► Lộc (note), Nhi (Sổ tay, search, đánh dấu audio)
Lộc: SessionsRepository ──────────────┼─► Nhi (phiên nghe), Huy (U07), Quân (NFC kết thúc phiên)
Huy: CheckinService ──────────────────┴─► Lộc & Nhi (gọi khi kết thúc phiên)
```

**Hạn bàn giao interface (bản chạy được, có thể chưa đẹp):** khung app 20/11 · `normalizeVi` 20/11 · `BooksRepository` 22/11 · `EntriesRepository` 23/11 · `SessionsRepository` 24/11 · `CheckinService` 27/11. Trước hạn, người phụ thuộc dùng **bản giả (fake)** theo đúng chữ ký ở 09.

## 5. Quy trình làm việc

### 5.1 Giao việc cho CodeX

1. Chủ module chọn **một** mã yêu cầu hoặc nhóm nhỏ (ví dụ `SRCH-01→05`).
2. Prompt mẫu:
   ```
   Đọc AGENTS.md, docs/SPEC.md, docs/spec/01-features.md (mục SRCH), docs/spec/02-architecture.md,
   docs/spec/09-module-contracts.md (§10), docs/spec/10-sample-data.md.
   Mockup: Figma page "U · Notebook & Search", frame U17.
   Nhiệm vụ: implement SRCH-01→05 trong lib/features/search/ đúng chữ ký ở 09 §10.
   Viết unit test cho search() theo AC. Không thêm package. Không sửa file ngoài features/search
   và core/utils/vi_normalizer.dart. Mở PR tiêu đề "feat(search): ... [SRCH-01..05]".
   ```
3. Chủ module **đọc hiểu từng dòng** PR trước khi merge — khi trình bày giảng viên sẽ hỏi.

### 5.2 Hỏi Claude Chat

- Thiết kế màn hình mới/biến thể → gửi mã màn hình + mục spec liên quan.
- Câu hỏi kiến trúc → Claude Chat trả lời **dưới dạng đề xuất sửa spec** (file + mục + nội dung mới). Trưởng nhóm duyệt rồi cập nhật `docs/`.
- Gợi ý: tạo một **Claude Project** chứa toàn bộ thư mục `docs/` làm tài liệu dự án để Claude Chat luôn có ngữ cảnh mới nhất; mỗi lần spec đổi thì tải lại file.

### 5.3 Nhịp làm việc

| Nhịp | Nội dung |
|---|---|
| Hằng ngày (nhắn nhóm, trước 22:00) | Hôm nay xong gì · mai làm gì · đang kẹt gì |
| Thứ Hai & thứ Năm (họp 30 phút) | Demo những gì đã merge, cập nhật bảng tiến độ, xử lý phụ thuộc |
| Cuối mỗi sprint | Chạy checklist kiểm thử của sprint, cập nhật `07-roadmap.md` |
| PR | ≤ 400 dòng thay đổi; người review dự phòng (§2) review trong 24 giờ |

### 5.4 Khi bị kẹt / trễ

1. Kẹt > 2 giờ → hỏi nhóm hoặc Claude Chat.
2. Trễ hạn interface → báo ngay, người phụ thuộc tiếp tục với fake.
3. Trễ sprint → cắt theo thứ tự ở [07-roadmap.md §3](07-roadmap.md#3-nếu-bị-trễ--thứ-tự-cắt-bỏ).
