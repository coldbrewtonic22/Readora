# Readora — Spec tổng thể

> **Phiên bản:** 2.1 · **Cập nhật:** 18/11/2026 · **Trạng thái:** Đã chốt phương án (gồm tính năng sách nói)
> **Môn học:** Phát triển ứng dụng di động · **Đề tài:** Ứng dụng nhật ký đọc sách cá nhân có tích hợp IoT
> **Nhóm:** Huy · Lộc · Nhi · Quân (trưởng nhóm)
> **Hạn:** Báo cáo tiến độ 1 — 25/11/2026 · Nghiệm thu — **14/12/2026**

Đây là **tài liệu gốc** của dự án. Mọi thành viên và mọi AI (Claude Chat, CodeX, Claude Code) **đọc file này trước**. Khi spec chi tiết mâu thuẫn với file này, file này thắng; phát hiện mâu thuẫn → báo trưởng nhóm để sửa tài liệu, **không tự suy diễn**.

---

## 0. Đọc theo thứ tự nào?

| Bạn là | Đọc |
|---|---|
| **Thành viên mới / bất kỳ ai** | File này → [11-team-assignments.md](spec/11-team-assignments.md) → spec của module mình |
| **Claude Chat** (mockup Figma + tư vấn thiết kế/kiến trúc) | File này → [mockup/MOCKUP-SPEC.md](mockup/MOCKUP-SPEC.md) → [06-screens.md](spec/06-screens.md) → [10-sample-data.md](spec/10-sample-data.md) → spec module của màn hình đang làm (ví dụ [08-audiobook.md](spec/08-audiobook.md)). Khi tư vấn kiến trúc: thêm [02](spec/02-architecture.md), [03](spec/03-data-model.md), [09](spec/09-module-contracts.md) |
| **CodeX** (viết code) | `AGENTS.md` (gốc repo) → file này → [02-architecture.md](spec/02-architecture.md) → [09-module-contracts.md](spec/09-module-contracts.md) → [03-data-model.md](spec/03-data-model.md) → mục yêu cầu trong [01-features.md](spec/01-features.md) → spec chuyên đề (04/05/08) → frame Figma của màn hình |
| **Giảng viên / người chấm** | §1, §3, §4, §5, §6 của file này |

### Bản đồ tài liệu

| File | Nội dung | Chủ |
|---|---|---|
| [spec/01-features.md](spec/01-features.md) | ~100 yêu cầu theo 13 module, ưu tiên, tiêu chí nghiệm thu | Quân |
| [spec/02-architecture.md](spec/02-architecture.md) | Kiến trúc Flutter, khuôn code, route, package, cấu hình Android, quy ước | Quân |
| [spec/03-data-model.md](spec/03-data-model.md) | Firestore schema, dữ liệu cục bộ, index, Security Rules | Quân |
| [spec/04-iot.md](spec/04-iot.md) | Phần cứng, nối dây, MQTT, firmware | Lộc |
| [spec/05-nfc.md](spec/05-nfc.md) | Định dạng thẻ, luồng chạm, 3 cách cấp bookmark | Quân |
| [spec/06-screens.md](spec/06-screens.md) | 49 màn hình, điều hướng, trạng thái bắt buộc, trang Figma | Quân |
| [spec/07-roadmap.md](spec/07-roadmap.md) | Sprint, báo cáo, kiểm thử, kịch bản demo, rủi ro | Quân |
| [spec/08-audiobook.md](spec/08-audiobook.md) | Tính năng sách nói (LibriVox, file từ máy, đánh dấu theo mốc) | Nhi |
| [spec/09-module-contracts.md](spec/09-module-contracts.md) | Interface Dart giữa các module | Quân |
| [spec/10-sample-data.md](spec/10-sample-data.md) | Dữ liệu mẫu 22 cuốn — dùng chung cho mockup và seed | Quân |
| [spec/11-team-assignments.md](spec/11-team-assignments.md) | Phân công, phụ thuộc, quy trình làm việc với AI | Quân |
| [mockup/MOCKUP-SPEC.md](mockup/MOCKUP-SPEC.md) | Design system + quy tắc mockup | Claude Chat (đề xuất) / Quân (duyệt) |

---

## 1. Mục tiêu

Readora giúp người đọc ghi lại hành trình đọc — **sách giấy là trọng tâm, có thêm sách nói** — mà không phải gõ nhiều:

1. **Tủ sách số:** sách đang đọc, đã đọc, muốn đọc, bỏ dở; ngày bắt đầu/kết thúc; định dạng (giấy/ebook/sách nói); thể loại; tác giả; đánh giá sao.
2. **Sổ tay:** trích đoạn (gõ tay hoặc **camera + OCR**) và **ghi chú cảm nghĩ** đúng thời điểm (giữa chừng, cuối phiên, khi đọc xong). Với sách nói: **đánh dấu theo mốc thời gian**.
3. **Tìm kiếm** toàn bộ trích đoạn, ghi chú, tên sách, tác giả — gõ không dấu vẫn ra, tô sáng chỗ khớp.
4. **Thống kê:** sách hoàn thành theo tháng/quý, thời gian đọc/nghe theo ngày/tuần, streak, tốc độ đọc.
5. **IoT — góc đọc thông minh:** đèn tự bật khi có người, chạm điện thoại vào bookmark NFC là bắt đầu tính giờ, rời chỗ ngồi thì tự tạm dừng.
6. **Sách nói:** nghe sách nói miễn phí từ LibriVox hoặc file của mình, thời gian nghe tự ghi vào nhật ký.

### Đối chiếu yêu cầu của giảng viên

| Yêu cầu | Đáp ứng bởi | Spec |
|---|---|---|
| Ghi tên sách, ngày đọc, trạng thái | BOOK | [01 §2](spec/01-features.md#2-book--quản-lý-sách--phân-loại-huy) |
| Lưu trích đoạn yêu thích | QUOTE (+OCR) | [01 §6](spec/01-features.md#6-quote--trích-đoạn--ocr-quân) |
| Ghi chú cảm nghĩ sau khi đọc | NOTE | [01 §5](spec/01-features.md#5-note--ghi-chú-cảm-nghĩ-lộc) |
| Tìm kiếm trích đoạn theo từ khoá | SRCH | [01 §10](spec/01-features.md#10-srch--tìm-kiếm-nhi) |
| Thống kê số sách hoàn thành theo tháng/quý | STAT | [01 §11](spec/01-features.md#11-stat--thống-kê--dashboard-nhi) |
| Tích hợp 1 chức năng IoT | Góc đọc thông minh (IOT + NFC + SES) | [04](spec/04-iot.md), [05](spec/05-nfc.md) |
| Phân quyền User / Admin | AUTH + ADMIN | [01 §1](spec/01-features.md#1-auth--xác-thực--phân-quyền-quân-auth-06-08-huy), [01 §12](spec/01-features.md#12-admin--phân-hệ-quản-trị-quân-lộc-huy-nhi) |
| Mockup | 49 màn hình trên Figma | [06](spec/06-screens.md), [MOCKUP-SPEC](mockup/MOCKUP-SPEC.md) |
| **Tính năng liên quan đến sách nói** *(giao thêm 18/11)* | AUDIO | [08](spec/08-audiobook.md), [01 §13](spec/01-features.md#13-audio--sách-nói-nhi) |

---

## 2. Các quyết định đã chốt

| # | Quyết định | Lý do ngắn |
|---|---|---|
| D1 | **Chỉ Android** (minSdk 26), package `com.readora.app` | NFC chạm-là-mở-app, không cần Mac, foreground service |
| D2 | **Flutter + Firebase gói Spark** — chỉ Auth + Cloud Firestore. **Không** Cloud Functions, **không** Cloud Storage | Miễn phí, không cần thẻ thanh toán |
| D3 | IoT giao tiếp **MQTT** (HiveMQ Cloud Free, TLS 8883); bỏ BLE | Chuẩn IoT, hai chiều, dễ debug |
| D4 | Cảm biến **LD2410C** (mmWave) thay PIR | Phát hiện cả người ngồi yên |
| D5 | Đèn **vòng LED WS2812B 5V** thay Relay + đèn 220V | An toàn, chỉnh độ sáng/màu |
| D6 | Thẻ NFC chỉ lưu `readora://tag/<tagId>`; liên kết tag ↔ sách trên Firestore | Bookmark dùng lại cho nhiều cuốn |
| D7 | **3 cách cấp bookmark:** tự ghi · bookmark kho chưa có chủ · đặt dịch vụ cấu hình sẵn | Cả User và Admin cấu hình được NFC |
| D8 | Quote, note, đánh dấu sách nói **chung collection `entries`** | Tìm kiếm & hiển thị thống nhất |
| D9 | **Tìm kiếm phía client**, chuẩn hoá bỏ dấu giữ độ dài | Firestore không có full-text search |
| D10 | Admin **không đọc được nhật ký** của user (ép bằng Security Rules) | Quyền riêng tư |
| D11 | App **chạy đủ khi không có phần cứng** | Demo an toàn, không phụ thuộc lẫn nhau |
| D12 | Ngày "đã đọc" = phiên đọc **hoặc nghe** ≥ 5 phút, **hoặc** check-in thủ công | Streak công bằng |
| D13 | Admin **chung trong app Android**, điều hướng theo `role` | Không làm web riêng |
| D14 | Mockup do **Claude Chat dựng trực tiếp trên Figma** theo MOCKUP-SPEC; code đọc Figma qua Figma MCP | Đồng nhất giao diện |
| D15 | Tài liệu Markdown; code/commit **tiếng Anh**; giao diện **tiếng Việt** | |
| D16 | **Sách nói = A + B + C:** trình phát file của người dùng · phát trực tuyến LibriVox · đánh dấu theo mốc thời gian | Yêu cầu giảng viên 18/11 |
| D17 | Sách nói **không** gắn với IoT (bỏ phương án D) và **không** có đọc to sổ tay (bỏ E) | Người dùng nghe ở bất cứ đâu, không bắt buộc ngồi góc đọc |
| D18 | File sách nói của người dùng **chỉ lưu trên máy** (không đồng bộ cloud); LibriVox chỉ phát trực tuyến | Giữ gói Spark |
| D19 | **Một phiên `active` duy nhất** cho mỗi user (đọc **hoặc** nghe) | Thống kê không bị tính trùng thời gian |
| D20 | Dữ liệu mẫu = **22 cuốn yêu thích của nhóm** ([10-sample-data.md](spec/10-sample-data.md)); trích đoạn chỉ **tự dịch từ tác phẩm miền công cộng** | Nhất quán mockup–app, tránh bản quyền |
| D21 | Vai trò AI: **Claude Chat** = mockup + tư vấn thiết kế/kiến trúc; **CodeX** = viết code; **Claude Code** = duy trì spec, rà Figma/PR | Mỗi AI một việc rõ ràng |

---

## 3. Vai trò người dùng

| Vai trò | Mô tả | Quyền chính |
|---|---|---|
| **User** (người đọc) | Người đăng ký bình thường | Toàn quyền trên nhật ký của mình; liên kết bookmark/thiết bị; đặt dịch vụ bookmark; nghe sách nói |
| **Admin** (người vận hành) | Có `role = admin` | Quản lý người dùng (khoá/mở, cấp quyền), danh mục sách, thể loại, kho bookmark, đơn bookmark, thiết bị IoT, xem tổng quan. **Không đọc** sách/entries/phiên/check-in của user |

- Admin đầu tiên set thủ công trong Firebase Console.
- Admin vẫn có nhật ký cá nhân; chuyển "Chế độ quản trị ↔ Chế độ đọc".
- Khoá (`status = locked`): Rules chặn mọi ghi; app hiện C06 và đăng xuất. Gói Spark **không** vô hiệu hoá được Firebase Auth thật — giới hạn đã biết.

---

## 4. Kiến trúc tổng thể

```
┌──────────────────────────── Góc đọc ────────────────────────────┐
│  [LD2410C]──UART/GPIO──┐                                         │
│  [BH1750]───I2C────────┼──► ESP32 ──► [Vòng LED WS2812B]         │
│  [Nút nhấn]──GPIO──────┘      │                                  │
│  [Bookmark NTAG213]           │ WiFi · MQTT over TLS             │
│        ▲ chạm NFC             ▼                                  │
│  ┌─────┴──────────┐   ┌───────────────┐                          │
│  │  App Android   │◄─►│ HiveMQ Cloud  │                          │
│  │  (Flutter)     │   └───────────────┘                          │
│  └─────┬──────────┘                                              │
└────────┼─────────────────────────────────────────────────────────┘
         │ HTTPS
         ├──► Firebase Auth (Email/Password + Google)
         ├──► Cloud Firestore (offline persistence)
         ├──► Google Books API → OpenLibrary API   (tra cứu sách)
         ├──► LibriVox API + archive.org (MP3)     (sách nói miền công cộng)
         ├──► Google ML Kit Text Recognition       (OCR, trên máy)
         └──► Bộ nhớ riêng của app                 (file sách nói của người dùng)
```

- **Nguồn sự thật dữ liệu:** Firestore (offline persistence bật).
- **MQTT** chỉ chở trạng thái thời gian thực của góc đọc. Lịch sử nằm trong `sessions` do app ghi.
- **ESP32 không nói chuyện với Firebase**; logic nghiệp vụ nằm ở app.
- **Sách nói** chạy hoàn toàn trong app (`just_audio` + `just_audio_background`), không liên quan ESP32.

Chi tiết: [02](spec/02-architecture.md) · [03](spec/03-data-model.md) · [04](spec/04-iot.md) · [05](spec/05-nfc.md) · [08](spec/08-audiobook.md) · [09](spec/09-module-contracts.md)

---

## 5. Luồng trải nghiệm chính

### 5.1 Đọc sách giấy với góc đọc (IoT)

```
1. Bước vào góc đọc → LD2410C thấy người → ESP32 bật đèn "chào" (nếu phòng tối) → publish presence = true
2. Chạm điện thoại (đã mở khoá) vào bookmark → Android tự mở Readora
   ├─ Thẻ trắng            → "Ghi bookmark mới" → chọn sách giấy để gán
   ├─ Thẻ kho chưa có chủ  → "Nhận bookmark này?" → gán sách
   ├─ Thẻ của người khác   → báo lỗi
   └─ Thẻ của tôi, đã gán  → sheet: bìa, trang đang đọc, ghi chú gần nhất → [Bắt đầu đọc] (tự bắt đầu sau 3 giây)
3. Phiên đọc bắt đầu → publish session = running → đèn chế độ đọc
4. Rời chỗ > N phút → ESP32 báo vắng → app tự tạm dừng; quay lại → tự tiếp tục.
   Thêm trích đoạn (OCR) / ghi chú bất cứ lúc nào.
5. Kết thúc (chạm bookmark lần nữa hoặc bấm Kết thúc) → trang cuối → cảm nghĩ nhanh → lưu phiên
   → tự check-in nếu hôm nay ≥ 5 phút → đèn về chờ
```

Không có thiết bị: bỏ đèn và tự tạm dừng; mọi thứ khác giữ nguyên. Ebook: bắt đầu bằng nút trong app.

### 5.2 Nghe sách nói

```
1. Thêm sách nói: tìm trên LibriVox (tiếng Anh, miền công cộng) hoặc chọn file mp3/m4b từ máy
2. Bấm phát → phiên nghe tự bắt đầu; phát nền, điều khiển ở màn hình khoá
3. Nghe được câu hay → [Đánh dấu] → lưu mốc "Chương 12 · 18:42" + câu nghe được + cảm nghĩ
4. Tạm dừng ≥ 15 phút hoặc hết sách → phiên nghe kết thúc, thời gian cộng vào nhật ký và streak
5. Sau này: chạm chip mốc trong Sổ tay → phát lại đúng đoạn đó
```

---

## 6. Module & phân công

Chi tiết từng người: [11-team-assignments.md](spec/11-team-assignments.md). Khi code thì ai làm cũng được (kể cả CodeX); "chủ" chịu trách nhiệm hiểu, review và trình bày.

| Mã | Module | Chủ | Ưu tiên |
|---|---|---|---|
| AUTH | Đăng ký/đăng nhập, phân quyền, khoá; Hồ sơ/Cài đặt (AUTH-06, 08: Huy) | **Quân** | P0 |
| BOOK | Quản lý sách, trạng thái, đánh giá sao, phân loại định dạng/thể loại/tác giả, Trang chủ | **Huy** | P0 |
| LOOKUP | ISBN scanner, Google Books, OpenLibrary, danh mục chung | **Quân** | P0 |
| CHK | Check-in hằng ngày, streak | **Huy** | P0 |
| SES | Phiên đọc, bấm giờ, tự tạm dừng, lịch sử (repository dùng chung với phiên nghe) | **Lộc** | P0 |
| NOTE | Ghi chú cảm nghĩ | **Lộc** | P0 |
| QUOTE | Trích đoạn, Camera + OCR | **Quân** | P0 |
| NFC | Bookmark NFC, 3 cách cấp, đơn dịch vụ | **Quân** | P0 (đơn dịch vụ P1) |
| IOT | Phần cứng, firmware, MQTT, thiết bị (User + Admin) | **Lộc** | P0 |
| SRCH | Tìm kiếm, Sổ tay | **Nhi** | P0 |
| STAT | Thống kê, tổng quan admin, seed demo | **Nhi** | P0 |
| **AUDIO** | **Sách nói: LibriVox, file từ máy, trình phát, đánh dấu theo mốc, phiên nghe** | **Nhi** | P0 |
| ADMIN | Tổng quan (Nhi), người dùng + danh mục + bookmark (Quân), thể loại (Huy), thiết bị (Lộc) | **Quân** điều phối | P1 |

### Nhiệm vụ trình bày (mỗi người ≥ 2)

| Thành viên | Nhiệm vụ trình bày |
|---|---|
| **Huy** | ① Quản lý sách & phân loại · ② Check-in hằng ngày & streak |
| **Lộc** | ① Hệ thống IoT góc đọc · ② Phiên đọc & tính thời gian đọc · ③ Ghi chú cảm nghĩ |
| **Nhi** | ① Tìm kiếm · ② Dashboard thống kê · ③ **Sách nói** |
| **Quân** | ① Camera + OCR · ② NFC & dịch vụ bookmark · ③ Tích hợp API sách · ④ Xác thực & phân quyền |

---

## 7. Công nghệ

| Lớp | Công nghệ |
|---|---|
| App | Flutter stable mới nhất, Dart 3, Android minSdk 26 |
| State / điều hướng | `flutter_riverpod` (không code generation), `go_router` |
| Backend | Firebase Auth (Email/Password, Google), Cloud Firestore |
| Tra cứu sách | Google Books API v1, OpenLibrary API |
| Camera / OCR | `mobile_scanner`, `image_picker`, `image_cropper`, `google_mlkit_text_recognition` |
| NFC | `nfc_manager` + MethodChannel nhận intent mở app |
| IoT trong app | `mqtt_client`, `flutter_foreground_task` |
| Sách nói | `just_audio`, `just_audio_background`, `audio_session`, `file_picker`, `path_provider`, LibriVox API |
| Biểu đồ / biểu tượng | `fl_chart`, `material_symbols_icons` |
| Firmware | ESP32 DevKit V1, Arduino trên PlatformIO; PubSubClient, ArduinoJson, FastLED, WiFiManager, ld2410, BH1750 |
| Broker | HiveMQ Cloud Serverless Free |
| Thiết kế | Figma (Claude Chat) + Figma MCP (đọc khi code) |
| Mã nguồn | Git + GitHub (private), nhánh theo tính năng, PR có review |

---

## 8. Cấu trúc repo

```
Readora/
├── AGENTS.md                 # Hướng dẫn cho CodeX (bắt buộc đọc)
├── CLAUDE.md                 # Hướng dẫn cho Claude Code
├── .mcp.json                 # Figma MCP cho Claude Code
├── docs/
│   ├── SPEC.md               # ← file này
│   ├── Books.md              # danh sách sách gốc của Quân (nguồn của 10-sample-data)
│   ├── spec/01 … 11          # spec chi tiết (xem §0)
│   └── mockup/MOCKUP-SPEC.md
├── app/                      # Flutter project
├── firmware/                 # PlatformIO project
├── firebase/                 # firestore.rules, firestore.indexes.json, firebase.json
└── .claude/skills/           # skill thiết kế UI/UX dùng chung
```

---

## 9. Mốc thời gian

| Mốc | Ngày | Nội dung chính |
|---|---|---|
| Sprint 0 | 11/11 – 17/11 | Spec, Design System, POC, khung dự án *(phần dở dang hoàn tất trước 20/11)* |
| Sprint 1 | 18/11 – 24/11 | Auth, sách cơ bản, firmware v1, repository dùng chung, **POC sách nói**, mockup các trang ưu tiên |
| 🏁 **Báo cáo tiến độ 1** | **25/11/2026** | Spec, Figma, kiến trúc, demo POC (gồm phát LibriVox) |
| Sprint 2 | 25/11 – 01/12 | Tính năng lõi + trình phát sách nói; Figma hoàn tất trước 28/11 |
| Sprint 3 | 02/12 – 08/12 | Tích hợp IoT, thống kê, Admin, đánh dấu sách nói — **đóng băng 08/12** |
| Ổn định | 09/12 – 13/12 | Kiểm thử, sửa lỗi, báo cáo, tập dượt |
| 🏁 **Nghiệm thu** | **14/12/2026** | |

Chi tiết: [07-roadmap.md](spec/07-roadmap.md).

---

## 10. Ngoài phạm vi (không làm)

- iOS, web, tablet layout.
- Mạng xã hội, chia sẻ công khai, bạn bè.
- Thanh toán thật cho đơn bookmark.
- Đọc ebook trong app.
- Cloud Functions, push từ server, Cloud Storage.
- Nhiều thiết bị cho một phiên; nhiều người một góc đọc cùng lúc.
- **Sách nói:** điều khiển bằng IoT; đọc to sổ tay (TTS); tải sách LibriVox về nghe offline; đọc chapter marker bên trong file `.m4b`; đồng bộ file sách nói giữa các máy; chuyển giọng nói thành chữ.

---

## 11. Thuật ngữ

| Thuật ngữ | Nghĩa |
|---|---|
| **Bookmark / Tag** | Thẻ NFC NTAG213 trên bookmark giấy, lưu `readora://tag/<tagId>` |
| **Phiên (Session)** | Một lần đọc (`read`) hoặc nghe (`listen`) liên tục, có thể có tạm dừng |
| **Entry** | Một mục sổ tay: `quote` hoặc `note`; có thể kèm mốc sách nói (`audioRef`) |
| **Đánh dấu (sách nói)** | Entry lưu tại một mốc "Chương · mm:ss" khi đang nghe |
| **Track / Chương** | Một file âm thanh trong sách nói |
| **LibriVox** | Kho sách nói miền công cộng, miễn phí, do tình nguyện viên thu âm |
| **Check-in** | Đánh dấu một ngày "đã đọc"; streak = số ngày liên tiếp |
| **Góc đọc / Thiết bị** | Bộ ESP32 + cảm biến + đèn, định danh `deviceId` |
| **Danh mục (Catalog)** | Kho thông tin sách chung theo ISBN, admin hiệu chỉnh |
| **Presence** | Có người / không có người do LD2410C báo |
| **Miền công cộng (PD)** | Tác phẩm đã hết thời hạn bảo hộ bản quyền |

---

## 12. Lịch sử thay đổi

| Ngày | Phiên bản | Thay đổi |
|---|---|---|
| 11/11/2026 | 1.0 | Chốt phương án ban đầu |
| 15/11/2026 | 1.1 | Mockup chuyển sang Claude Chat dựng trực tiếp trên Figma (D14) |
| 18/11/2026 | 2.0 | Thêm tính năng **sách nói** (D16–D19, module AUDIO, U29–U32); dữ liệu mẫu 22 cuốn (D20); vai trò AI (D21); thêm spec 08–11; `AGENTS.md` |
| 18/11/2026 | 2.1 | Rà Figma lần 2 + 5 đề xuất của Claude Chat: thứ tự ưu tiên thanh mini/nút Đọc, route trong shell, BookCover XS, vùng chạm 48, ví dụ sách nói từ file (10-sample-data §7b), thời điểm minh hoạ 07:35 (§4b), Karamazov 298/980 lúc 20:15 |
