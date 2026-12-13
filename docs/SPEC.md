# Readora — Spec tổng thể

> **Phiên bản:** 2.1 · **Cập nhật:** 20/11/2026 · **Trạng thái:** Đã chốt phương án (gồm tính năng sách nói)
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
| [spec/06-screens.md](spec/06-screens.md) | 50 màn hình, điều hướng, trạng thái bắt buộc, trang Figma | Quân |
| [spec/07-roadmap.md](spec/07-roadmap.md) | Sprint, báo cáo, kiểm thử, kịch bản demo, rủi ro | Quân |
| [spec/08-audiobook.md](spec/08-audiobook.md) | Tính năng sách nói (LibriVox, file từ máy, đánh dấu theo mốc) | Nhi |
| [spec/09-module-contracts.md](spec/09-module-contracts.md) | Interface Dart giữa các module | Quân |
| [spec/10-sample-data.md](spec/10-sample-data.md) | Dữ liệu mẫu 22 cuốn — dùng chung cho mockup và seed | Quân |
| [spec/11-team-assignments.md](spec/11-team-assignments.md) | Phân công, phụ thuộc, quy trình làm việc với AI | Quân |
| [spec/12-release.md](spec/12-release.md) | Gateway HTTPS, broker TLS, Firebase đích và ký APK release | Quân · Lộc |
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
| Mockup | 50 màn hình trên Figma | [06](spec/06-screens.md), [MOCKUP-SPEC](mockup/MOCKUP-SPEC.md) |
| **Tính năng liên quan đến sách nói** *(giao thêm 18/11)* | AUDIO | [08](spec/08-audiobook.md), [01 §13](spec/01-features.md#13-audio--sách-nói-nhi) |

---

## 2. Các quyết định đã chốt

| # | Quyết định | Lý do ngắn |
|---|---|---|
| D1 | **Chỉ Android** (minSdk 26), package `com.readora.app` | NFC chạm-là-mở-app, không cần Mac, foreground service |
| D2 | **Flutter + Firebase gói Spark** — chỉ Auth + Cloud Firestore. **Không** Cloud Functions, **không** Cloud Storage | Miễn phí, không cần thẻ thanh toán |
| D3 | ESP32 giao tiếp **MQTT qua TLS 8883**. App gọi gateway HTTPS kiểm quyền theo Firebase. Broker đích cần hỗ trợ ACL từng bo và persistence. Xem phương án Mosquitto trong spec triển khai | MQTT hai chiều, quyền theo tài khoản và thiết bị |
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
- Khoá (`status = locked`): Rules chặn mọi ghi; app hiện C06 và giữ đăng nhập để đọc lý do. Người dùng có thể đăng xuất hoặc dùng nút Quay lại. Gói Spark **không** vô hiệu hoá được Firebase Auth thật — giới hạn đã biết.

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
│  │  App Android   │   │ Broker MQTT  │                          │
│  │  (Flutter)     │   └───────────────┘                          │
│  └─────┬──────────┘                                              │
└────────┼─────────────────────────────────────────────────────────┘
         │ HTTPS
         ├──► Gateway IoT HTTPS (xác thực và kiểm quyền) ⇄ broker MQTT TLS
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
| AUTH | Đăng ký/đăng nhập, phân quyền, khoá; Hồ sơ/Cài đặt và xem lại giới thiệu (AUTH-06, 08, 10: Huy) | **Quân** | P0 |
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
| IoT trong app | `MqttService` gọi gateway HTTPS, thông báo phiên đọc qua dịch vụ Android |
| Sách nói | `just_audio`, `just_audio_background`, `audio_session`, `file_picker`, `path_provider`, LibriVox API |
| Biểu đồ / biểu tượng | `fl_chart`, `material_symbols_icons` |
| Firmware | ESP32 DevKit V1, Arduino trên PlatformIO, ESP-MQTT, ArduinoJson, FastLED, cổng cài Wi-Fi, LD2410C và BH1750 |
| Broker | MQTT TLS có ACL theo từng bo, Mosquitto tự quản là phương án đã thử cục bộ |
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

### Nhật ký triển khai Flutter — 19/11/2026

Đã đối chiếu các nhóm U01/U10–U12, U20/U21/U24/A07–A09 và U13–U17 với mockup Readora. Bản build, ảnh trước/sau và phạm vi kiểm thử nằm tại [07-roadmap.md](spec/07-roadmap.md#nhật-ký-build-flutter--19112026). Tra luồng và trạng thái từng màn tại [06-screens.md](spec/06-screens.md#đối-chiếu-flutter-với-figma--19112026).

## Lượt đối chiếu U22–U23 — 19/11/2026

U22 đã chỉnh bìa sách, trạng thái đang gán và nhãn bookmark từ đơn đang giao. Luồng chọn sách tiếp tục chỉ nhận sách giấy và ưu tiên nhóm đang đọc. U23 đã chỉnh bìa, checkbox chọn nhiều và khoảng cuộn form người nhận. Địa chỉ dùng ô hai dòng có thể cuộn khi nội dung dài hơn. Gửi yêu cầu tiếp tục dùng mã yêu cầu ổn định để thử lại.

Ba frame Figma dùng làm chuẩn là U22 74:21, U23 79:178 và U23 người nhận 79:262. Dữ liệu U23 minh họa lúc tạo RD-0009, khi Why We Sleep chưa có bookmark. Ảnh và thao tác dựng bằng widget test có dữ liệu mô phỏng.

- [Ảnh Figma · trước · sau](../Readora_firmware/app/build/order-review/Readora-Figma-U22-U23.zip)
- [APK debug Android Emulator](../Readora_firmware/app/build/readora-figma-u22-u23-debug.apk)
- Kiểm tra thực tế đổi liên kết bookmark và gửi đơn với Firestore/Android cần thực hiện trong lượt thử tích hợp.

## Lượt triển khai U02–U08 — 19/11/2026

- U02 có lọc định dạng/thể loại, đổi lưới/danh sách, sắp cập nhật gần nhất và mở danh sách tác giả. Kính lúp mở U17.
- U03 và U07 nằm trong nhánh Thư viện để giữ thanh điều hướng và mini session khi có phiên đọc.
- U04 có lựa chọn ISBN, tìm tên, nhập tay và sheet LibriVox/file từ máy. U05 dùng khung SVG từ Figma trên camera và giữ luồng nhập ISBN tay.
- U06 dùng form tạo và sửa thông tin sách. Mở sửa từ menu U07. Các trường tiến độ, đánh giá và ngày hoàn thành tiếp tục được xử lý ở luồng chuyên biệt.
- U07 hiển thị thông tin, tiến độ, số liệu tính từ phiên đọc, liên kết bookmark và tab sổ tay/phiên/chương. Số liệu thay đổi theo dữ liệu tài khoản.
- U08 có đánh giá, cảm nghĩ, ngày hoàn thành, Lưu và Bỏ qua. Gợi ý chuyển bookmark xuất hiện sau khi lưu đối với sách có bookmark.

Kiểm tra đạt 17 test app và 11 lượt dựng ảnh 360 × 800. Hai test bổ sung kiểm tra sửa thông tin giữ tiến độ/đánh giá/ngày hoàn thành, từ chối số trang vượt giới hạn và ISBN trùng. Firestore Emulator đạt sáu ca cho cập nhật trang, sửa metadata và từ chối truy cập từ tài khoản khác.

Ảnh trước dùng fixture thư viện giản lược. Ảnh sau đã bổ sung đủ 22 đầu sách, 19 tác giả và 12 sách hoàn thành năm 2026 theo spec. Lịch sử phiên và chương sách nói vẫn là dữ liệu mô phỏng. Màu bìa dự phòng có thể khác các bìa mẫu Figma. U05 trong widget test hiển thị trạng thái camera giả lập. Quét ISBN, quyền camera và tra cứu qua mạng trên Android thật cần kiểm tra tích hợp.

- [Ảnh Figma · trước · sau U02–U08](../Readora_firmware/app/build/books-review/Readora-Figma-U02-U08.zip)
- [APK debug cho Android Emulator](../Readora_firmware/app/build/readora-figma-u02-u08-debug.apk)

## Lượt triển khai U25–U32 · 19/11/2026

Đã cập nhật Flutter cho Thiết bị và cá nhân (U25–U28) và Sách nói (U29–U32). Xem [spec màn hình](spec/06-screens.md), [spec IoT](spec/04-iot.md), [spec sách nói](spec/08-audiobook.md) và [nhật ký build, kiểm thử](spec/07-roadmap.md). Đối chiếu frame gốc đang chờ truy cập Figma.

## Lượt triển khai C06 và A03 · 19/11/2026

Đã đối chiếu C06 và A03 với frame Figma gốc. Khi khoá, đăng xuất hoặc đổi UID, app thu hồi trình phát tại máy và ngắt kết nối MQTT theo tài khoản. Yêu cầu AUTH-05 và ADMIN-02 được ghi nhận tại [spec tính năng](spec/01-features.md) và [nhật ký kiểm thử](spec/07-roadmap.md).

## Lượt triển khai U09–U12 · 19/11/2026

Đã cập nhật đếm ngược NFC, xác nhận chuyển phiên, xoá phiên kèm số liệu và thông báo phiên đọc Android. Xem [spec tính năng](spec/01-features.md), [spec màn hình](spec/06-screens.md) và [nhật ký build, kiểm thử](spec/07-roadmap.md).

## Lượt hoàn thiện sách nói U29–U32 · 19/11/2026

Đã đối chiếu frame gốc và cập nhật vị trí nghe, phiên nghe, phát lại từ Sổ tay, mini player, RSS và chọn lại file cho sách cũ. [Spec sách nói](spec/08-audiobook.md) · [Đối chiếu màn hình](spec/06-screens.md) · [Build và kiểm thử](spec/07-roadmap.md)

## Lượt hoàn thiện U18, U19 và U28 · 19/11/2026

Đã đối chiếu Figma và cập nhật biểu đồ thể loại/đánh giá, ghi streak cùng check-in, lịch U19 ở tab Trang chủ, nhắc 21:00 và công cụ demo của bản debug. [Spec tính năng](spec/01-features.md) · [Spec màn hình](spec/06-screens.md) · [Kiểm thử](spec/07-roadmap.md)

## Lượt sách, sổ tay, thiết bị và rà tổng · 20/11/2026

Đã triển khai sửa trạng thái/ngày, xóa sách và dữ liệu liên quan, nhãn U14–U16, truy vấn gần đây U17, chủ thiết bị A10–A11, Wi-Fi AP, giữ nút 5 giây và ngưỡng đèn chào BH1750. Các spec tương ứng và [Figma reference](FIGMA-REFERENCE.md#lượt-sách-sổ-tay-và-thiết-bị--20112026) ghi chi tiết. [Bảng đối chiếu 49 màn và phần build kế tiếp](spec/07-roadmap.md#đối-chiếu-toàn-bộ-project--20112026) ghi khoảng cách còn lại trước khi nghiệm thu.

## Đồng bộ sách, sổ tay, U06/U08/A01 · 20/11/2026

Hoàn thiện bộ đếm dữ liệu theo giao dịch, ngày đọc, ghi chú cuối và phép cộng tổng sách ở A01. [Kết quả triển khai và phần tiếp theo](spec/07-roadmap.md#lượt-tính-nhất-quán-dữ-liệu-sách-và-sổ-tay--20112026)

## Cập nhật T14, IoT, release và demo · 20/11/2026

T14 đã có hàng đợi cục bộ. IoT sử dụng cổng HTTPS xác minh tài khoản và firmware MQTT QoS 1. C03 thêm nhận diện Google, build release dùng keystore riêng. Tài khoản demo ghi bền trong Firebase Emulator. [Hạng mục triển khai và nghiệm thu](spec/07-roadmap.md)
