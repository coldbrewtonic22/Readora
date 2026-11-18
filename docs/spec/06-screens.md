# 06 — Danh sách màn hình & điều hướng

> **49 màn hình:** 6 chung (C), 32 người dùng (U01–U32), 11 quản trị (A). Mỗi màn có **chủ sở hữu** (trình bày, review). Quy tắc hình ảnh: [../mockup/MOCKUP-SPEC.md](../mockup/MOCKUP-SPEC.md). Yêu cầu: [01-features.md](01-features.md). Nội dung mẫu: [10-sample-data.md](10-sample-data.md). Route: [02-architecture.md §4](02-architecture.md#4-điều-hướng-go_router).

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

- **"Sách nói đang mở"** = trình phát đang nạp một sách nói (đang phát hoặc tạm dừng). Đây **không** phải phiên `active`: có thể vừa có phiên đọc đang chạy, vừa có sách nói đang mở ở trạng thái tạm dừng (dữ liệu mẫu lúc 20:15 đúng là như vậy). Không thể có phiên đọc đang chạy **và** sách nói đang phát cùng lúc (SES-06, [08-audiobook.md §6](08-audiobook.md#6-phiên-nghe--thống-kê)).
- **Thứ tự ưu tiên** dùng chung cho nút ĐỌC và thanh mini: **phiên đọc đang chạy > sách nói đang mở > không có gì**.

  | Tình huống | Nút ĐỌC (giữa thanh điều hướng) | Thanh mini |
  |---|---|---|
  | Có phiên đọc đang chạy (dù có sách nói đang mở hay không) | `night` + viền `lamp` + `menu_book` → U10 | **Mini session bar** (LED Ring mini + tên sách + đồng hồ + tạm dừng) → U10 |
  | Không có phiên đọc, có sách nói đang mở | `night` + viền `lamp` + `headphones` → U30 | **Mini player** (BookCover XS + tên sách + "Chương 12 · 18:42" + phát/tạm dừng) → U30 |
  | Không có gì | `primary` + `menu_book` → sheet "Chạm bookmark vào mặt sau điện thoại, hoặc chọn sách" liệt kê sách `reading` (sách nói có biểu tượng tai nghe, chọn → U30) | Không hiện |

- **Màn có thanh điều hướng dưới** (nằm trong `StatefulShellRoute`): U01, U02, U03, U07, U15, U16, U18, U19 (U19 thuộc nhánh Trang chủ — tab Trang chủ được chọn). Thanh mini **chỉ** hiện trên các màn này, nổi ngay trên thanh điều hướng.
- **Mọi màn khác** (C01–C06, U04–U06, U08–U14, U17, U20–U32) mở toàn màn hình phía trên shell: **không** có thanh điều hướng, **không** có thanh mini. Lý do: các màn theo luồng đã có nút chính ở đáy; U10/U30 chính là màn phiên/trình phát. U09, U31 là sheet nên giữ nguyên nền phía sau.

## 2. Màn hình chung

| ID | Tên | Chủ | Nội dung chính |
|---|---|---|---|
| C01 | Splash | Quân | Logo Readora + LED Ring nhỏ sáng dần; kiểm tra đăng nhập |
| C02 | Onboarding (3 trang) | Quân | ① Tủ sách & trích đoạn trong túi ② Chạm bookmark để bắt đầu đọc (nhắc mở khoá màn hình) ③ Xem hành trình đọc và nghe; Bỏ qua / Tiếp / Bắt đầu |
| C03 | Đăng nhập | Quân | Email, mật khẩu (hiện/ẩn), Đăng nhập, Đăng nhập với Google, Quên mật khẩu, Tạo tài khoản |
| C04 | Đăng ký | Quân | Tên hiển thị, email, mật khẩu, nhập lại mật khẩu; lỗi ngay dưới ô |
| C05 | Quên mật khẩu | Quân | Email → Gửi liên kết; trạng thái đã gửi |
| C06 | Tài khoản bị khoá | Quân | Biểu tượng `lock`, email, lý do khoá ("Spam đơn bookmark" — Gia Bảo), "Nếu bạn nghĩ đây là nhầm lẫn, liên hệ admin@readora.app.", Đăng xuất (Primary), Sao chép email admin (Text) |

## 3. Màn hình người dùng

| ID | Tên | Chủ | Nội dung chính |
|---|---|---|---|
| U01 | Trang chủ | Huy | "Chào buổi tối, Lan Chi" + avatar + kính lúp; thẻ Streak (12 ngày) và thẻ Hôm nay (vòng tiến độ 42/60 phút); thẻ Góc đọc (LED Ring nhỏ, tên, pill trạng thái, đèn); carousel Đang đọc (Karamazov, Sapiens, Chiến tranh và hòa bình — sách nói có nút "Nghe tiếp"); QuoteCard ngẫu nhiên; lối tắt Thêm sách, Check-in |
| U02 | Thư viện | Huy | Tab Đang đọc 3 · Muốn đọc 3 · Đã đọc 15 · Bỏ dở 1; chip lọc định dạng (Sách giấy · Ebook · Sách nói) + thể loại; sắp xếp; lưới/danh sách; nút "Tác giả"; FAB Thêm sách |
| U03 | Tác giả | Huy | Danh sách A–Z kèm số sách (Fyodor Dostoevsky · 4); chạm → danh sách sách |
| U04 | Thêm sách | Huy | 4 lựa chọn lớn: Quét mã ISBN · Tìm theo tên · Nhập tay · **Sách nói**; ô tìm theo tên + kết quả Google Books. Chọn Sách nói → sheet: "Tìm trên LibriVox" / "Chọn file từ máy" |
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
| U20 | Bookmark của tôi | Quân | 4 bookmark (10-sample-data §4): Bookmark xanh → Karamazov (Tự ghi), Bookmark đỏ → Sapiens (Chính hãng), RD-0009-1 → Why We Sleep và RD-0009-2 trống (Đặt dịch vụ · Đang giao); Ghi bookmark mới, Đặt bookmark cấu hình sẵn, Đơn của tôi |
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
| C · Auth | C01–C06 |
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
| Quân | 22 (C01–C06, U05, U09, U13, U14 phần quote, U20–U24, A02–A05, A07–A09) |

> U14 dùng chung nên được đếm cho Quân, Lộc và Nhi (51 lượt = 49 màn hình).
