# 06 — Danh sách màn hình & điều hướng

> **50 màn hình:** 7 chung (C), 32 người dùng (U01–U32), 11 quản trị (A). Mỗi màn có **chủ sở hữu** (trình bày, review). Quy tắc hình ảnh: [../mockup/MOCKUP-SPEC.md](../mockup/MOCKUP-SPEC.md). Yêu cầu: [01-features.md](01-features.md). Nội dung mẫu: [10-sample-data.md](10-sample-data.md). Route: [02-architecture.md §4](02-architecture.md#4-điều-hướng-go_router).

## 1. Bản đồ điều hướng

```
Splash ─► (lần đầu) Onboarding ─► Đăng nhập ⇄ Đăng ký / Quên mật khẩu
                                     │
                     ┌───────────────┴────────────────┐
                 role=user                        role=admin
                     │                                 │
   Thanh điều hướng User:                          Thanh điều hướng Admin:
   Trang chủ │ Thư viện │ (ĐỌC) │ Sổ tay │ Thống kê   Tổng quan │ Người dùng │ Danh mục │ Bookmark │ Thiết bị

   Avatar (U01) → Hồ sơ U27 → Cài đặt U28 / Bookmark U20 / Thiết bị U25 / Đơn U24 / Lịch sử phiên U12 / [Chế độ quản trị]*
   Kính lúp (U01, U02, U15) → Tìm kiếm U17
   Chạm NFC (mọi lúc) → U09 → U10 Phiên đọc → U11 Kết thúc
   Thêm sách U04 → U05 ISBN / tìm tên / U06 nhập tay / Sách nói → U29 LibriVox hoặc U32 File từ máy
   Sách nói: U07 "Nghe tiếp" · carousel U01 · mini player · chip mốc trong Sổ tay → U30 Trình phát ⇄ U31 sheet
                                                                             * chỉ hiện với admin
```

- **C03 → C07:** lối Đăng nhập quản trị vào A01 khi Admin hoạt động, chuyển C06 khi Admin bị khoá và hiện lỗi tại C07 khi tài khoản thiếu quyền.
- **"Sách nói đang mở"** = trình phát đang nạp một sách nói (đang phát hoặc tạm dừng). Đây **không** phải phiên `active`: có thể vừa có phiên đọc đang chạy, vừa có sách nói đang mở ở trạng thái tạm dừng (dữ liệu mẫu lúc 20:15 đúng là như vậy). Không thể có phiên đọc đang chạy **và** sách nói đang phát cùng lúc (SES-06, [08-audiobook.md §6](08-audiobook.md#6-phiên-nghe--thống-kê)).
- **Thứ tự ưu tiên** dùng chung cho nút ĐỌC và thanh mini: **phiên đọc đang chạy > sách nói đang mở > không có gì**.

  | Tình huống | Nút ĐỌC (giữa thanh điều hướng) | Thanh mini |
  |---|---|---|
  | Có phiên đọc đang chạy (dù có sách nói đang mở hay không) | `night` + viền `lamp` + `menu_book` → U10 | **Mini session bar** (LED Ring mini + tên sách + đồng hồ + tạm dừng) → U10 |
  | Không có phiên đọc, có sách nói đang mở | `night` + viền `lamp` + `headphones` → U30 | **Mini player** (BookCover XS + tên sách + "Chương 12 · 18:42" + phát/tạm dừng) → U30 |
  | Không có gì | `primary` + `menu_book` → sheet "Chạm bookmark vào mặt sau điện thoại, hoặc chọn sách" liệt kê sách `reading` (sách nói có biểu tượng tai nghe, chọn → U30) | Không hiện |

- **Màn có thanh điều hướng dưới** (nằm trong `StatefulShellRoute`): U01, U02, U03, U07, U15, U16, U18, U19 (U19 thuộc nhánh Trang chủ — tab Trang chủ được chọn). Thanh mini **chỉ** hiện trên các màn này, nổi ngay trên thanh điều hướng.
- **Mọi màn khác** (C01–C07, U04–U06, U08–U14, U17, U20–U32) mở toàn màn hình phía trên shell: **không** có thanh điều hướng, **không** có thanh mini. Lý do: các màn theo luồng đã có nút chính ở đáy; U10/U30 chính là màn phiên/trình phát. U09, U31 là sheet nên giữ nguyên nền phía sau.

## 2. Màn hình chung

| ID | Tên | Chủ | Nội dung chính |
|---|---|---|---|
| C01 | Splash | Quân | Logo Readora + LED Ring nhỏ sáng dần; kiểm tra đăng nhập |
| C02 | Onboarding (3 trang) | Quân | ① Tủ sách & trích đoạn trong túi ② Chạm bookmark để bắt đầu đọc (nhắc mở khoá màn hình) ③ Xem hành trình đọc và nghe; Bỏ qua / Tiếp / Bắt đầu |
| C02 (xem lại) | Giới thiệu Readora | Huy | AUTH-10. Mở từ nút **Xem giới thiệu** ở góc trên C03 hoặc biểu tượng sách mở trên U01. Dùng lại ba trang C02, có nút **Đóng** để trở về màn trước. |
| C03 | Đăng nhập | Quân | Email, mật khẩu (hiện/ẩn), Đăng nhập, Đăng nhập với Google, Quên mật khẩu, Tạo tài khoản, Đăng nhập quản trị → C07 |
| C04 | Đăng ký | Quân | Tên hiển thị, email, mật khẩu, nhập lại mật khẩu; lỗi ngay dưới ô |
| C05 | Quên mật khẩu | Quân | Email → Gửi liên kết; trạng thái đã gửi |
| C06 | Tài khoản bị khoá | Quân | Biểu tượng `lock`, email, lý do khoá ("Spam đơn bookmark" — Gia Bảo), "Nếu bạn nghĩ đây là nhầm lẫn, liên hệ admin@readora.app.", Đăng xuất (Primary), Sao chép email admin (Text) |
| C07 | Đăng nhập quản trị | Quân | Email/mật khẩu, hiện/ẩn mật khẩu, Quên mật khẩu → C05, Về đăng nhập → C03. Khi xác thực, khoá nút và ô nhập. Báo lỗi chung nếu sai thông tin, báo "Tài khoản chưa được cấp quyền quản trị" cho hồ sơ User hoặc thiếu hồ sơ. Admin hoạt động → A01, Admin bị khoá → C06. |

## 3. Màn hình người dùng

| ID | Tên | Chủ | Nội dung chính |
|---|---|---|---|
| U01 | Trang chủ | Huy | "Chào buổi tối, Lan Chi" + avatar + kính lúp; thẻ Streak (12 ngày) và thẻ Hôm nay (vòng tiến độ 42/60 phút); thẻ Góc đọc (LED Ring nhỏ, tên, pill trạng thái, đèn); carousel Đang đọc (Karamazov, Sapiens, Chiến tranh và hòa bình — sách nói có nút "Nghe tiếp"); QuoteCard ngẫu nhiên; lối tắt Thêm sách, Check-in |
| U02 | Thư viện | Huy | Tab Đang đọc 3 · Muốn đọc 3 · Đã đọc 15 · Bỏ dở 1; chip lọc định dạng (Sách giấy · Ebook · Sách nói) + thể loại; sắp xếp; lưới/danh sách; nút "Tác giả"; FAB Thêm sách |
| U03 | Tác giả | Huy | Danh sách A–Z kèm số sách (Fyodor Dostoevsky · 4); chạm → danh sách sách |
| U04 | Thêm sách | Huy | 4 lựa chọn lớn: Quét mã ISBN · Tìm theo tên · Nhập tay · **Sách nói**; ô tìm theo tên hoặc tác giả + kết quả Google Books. Lỗi nguồn hiện riêng với trạng thái kết quả trống. Chọn Sách nói → sheet: "Tìm trên LibriVox" / "Chọn file từ máy" |
| U05 | Quét ISBN | Quân | Camera, khung quét, đèn flash, nhập ISBN tay, trạng thái "Đang tra cứu…" |
| U06 | Thông tin sách (form) | Huy | Bìa, tên, tên gốc, tác giả (chip), ISBN, số trang, NXB, năm, định dạng, thể loại, trạng thái, ngày; nhãn nguồn dữ liệu |
| U07 | Chi tiết sách | Huy | Header bìa L + tên (display) + tên gốc + tác giả + sao; tiến độ; số liệu (giờ, phiên, tốc độ); bookmark; nút chính; tab Sổ tay / Phiên đọc. **Biến thể sách nói:** tiến độ theo thời lượng ("còn 54 giờ 20 phút"), nút "Nghe tiếp", tab **Chương**, dòng "Sách nói từ LibriVox — miền công cộng" hoặc "File trên máy này" |
| U08 | Đọc xong sách | Huy (+ Lộc) | Ăn mừng nhẹ; Rating 32; ô "Cảm nghĩ sau khi đọc xong"; ngày hoàn thành; gợi ý "Chuyển bookmark sang sách khác?" **chỉ khi sách đang gắn bookmark** (*Hai số phận* trong dữ liệu mẫu không có → ẩn) |
| U09 | Chạm bookmark (sheet) | Quân | "Đã nhận bookmark"; BookCover M có ruy băng; "Trang 298/980 · lần đọc trước: hôm qua"; ghi chú gần nhất; Bắt đầu đọc (đếm ngược 3 giây); Mở sách. Biến thể: thẻ kho, chưa gán, của người khác, thu hồi |
| U10 | Phiên đọc | Lộc | **Màn đặc trưng:** nền `night`, LED Ring lớn + đồng hồ 42:18 + "Hôm nay 42/60 phút"; tên sách + "Bắt đầu từ trang 298"; pill góc đọc; nút nhanh Chụp trích đoạn · Ghi chú · Độ sáng; Tạm dừng (Night outline) + Kết thúc (Lamp). 3 trạng thái: Đang đọc · Tạm dừng — bạn đã rời góc đọc · Góc đọc offline |
| U11 | Kết thúc phiên | Lộc | Thời gian thực đọc, thời gian tạm dừng; trang bắt đầu → trang cuối (bước ±); "Cảm nghĩ sau phiên đọc"; Lưu phiên; "Đã check-in hôm nay" |
| U12 | Lịch sử phiên | Lộc | Nhóm theo ngày; phiên đọc: trang; phiên nghe: biểu tượng `headphones` + chương; biểu tượng nguồn NFC/thủ công/trình phát |
| U13 | Chụp trích đoạn (OCR) | Quân | Camera/chọn ảnh → cắt → danh sách dòng có ô chọn, Chọn tất cả, xem trước → Tiếp |
| U14 | Soạn entry | Quân (quote) / Lộc (note) / Nhi (đánh dấu sách nói) | Chuyển Trích đoạn ⇄ Ghi chú; sách; nội dung (`quote-italic` cho trích đoạn); trang; cảm nghĩ; loại ghi chú. **Biến thể đánh dấu sách nói** (bottom sheet trên U30): dòng mốc "Chương 12 · 18:42" + nút nghe lại 10 giây, "Câu bạn nghe được", "Cảm nghĩ", loại |
| U15 | Sổ tay | Nhi | Lọc Tất cả · Trích đoạn · Ghi chú; lọc sách; QuoteCard/NoteCard; entry sách nói có chip ▶ mốc |
| U16 | Chi tiết entry | Nhi | Toàn văn, cảm nghĩ, sách (→ U07), phiên liên quan, ngày, chip mốc; Sửa · Sao chép · Chia sẻ · Xoá |
| U17 | Tìm kiếm | Nhi | Ô tìm tự focus; chip phạm vi; tìm gần đây (lúc chưa gõ — không bắt buộc vẽ mockup); kết quả nhóm theo loại, tô sáng; bộ lọc (sheet); ví dụ `hanh phuc` → 1 kết quả *Đêm trắng* |
| U18 | Thống kê | Nhi | Bộ chọn năm 2026; 4 thẻ (12 cuốn · 191 giờ · 142 mục · 19 giờ nghe); sách hoàn thành Tháng/Quý; thời gian Ngày/Tuần cột chồng Đọc/Nghe/Thủ công + lớp "Đang chạy" (STAT-10, số liệu 10-sample-data §6b); lịch nhiệt 12 tuần; tốc độ 38 trang/giờ · 6.535 trang năm nay; thể loại; phân bố sao năm 2026 (7 × 5★, 5 × 4★). Không có kính lúp |
| U19 | Check-in & lịch | Huy | Streak 12 / dài nhất 21; lịch tháng heat; chạm ngày → chi tiết; Check-in hôm nay → sheet |
| U20 | Bookmark của tôi | Quân | 4 bookmark (10-sample-data §4): Bookmark xanh → Karamazov (Tự ghi), Bookmark đỏ → Sapiens (Chính hãng), RD-0009-1 → Why We Sleep và RD-0009-2 trống (Đặt dịch vụ · Đang giao); Ghi bookmark mới, Đặt bookmark cấu hình sẵn, Đơn của tôi; menu thẻ đã thu hồi có Khôi phục bookmark khi đủ quyền |
| U21 | Ghi bookmark | Quân | Chọn sách → minh hoạ đặt thẻ vào mặt sau → đang ghi → thành công / lỗi |
| U22 | Gán sách cho bookmark | Quân | Danh sách sách **giấy** (ưu tiên Đang đọc) có ô tìm; Lưu |
| U23 | Đặt bookmark cấu hình sẵn | Quân | Chọn nhiều sách giấy; số bookmark trống; người nhận, SĐT, địa chỉ, ghi chú; "Không thanh toán trong app"; Gửi yêu cầu |
| U24 | Đơn của tôi | Quân | Danh sách đơn (`RD-0009` Đã gửi); chi tiết: dòng thời gian, sách; Huỷ (khi Chờ xử lý) |
| U25 | Thiết bị của tôi | Lộc | Góc đọc phòng ngủ (online, Có người); Liên kết thiết bị → quét QR |
| U26 | Chi tiết thiết bị | Lộc | Trạng thái online/presence/lux; đèn: Tự động/Đọc/Tắt/Thử + độ sáng; cài đặt: tự tạm dừng sau, ngưỡng sáng, đèn chào; đổi tên; mặc định; Gỡ liên kết |
| U27 | Hồ sơ | Huy | Avatar, tên, email; số liệu tóm tắt; lối vào; Đăng xuất |
| U28 | Cài đặt | Huy | Switch tự tạm dừng + lối tắt "Tạm dừng sau · 2 phút · Góc đọc phòng ngủ" → U26; mục tiêu đọc 60 phút; Switch nhắc check-in 21:00; giao diện Sáng/Tối/Theo hệ thống; Về Readora; Phiên bản 1.0.0 (AUTH-08, giá trị ở 10-sample-data §4) |
| U29 | Khám phá sách nói (LibriVox) | Nhi | Ô tìm "Tìm theo tên hoặc tác giả (tiếng Anh)"; Segmented Tên/Tác giả; gợi ý 7 tác phẩm (10-sample-data §7; 2 cuốn đã có → "Đã có trong thư viện"); kết quả (BookCover S, tên, tác giả, `English · 61 giờ · 365 chương`); sheet chi tiết + [Thêm vào thư viện]; ghi công LibriVox. Trạng thái: chưa tìm · đang tải · không có kết quả · lỗi mạng |
| U30 | Trình phát sách nói | Nhi | Nền `night`; thu nhỏ (`expand_more`) + "Đang nghe"; BookCover L; tên sách (`book-title`, `night-ink`) + tên chương; thanh tua + `18:42` / `24:10`; hàng điều khiển: chương trước (`skip_previous`) · −10 (`replay_10`) · **Phát/Tạm dừng (Lamp, 72)** · +30 (`forward_30`) · chương sau (`skip_next`); hàng phụ: tốc độ `1.25×` · hẹn giờ · danh sách chương · **Đánh dấu** (`bookmark_add`). Trạng thái: đang phát · tạm dừng · đang tải · lỗi mạng · file không có trên máy này |
| U31 | Chương & hẹn giờ (sheet) | Nhi | Tab Chương (danh sách, chương hiện tại tô `lamp-soft`, ✓ chương đã xong, thời lượng) / Tab Hẹn giờ (Tắt · 15 · 30 · 45 · 60 phút · Hết chương này) |
| U32 | Thêm sách nói từ máy | Nhi | Chọn file → danh sách track (kéo thả `drag_indicator`, đổi tên chương, thời lượng) → tên, tác giả, thể loại → Lưu. Trạng thái: đang copy (tiến độ n/N) · cảnh báo > 500 MB |

## 4. Màn hình quản trị

| ID | Tên | Chủ | Nội dung chính |
|---|---|---|---|
| A01 | Tổng quan hệ thống | Nhi | 7 người dùng (5 hoạt động 7 ngày) · 85 sách · 382 giờ · 2/3 thiết bị online · 2 đơn chờ; biểu đồ người dùng mới theo tuần; "Về chế độ đọc" |
| A02 | Người dùng | Quân | Tìm; lọc Hoạt động/Bị khoá/Admin; dòng: avatar, tên, email, vai trò, trạng thái, hoạt động cuối |
| A03 | Chi tiết người dùng | Quân | Hồ sơ; số liệu tổng hợp; khối "Admin không xem được sách, sổ tay và phiên đọc của người dùng."; Khoá/Mở khoá (sheet lý do); Cấp/Thu quyền admin |
| A04 | Danh mục sách | Quân | Tìm; lọc Chưa xác minh (9)/Đã xác minh; dòng: bìa, tên, tác giả, ISBN, nguồn, huy hiệu |
| A05 | Sửa sách trong danh mục | Quân | Form như U06 + "Đánh dấu đã xác minh"; Xoá |
| A06 | Thể loại | Huy | 13 thể loại, kéo thả sắp xếp, bật/tắt, thêm/sửa |
| A07 | Đơn bookmark | Quân | Tab trạng thái; dòng: mã đơn, khách, số bookmark, ngày, trạng thái |
| A08 | Xử lý đơn | Quân | Khách + giao hàng; item với nút "Ghi thẻ" (✓ khi xong); chuyển trạng thái; huỷ có lý do; lịch sử |
| A09 | Kho bookmark | Quân | Bộ đếm (chưa nhận/đã nhận); Ghi hàng loạt; danh sách |
| A10 | Thiết bị IoT | Lộc | 3 thiết bị: tên, deviceId, chủ, chấm online, firmware; Đăng ký thiết bị |
| A11 | Đăng ký / chi tiết thiết bị | Lộc | Đăng ký: tên → deviceId → QR + `secrets.h`; Chi tiết: trạng thái, chủ, Gửi lệnh thử đèn, Thu hồi, Xoá |

## 5. Trạng thái bắt buộc vẽ trong mockup

| Màn hình | Trạng thái thêm |
|---|---|
| U01 | Người dùng mới (chưa sách, chưa thiết bị) |
| U02 | Thư viện rỗng |
| U07 | Biến thể sách nói |
| U09 | Thẻ kho chưa có chủ; thẻ của người khác |
| U10 | Đang đọc; Tạm dừng do rời góc đọc; Góc đọc offline |
| U13 | Nhận dạng thất bại |
| U14 | Biến thể đánh dấu sách nói |
| U15 | Sổ tay rỗng |
| U17 | Không có kết quả |
| U18 | Chưa đủ dữ liệu |
| U21 | Đang chờ chạm; Thành công; Lỗi ghi thẻ |
| U29 | Không có kết quả; Lỗi mạng |
| U30 | Đang phát; Tạm dừng; Đang tải; File không có trên máy này |
| A08 | Đang ghi thẻ từng item |
| Mini session bar | Không cần khung riêng: mọi màn có thanh điều hướng lúc 20:15 đã hiện nó |
| Mini player | Chỉ ở trang **U · Home & Library** (U02 biến thể) và **U · Audiobook** (U01 minh hoạ), theo thời điểm 07:35 ngày 10/11 ([10-sample-data.md §4b](10-sample-data.md#4b-thời-điểm-minh-hoạ-mini-player-sáng-thứ-ba-10112026-0735)) |

## 6. Trang Figma

| Trang Figma | Màn hình |
|---|---|
| Cover | Bìa |
| Design System | Token, chữ, biểu tượng, component |
| C · Auth | C01–C07 |
| U · Home & Library | U01–U08 |
| U · Reading | U09–U12 |
| U · Notebook & Search | U13–U17 |
| U · Stats & Check-in | U18, U19 |
| U · Bookmarks & Devices | U20–U26 |
| U · Profile & Settings | U27, U28 + vài màn ở chế độ tối |
| **U · Audiobook** *(mới)* | U29–U32 + U01 minh hoạ Mini player (U07 biến thể sách nói nằm ở Home & Library, U14 biến thể đánh dấu nằm ở Notebook & Search) |
| A · Admin | A01–A11 |

## 7. Thống kê theo người

| Thành viên | Số màn hình |
|---|---|
| Huy | 11 (U01–U04, U06–U08, U19, U27, U28, A06) |
| Lộc | 8 (U10–U12, U14 phần note, U25, U26, A10, A11) |
| Nhi | 10 (U14 phần đánh dấu sách nói, U15–U18, U29–U32, A01) |
| Quân | 23 (C01–C07, U05, U09, U13, U14 phần quote, U20–U24, A02–A05, A07–A09) |

> U14 dùng chung nên được đếm cho Quân, Lộc và Nhi (52 lượt = 50 màn hình).

## Đối chiếu Flutter với Figma — 19/11/2026

| Màn | Trạng thái đã đưa vào lượt đối chiếu |
|---|---|
| U01, U10–U12 | Trang chủ, phiên đang chạy/tạm dừng/offline, kết thúc phiên và lịch sử |
| U13 | Chọn camera hoặc ảnh, nhận dạng và chọn dòng, xem trước, lỗi có chụp lại/gõ tay |
| U14 | Trích đoạn từ OCR, ghi chú và sheet đánh dấu sách nói |
| U15, U16 | Sổ tay có dữ liệu/rỗng, lọc loại/sách/yêu thích, chi tiết giữ thanh điều hướng và thanh phiên đọc khi có phiên |
| U17 | Tìm có kết quả, tô sáng từ khóa không dấu, chọn phạm vi, bộ lọc và không có kết quả |
| U20–U21, U24 | Bookmark của tôi, các bước ghi mới, danh sách và chi tiết đơn |
| A07–A09 | Hàng đợi và tab Đã hủy, chờ chạm/đang ghi thẻ theo đơn, tồn kho |

U13 sử dụng giao diện camera hệ thống sau khi nhấn nút chụp. U14 ghi chú dùng cùng cấu trúc màn soạn. Ảnh đối chiếu Flutter dùng viewport 360 × 800 và dữ liệu mẫu. Xem [danh sách ZIP và APK](07-roadmap.md#nhật-ký-build-flutter--19112026).

## Lượt đối chiếu U22–U23 — 19/11/2026

U22 đã chỉnh bìa sách, trạng thái đang gán và nhãn bookmark từ đơn đang giao. Luồng chọn sách tiếp tục chỉ nhận sách giấy và ưu tiên nhóm đang đọc. U23 đã chỉnh bìa, checkbox chọn nhiều và khoảng cuộn form người nhận. Địa chỉ dùng ô hai dòng có thể cuộn khi nội dung dài hơn. Gửi yêu cầu tiếp tục dùng mã yêu cầu ổn định để thử lại.

Ba frame Figma dùng làm chuẩn là U22 74:21, U23 79:178 và U23 người nhận 79:262. Dữ liệu U23 minh họa lúc tạo RD-0009, khi Why We Sleep chưa có bookmark. Ảnh và thao tác dựng bằng widget test có dữ liệu mô phỏng.

- [Ảnh Figma · trước · sau](../../Readora_firmware/app/build/order-review/Readora-Figma-U22-U23.zip)
- [APK debug Android Emulator](../../Readora_firmware/app/build/readora-figma-u22-u23-debug.apk)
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

- [Ảnh Figma · trước · sau U02–U08](../../Readora_firmware/app/build/books-review/Readora-Figma-U02-U08.zip)
- [APK debug cho Android Emulator](../../Readora_firmware/app/build/readora-figma-u02-u08-debug.apk)

## Đối chiếu triển khai U09, U18 và U19 · 19/11/2026

- U09 · Ảnh Flutter 360 × 800 cho đủ năm trạng thái. Bộ ảnh kèm ba ảnh Android cũ cho thẻ đã gán, thẻ kho và thẻ của người khác.
- U18 · Ảnh biểu đồ thời gian đang chạy/đã lưu và màn chưa đủ dữ liệu. Biểu đồ đọc/nghe/thủ công có ba khoảng và chạm cột xem số phút.
- U19 · Ảnh lịch khi đang đọc, sau khi lưu và sheet check-in thủ công có chọn sách. Các lượt dựng dùng spec mockup và fixture; phiên làm việc này chưa mở được file Figma để đối chiếu từng điểm ảnh.

[Bộ ảnh 360 × 800 và ảnh Android U09 cũ](../../Readora_firmware/app/build/reading-review/Readora-U09-U18-U19.zip)

## Đối chiếu triển khai U25–U32 · 19/11/2026

Rà Flutter theo mockup spec của ba trang U · Bookmarks & Devices, U · Profile & Settings và U · Audiobook. U25/U26 dùng asset vòng thiết bị đã lưu. Ảnh Flutter 360 × 800 có cặp trước/sau cho U25–U31 và ảnh sau cho U32. Bộ ảnh còn có biến thể chưa liên kết góc đọc, chi tiết LibriVox, lỗi phát, file thiếu, hẹn giờ và đang sao chép. Frame Figma gốc và mã frame của lượt này đang chờ xác minh vì file chưa mở được từ phiên triển khai.

[Bộ ảnh Flutter U25–U32](../../Readora_firmware/app/build/device-audio-review/Readora-U25-U32-Flutter.zip)

## Đối chiếu C06 và A03 · 19/11/2026

- C06 · Căn email, thẻ lý do, biểu tượng và nhóm nút theo [frame 87:288](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=87-288).
- A03 · Rà nút quay lại, badge trạng thái, thẻ thông tin tổng hợp và thông báo quyền riêng tư theo [frame 90:274](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=90-274).
- Sheet khoá · Tiêu đề theo tên tài khoản, lý do bắt buộc, nút khoá màu nguy hiểm và nút huỷ theo [frame 90:359](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=90-359).
- Bộ ảnh 360 × 800 có Figma, Flutter trước và Flutter sau. Bộ ảnh Flutter dùng widget test. Thanh trạng thái thật của Android nằm ngoài ảnh widget. Hai ảnh A03 trước sửa thiếu ngày hoạt động do fixture cũ; ảnh sau dùng các mốc tương đối theo mockup.

[Ảnh C06 và A03](../../Readora_firmware/app/build/account-lock-review/Readora-C06-A03-Figma-Flutter.zip)

## Đối chiếu U09–U12 · 19/11/2026

| Màn | Frame Figma | Hành vi đã cập nhật |
|---|---|---|
| U09 | [Sheet bookmark](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=52-451) | Ghi chú gần nhất, đếm ngược 3 giây và huỷ khi đóng sheet |
| U10 | [Đang đọc](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=53-320) | Chọn sách khác từ menu và xác nhận chuyển phiên |
| U11 | [Kết thúc phiên](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=54-423) | Lưu phiên cũ trước khi chuyển sách, hoặc mở từ nút Kết thúc trên Android |
| U12 | [Lịch sử phiên](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=54-484) | Chạm hoặc nhấn giữ phiên đã lưu để mở thao tác xoá và xác nhận |

Bộ ảnh 360 × 800 gồm frame gốc, ảnh Flutter trước và ảnh widget test sau. Ảnh sau dùng bìa dự phòng, dữ liệu mô phỏng và phần nội dung của app. U12 minh hoạ hai dòng dữ liệu. [Bộ ảnh đối chiếu](../../Readora_firmware/app/build/session-flow-review/Readora-U09-U12-Figma-Flutter.zip)

## Đối chiếu trực tiếp U29–U32 · 19/11/2026

| Màn | Frame gốc | Cập nhật Flutter |
|---|---|---|
| U29 | [Khám phá](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=55-22) | Ô tìm, bộ chọn tên/tác giả, danh sách và nhãn sách đã có |
| U30 | [Trình phát](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=56-235) · [Thiếu file](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=56-462) | Thanh tua và điều khiển theo frame, chọn lại file cho chính cuốn đang mở |
| U31 | [Chương](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=57-403) · [Hẹn giờ](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=57-468) | Sheet với hai tuỳ chọn, chương hiện tại, chương đã phát hết và thời gian hẹn còn lại |
| U32 | [Chọn file](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=58-630) · [Sắp xếp](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=58-663) | Chọn file, thứ tự, tên chương, thông tin sách và tiến độ sao chép |
| U01 | [Minh hoạ mini player](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=57-519) | Mini player có bìa nhỏ, mốc nghe và nút phát/tạm dừng |

Ảnh Flutter dùng dữ liệu kiểm thử ở 360 × 800. Dữ liệu hồ sơ, bìa dự phòng và thanh trạng thái hệ thống có thể khác frame mẫu. [Bộ ảnh Figma · Flutter trước · Flutter sau](../../Readora_firmware/app/build/audiobook-flow-review/Readora-U29-U32-Figma-Flutter.zip)

## Đối chiếu U18, U19 và U28 · 19/11/2026

| Màn | Frame Figma dùng để đối chiếu | Luồng Flutter |
|---|---|---|
| U18 | [Tổng quan](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=71-375) · [Thể loại và sao](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=71-1565) · [Trống](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=70-299) | Chọn năm, biểu đồ dữ liệu đã lưu và lớp phiên đang chạy |
| U19 | [Lịch](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=73-471) · [Chi tiết ngày](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=73-684) · [Nhập tay](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=73-916) | Tab Trang chủ, lớp mini theo phiên, sheet ngày và chọn Hôm nay/Hôm qua |
| U28 | [Cài đặt](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=83-104) · [Cuộn xuống](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=83-182) | Mô tả nhắc 21:00 và dòng phiên bản riêng |

Ảnh Flutter dùng fixture 360 × 800. Thanh trạng thái hệ điều hành, thứ tự cuộn và bìa tải từ dữ liệu có thể khác frame mẫu. [Bộ ảnh đối chiếu](../../Readora_firmware/app/build/progress-flow-review/Readora-U18-U19-U28-Figma-Flutter.zip)

## Đối chiếu U06–U07, U14–U17, U25–U26, A10–A11 · 20/11/2026

- U06 sửa metadata. U07 thêm mục sửa trạng thái, ngày và xác nhận xóa hai bước trong menu. Đây là các thao tác dùng thành phần hiện có của Readora khi Figma chưa có frame phụ.
- U14 có ô nhập nhãn, U15 và U16 hiện nhãn theo từng mục. U17 thêm truy vấn gần đây khi ô tìm rỗng.
- U25/U26 dùng giao diện thiết bị của chủ sở hữu. A10 hiện chủ thiết bị. A11 chi tiết hiện chủ, trạng thái online, thử đèn, thu hồi và xóa. Khi vừa đăng ký, A11 hiện thêm QR và cấu hình mẫu.
- Ảnh và node gốc nằm trong [Figma reference](../FIGMA-REFERENCE.md#lượt-sách-sổ-tay-và-thiết-bị--20112026).

## Cập nhật U06, U08 và A01 · 20/11/2026

- U06 có phần Trạng thái và ngày đọc dưới nhóm thể loại. Chọn ngày dùng date picker cùng bộ giao diện. Điều chỉnh metadata và ngày được lưu trong cùng giao dịch.
- U08 có thể mở lại từ menu U07 bằng **Sửa cảm nghĩ cuối**, dùng bố cục đánh giá và ngày hiện có. Chỉnh lại cảm nghĩ không cộng thêm sách hoàn thành.
- A01 giữ bố cục thẻ Figma. Nhãn ô sách chuyển từ **sách trong danh mục** trong frame sang **sách trong thư viện**, theo tổng hồ sơ ở dữ liệu mẫu. A04 vẫn là màn quản lý danh mục ISBN.

## C03, U06/U14, U26, A10–A11 và U28 · 20/11/2026

C03 thêm logo Google theo yêu cầu nhận diện chính thức. U06 và U14 giữ form, thông báo lưu trên máy. Mục hiện trạng thái chờ hoặc lỗi trong thư viện và sổ tay. U26/A10/A11 hiện trạng thái kết nối lại và sử dụng firmware từ gateway. U28 mở menu debug sau bảy lần chạm, có hai xác nhận khi thay bộ dữ liệu demo emulator.

[Frame và ảnh đối chiếu](../FIGMA-REFERENCE.md)

## Rà giao diện tích hợp · 20/11/2026

| Màn | Frame | Điều chỉnh |
| --- | --- | --- |
| C01 | `86:21` | Vòng LED 100 × 100 từ Figma, tên Readora dùng Literata và tagline căn giữa. Splash Android khi khởi động lạnh cũng dùng vòng Readora và màu nền theo chế độ hệ thống. |
| U01 rỗng | `48:726` | Hướng dẫn thêm sách, liên kết góc đọc và chạm bookmark theo đúng biến thể người dùng mới. Giữ lối tắt Check-in và Bookmark phía dưới. |
| A01 | `90:21` | Thẻ số liệu thay đổi chiều cao theo nội dung, biểu đồ tuần có trục và ngày so le. Thể loại và Đăng xuất ở menu avatar. Số sách tổng hợp từ hồ sơ nên nhãn Flutter là “sách trong thư viện”. |
| A06 | `91:262` | Dòng thứ tự, chỉnh sửa, bật/tắt và nút Thêm. Preview có 13 thể loại để xem, mode Firebase mới ghi dữ liệu. |
| U01, U10, U25, U26 | `53:458`, `80:269` | Phân biệt chưa nhận trạng thái hiện diện, vắng và mất kết nối. |

## Đăng nhập quản trị C07 · 20/11/2026

C03 → **Đăng nhập quản trị** → C07. Admin đang hoạt động đi A01. Admin bị khoá đi C06. Tài khoản thường sau khi xác thực ở C07 nhận thông báo và ở lại màn sau khi app đóng phiên. C05 quay về màn đăng nhập đã mở nó.

[Mockup C07](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=136-204) · [Ảnh so sánh Android và Figma](../../Readora_firmware/app/build/admin-auth-review/Readora-C03-C07-Figma-Android.png)

## Quay lại từ các màn đọc và sách nói · 24/11/2026

- **U12** hiển thị nút quay lại theo Figma. Nút trở về màn đã mở U12 hoặc về Trang chủ khi U12 là màn gốc. Sau khi lưu phiên, U11 được thay bằng U12 và giữ màn phía dưới nếu có.
- **U10, U11, U07, U32** có lối quay lại cả khi màn đứng một mình. U07 và U32 dùng Thư viện làm đích khi không còn màn trước. U11 về màn Đọc trong trường hợp đó.
- Đã rà các route toàn màn hình và các luồng điều hướng thay màn của người đọc và quản trị. Kiểm thử Flutter xác nhận nút U12 trở về Hồ sơ sau khi mở từ Hồ sơ và về Trang chủ khi mở trực tiếp.

## Phản hồi khi tải hồ sơ ở C03 và C07 · 28/11/2026

C03 và C07 dùng cùng luồng tải hồ sơ sau xác thực. App vào U01, A01 hoặc C06 ngay khi có hồ sơ máy chủ phù hợp. Màn đăng nhập dùng vùng lỗi hiện có để báo khi Firestore phản hồi quá chậm. C07 vẫn đóng phiên của tài khoản thiếu quyền Admin.
