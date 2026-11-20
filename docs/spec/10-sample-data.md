# 10 — Dữ liệu mẫu (mockup + seed demo)

> **Một bộ dữ liệu duy nhất** cho cả mockup Figma (Claude Chat) và công cụ seed dữ liệu demo trong app (Nhi, STAT). Mọi màn hình, mọi biểu đồ phải khớp các con số ở đây. Nguồn gốc: danh sách sách yêu thích của Quân ([../Books.md](../Books.md)), đã chuẩn hoá ngày 18/11/2026.

## 1. Quy ước

- **Thời điểm "hiện tại" trong mockup:** tối **thứ Tư 11/11/2026, 20:15**. Phiên đọc đang chạy nên mọi tiến độ là giá trị **trước khi lưu phiên** (Karamazov đang ở trang **298**). Chỉ hai ngoại lệ có thời điểm riêng: U09 (lúc chạm bookmark, **19:33**) và khung minh hoạ Mini player (§4b).
- **Người dùng mẫu:** **Lan Chi** — `lanchi@example.com`, role `user`.
- **Tên sách:** dùng **tên bản dịch tiếng Việt** khi chắc chắn có bản dịch phổ biến; nếu không chắc → **giữ tên tiếng Anh**.
- **Số trang:** xấp xỉ, chỉ để demo (không cần khớp ấn bản thật).
- **Bìa:** luôn là **BookCover tự vẽ** (không dùng ảnh bìa thật). Màu = `cover/((index − 1) % 8 + 1)` theo cột `#` để mockup ổn định (app thật dùng `hash(title) % 8`).
- **Trích đoạn:** **chỉ** lấy từ tác phẩm **miền công cộng** và **tự dịch** từ nguyên tác (bản dịch tiếng Việt đã xuất bản có bản quyền của dịch giả). Cột "PD" = public domain.
- Hai cuốn trong danh sách gốc có tên nhạy cảm khi trình bày trước lớp đã được thay: *The Subtle Art of Not Giving a F\*ck* → **Nhà giả kim**; *Why Men Love Bitches* → **Tư duy nhanh và chậm**.

## 2. Thể loại (seed `genres`)

| id | Tên | order |
|---|---|---|
| `vn-lit` | Văn học Việt Nam | 1 |
| `world-lit` | Văn học nước ngoài | 2 |
| `mystery` | Trinh thám | 3 |
| `self-help` | Kỹ năng sống | 4 |
| `psychology` | Tâm lý | 5 |
| `science` | Khoa học | 6 |
| `history` | Lịch sử | 7 |
| `philosophy` | Triết học | 8 |
| `business` | Kinh tế | 9 |
| `children` | Thiếu nhi | 10 |
| `comics` | Truyện tranh | 11 |
| `tech` | Công nghệ | 12 |
| `other` | Khác | 13 |

## 3. Thư viện 22 cuốn của Lan Chi

Viết tắt trạng thái: **R** đang đọc · **W** muốn đọc · **F** đã đọc · **A** bỏ dở. Định dạng: 📖 `paper` · 📱 `ebook` · 🎧 `audio` (biểu tượng chỉ dùng trong tài liệu này, **không** dùng emoji trong app).

| # | Tên hiển thị | Tên gốc | Tác giả | Định dạng | Thể loại | TT | Tiến độ | Bắt đầu | Xong | ★ | PD |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Không gia đình | Sans famille | Hector Malot | paper | world-lit, children | F | 520/520 | 02/03/2025 | 28/03/2025 | 5 | ✅ |
| 2 | Bố già | The Godfather | Mario Puzo | paper | world-lit, mystery | F | 600/600 | 18/01/2026 | 14/02/2026 | 5 | |
| 3 | Nhà giả kim | O Alquimista | Paulo Coelho | paper | world-lit, philosophy | F | 228/228 | 15/02/2026 | 22/02/2026 | 4 | |
| 4 | Kafka bên bờ biển | Umibe no Kafuka | Haruki Murakami | ebook | world-lit | F | 620/620 | 05/09/2025 | 30/10/2025 | 4 | |
| 5 | Atomic Habits | Atomic Habits | James Clear | paper | self-help, psychology | F | 320/320 | 02/01/2026 | 17/01/2026 | 5 | |
| 6 | Chiến tranh và hòa bình | Война и мир | Lev Tolstoy | **audio** (LibriVox *War and Peace*, tiếng Anh) | world-lit, history | R | 6 giờ 40 phút / ≈ 61 giờ | 25/10/2026 | | | ✅ |
| 7 | Suối nguồn | The Fountainhead | Ayn Rand | paper | world-lit, philosophy | A | 210/1200 | 10/05/2026 | (bỏ 21/06/2026) | | |
| 8 | Sapiens: Lược sử loài người | Sapiens | Yuval Noah Harari | paper | history, science | R | 145/560 | 02/11/2026 | | | |
| 9 | Why We Sleep | Why We Sleep | Matthew Walker | paper | science, psychology | W | 0/368 | | | | |
| 10 | Đêm trắng | Белые ночи | Fyodor Dostoevsky | paper | world-lit | F | 120/120 | 08/04/2026 | 11/04/2026 | 5 | ✅ |
| 11 | Chàng ngốc | Идиот | Fyodor Dostoevsky | paper | world-lit, philosophy | F | 760/760 | 01/08/2026 | 19/09/2026 | 4 | ✅ |
| 12 | Tội ác và hình phạt | Преступление и наказание | Fyodor Dostoevsky | paper | world-lit, psychology | F | 680/680 | 14/04/2026 | 26/05/2026 | 5 | ✅ |
| 13 | Anh em nhà Karamazov | Братья Карамазовы | Fyodor Dostoevsky | paper | world-lit, philosophy | **R** | **298/980** (→ 312 sau khi lưu phiên ở U11) | 20/10/2026 | | | ✅ |
| 14 | The Song of Achilles | The Song of Achilles | Madeline Miller | ebook | world-lit | W | 0/416 | | | | |
| 15 | Tư duy nhanh và chậm | Thinking, Fast and Slow | Daniel Kahneman | paper | psychology, business | F | 610/610 | 25/02/2026 | 30/03/2026 | 4 | |
| 16 | Algorithms to Live By | Algorithms to Live By | Brian Christian, Tom Griffiths | paper | science, tech | W | 0/368 | | | | |
| 17 | Hai số phận | Kane and Abel | Jeffrey Archer | paper | world-lit | F | 744/744 | 05/10/2026 | 03/11/2026 | 5 | |
| 18 | Trăm năm cô đơn | Cien años de soledad | Gabriel García Márquez | paper | world-lit | F | 520/520 | 10/06/2025 | 20/07/2025 | 5 | |
| 19 | Đồi gió hú | Wuthering Heights | Emily Brontë | **audio** (LibriVox, tiếng Anh) | world-lit | F | ≈ 12 giờ / 12 giờ | 20/09/2026 | 12/10/2026 | 4 | ✅ |
| 20 | Bạch dạ hành | Byakuyakō | Keigo Higashino | paper | mystery, world-lit | F | 864/864 | 02/08/2026 | 28/08/2026 | 5 | |
| 21 | 1984 | Nineteen Eighty-Four | George Orwell | paper | world-lit, philosophy | F | 400/400 | 01/07/2026 | 15/07/2026 | 5 | ✅ (VN) |
| 22 | Rừng Na Uy | Noruwei no Mori | Haruki Murakami | paper | world-lit | F | 556/556 | 15/07/2026 | 31/07/2026 | 4 | |

> *1984*: George Orwell mất 1950 → miền công cộng tại Việt Nam (50 năm sau khi tác giả mất) nhưng **chưa** ở Mỹ → không có trên LibriVox; trích đoạn tự dịch vẫn dùng được cho mockup.

### Tổng hợp (phải khớp ở U01, U02, U18, U27, A01)

| Chỉ số | Giá trị |
|---|---|
| Tổng sách | 22 |
| Đang đọc | 3 (#6 🎧, #8, #13) |
| Muốn đọc | 3 (#9, #14, #16) |
| Đã đọc | 15 (12 trong 2026 + 3 trong 2025) |
| Bỏ dở | 1 (#7) |
| **Sách đọc xong năm 2026** | **12** |
| Theo tháng 2026 | T1: 1 (#5) · T2: 2 (#2, #3) · T3: 1 (#15) · T4: 1 (#10) · T5: 1 (#12) · T6: 0 · T7: 2 (#21, #22) · T8: 1 (#20) · T9: 1 (#11) · T10: 1 (#19) · T11: 1 (#17) · T12: 0 |
| Theo quý 2026 | Q1: 4 · Q2: 2 · Q3: 4 · Q4: 2 |
| Tổng giờ năm 2026 | **191 giờ** = 172 giờ đọc + 19 giờ nghe (Đồi gió hú 12 giờ + Chiến tranh và hòa bình 6 giờ 40 phút) |
| Số trang đã đọc năm 2026 | **6.535 trang** = 5.882 (11 cuốn giấy/ebook xong trong 2026) + Suối nguồn 210 + Karamazov 298 + Sapiens 145 |
| Tốc độ đọc 30 ngày | **38 trang/giờ** (6.535 trang / 172 giờ ≈ 38; trung bình ≈ 33 phút đọc mỗi ngày) |
| Sổ tay | **142 mục** (96 trích đoạn, 46 ghi chú) |
| Streak hiện tại / dài nhất | **12 ngày** / **21 ngày** |
| Hôm nay | **42 / 60 phút** (mục tiêu 60; toàn bộ từ phiên đọc đang chạy) → LED Ring sáng **11/16** chấm (`floor(42/60×16)`) |
| Thể loại đã đọc (top 6, 2026) | Văn học nước ngoài 10 · Triết học 3 · Tâm lý 3 · Trinh thám 2 · Kỹ năng sống 1 · Kinh tế 1 |
| Phân bố sao **năm 2026** (12 cuốn — U18 theo bộ chọn năm) | 5★: **7** (#2, #5, #10, #12, #17, #20, #21) · 4★: **5** (#3, #11, #15, #19, #22) |
| Phân bố sao toàn bộ (15 cuốn — dùng ở U27 nếu cần) | 5★: 9 · 4★: 6 |

## 4. Trạng thái "đang diễn ra" lúc 20:15 ngày 11/11/2026

| Thứ | Giá trị |
|---|---|
| Phiên đọc đang chạy (U10) | **Anh em nhà Karamazov**, bắt đầu 19:33, đồng hồ **42:18**, bắt đầu từ **trang 298**; dòng phụ "Hôm nay 42/60 phút" |
| Cài đặt của Lan Chi (U28) | `autoPause = true` · `dailyGoalMinutes = 60` (mặc định của app là 20) · `reminderEnabled = true` (nhắc 21:00; mặc định của app là `false`) · `themeMode = system` (khung sáng = điện thoại đang ở chế độ sáng, khung tối = đang ở chế độ tối) · `defaultDeviceId = rd-k7m2q9x4wp3h`. "Tạm dừng sau" lấy từ góc đọc: 2 phút |
| Phiên bản app | **1.0.0** (`version: 1.0.0+1` trong `pubspec.yaml`) |
| Góc đọc | **Góc đọc phòng ngủ** — `rd-k7m2q9x4wp3h` — online, **Có người**, thiết bị mặc định — chi tiết U26 ở bảng dưới |
| Bookmark | 4 bookmark của Lan Chi (bảng dưới) + 1 bookmark kho chưa có chủ (`tg9b4d2h7j5k`) dùng cho trạng thái U09 "Nhận bookmark này?" |

**Bookmark của Lan Chi (U20, U22):**

| Tên (`label`) | `tagId` | Nguồn | Ngày | Sách đang gán | Trạng thái hiển thị |
|---|---|---|---|---|---|
| Bookmark xanh | `tg7k2m9q4x3p` | Tự ghi (`self`) | 20/10/2026 | Anh em nhà Karamazov | Đang dùng |
| Bookmark đỏ | `tg3n8w5r1c6v` | Chính hãng (`stock`, nhận từ kho) | 02/11/2026 (`claimedAt`) | Sapiens | Đang dùng |
| Bookmark RD-0009-1 | `tg5r8k2w6n1d` | Đặt dịch vụ (`order`, RD-0009) | 05/11/2026 (admin ghi) | Why We Sleep | Đang giao |
| Bookmark RD-0009-2 | `tg2h6c9v4m8q` | Đặt dịch vụ (`order`, RD-0009) | 05/11/2026 (admin ghi) | — (bookmark trống) | Đang giao |

- "Đang giao" lấy từ trạng thái đơn (`shipped`), không phải field của `tags`.
- **U21** (ghi bookmark mới) minh hoạ cho *Algorithms to Live By* (sách giấy Muốn đọc, chưa có bookmark): tên mặc định "Bookmark 5", `tagId` mới `tg8x3p7f2k5s`; thành công "Đã tạo bookmark cho *Algorithms to Live By*"; lỗi rút thẻ quá sớm "Chưa ghi xong. Giữ thẻ yên sau điện thoại đến khi máy rung, rồi thử lại."

**Đơn bookmark của Lan Chi (U23, U24, A07, A08):** `#RD-0009` — **Đã gửi hàng**

| Trường | Giá trị |
|---|---|
| Sách | 1 × *Why We Sleep* + **1** bookmark trống (`extraBlank = 1`) |
| Người nhận | Lan Chi · 0901 234 567 · 12 Đường Sách, Phường Sài Gòn, TP.HCM *(dữ liệu giả)* |
| Ghi chú | Giao giờ hành chính |
| Dòng thời gian | 03/11/2026 Gửi yêu cầu → 05/11/2026 Đang xử lý (admin ghi 2 thẻ) → 09/11/2026 Đã gửi hàng |

U23 vẽ form **lúc tạo đơn RD-0009** (caption ghi "minh hoạ lúc tạo RD-0009, 03/11"; status bar giữ 20:15). Không thêm đơn mới.

**Góc đọc phòng ngủ (U25, U26):**

| Mục | Giá trị lưu (Firestore / MQTT) | Hiển thị cho người dùng |
|---|---|---|
| Firmware · ID | `1.0.0` · `rd-k7m2q9x4wp3h` | "Phiên bản 1.0.0" |
| Trạng thái | online, `present = true` | Có người |
| Ánh sáng phòng | `lux = 42` | 42 lux |
| Chế độ đèn | `auto` (máy trạng thái đang ở READING) | "Tự động" + dòng phụ "đang: Đọc" |
| Độ sáng đọc | `readingBrightness = 180` (0–255) | **71%** |
| Tự tạm dừng sau | `awayTimeoutSec = 120` (60–600) | 2 phút (chọn 1–10 phút) |
| Ngưỡng sáng cho đèn chào | `luxThreshold = 50` | 50 lux |
| Đèn chào | `welcomeEnabled = true` | Bật |
| Sách nói đang nghe dở | **Chiến tranh và hòa bình** — Chương 12 "Book One: Chapter XII" · **18:42** / 24:10 · tốc độ 1.25× |
| Lần đọc trước của Karamazov | Hôm qua (10/11/2026), 45 phút, trang 271 → 298 |
| Ghi chú gần nhất của Karamazov | "Ivan nói như thể đang tự cãi với chính mình. Đọc lại đoạn này sau." — tr. 287 |
| Quote ngẫu nhiên ở Trang chủ | "Trên hết, đừng tự dối lòng mình." — *Anh em nhà Karamazov*, tr. 54 |
| Lúc chạm bookmark (U09, 19:33) | Hôm nay **0/60 phút**, streak 12, Karamazov trang 298 |
| Sau khi lưu phiên (U11) | Trang cuối **312** (298 → 312, 14 trang), streak lên **13** |

> Thanh mini lúc 20:15 là **Mini session bar** (phiên đọc Karamazov). *Chiến tranh và hòa bình* vẫn "đang mở" (tạm dừng) nhưng phiên đọc được ưu tiên — xem [06-screens.md §1](06-screens.md#1-bản-đồ-điều-hướng).

## 4b. Thời điểm minh hoạ Mini player: sáng thứ Ba 10/11/2026, 07:35

Dùng **chỉ** cho các khung minh hoạ Mini player (U01, U02 biến thể "có sách nói đang mở"). Lúc này chưa có phiên đọc nào trong ngày; Lan Chi vừa nghe xong phiên 07:10–07:32 (§6).

| Thứ | Giá trị |
|---|---|
| Status bar | `07:35` · "Thứ Ba, 10 tháng 11" · "Chào buổi sáng, Lan Chi" |
| Hôm nay | **22 / 60 phút** (toàn bộ từ phiên nghe) |
| Streak | **12** ngày (10/11 đã đủ 5 phút nên đã tính) |
| Góc đọc | Góc đọc phòng ngủ — online, **Vắng**, đèn tắt |
| Đang đọc | Karamazov **271/980** · Sapiens **131/560** · Chiến tranh và hòa bình **11% · còn 54 giờ 20 phút** |
| Mini player | *Chiến tranh và hòa bình* — Chương 12 · **18:42**, tạm dừng; nút Đọc ở dạng sách nói (`headphones`) |

## 5. Trích đoạn mẫu (tự dịch từ nguyên tác miền công cộng)

Sắp theo **ngày tạo, mới nhất trước** — đúng thứ tự hiện ở U15 (Sổ tay mặc định "mới nhất trước"). Ngày tạo nằm trong khoảng đọc của sách ở §3; công cụ seed (§9) dùng đúng các ngày này.

| Ngày tạo | Sách | Trang / mốc | Nội dung (`content`) | Cảm nghĩ (`reflection`) | `source` · phiên |
|---|---|---|---|---|---|
| 11/11/2026 20:15 | Anh em nhà Karamazov | tr. 54 | Trên hết, đừng tự dối lòng mình. | Câu ngắn nhất mà khó làm nhất. | `ocr` · phiên đang chạy (19:33) |
| 10/11/2026 20:31 | Anh em nhà Karamazov | tr. 287 | *(note `during`)* Ivan nói như thể đang tự cãi với chính mình. Đọc lại đoạn này sau. | | `manual` · phiên 10/11 20:05 |
| 10/11/2026 07:32 | Chiến tranh và hòa bình | 🎧 Chương 12 · 18:42 | *(đánh dấu nhanh, không có nội dung)* | | `audio` · phiên nghe 10/11 07:10 |
| 03/11/2026 | Hai số phận | — | *(note `final`)* Hai cuộc đời song song, kết thúc gọn gàng. 5 sao. | | `manual` · không gắn phiên |
| 26/10/2026 | Chiến tranh và hòa bình | 🎧 Chương 3 · 07:15 | *(note `during`)* Buổi dạ tiệc nhà Anna Pavlovna giới thiệu gần hết nhân vật — nên ghi lại tên. | | `audio` |
| 27/09/2026 | Đồi gió hú | 🎧 Chương 9 · 14:32 | Dù linh hồn chúng ta làm bằng gì, linh hồn anh ấy và của tôi là một. | Câu nổi tiếng nhất, nghe bằng giọng đọc lại thấm hơn. | `audio` |
| 26/08/2026 | Chàng ngốc | tr. 402 | Cái đẹp sẽ cứu rỗi thế giới. | | `manual` |
| 02/07/2026 | 1984 | tr. 44 | Ai kiểm soát quá khứ thì kiểm soát tương lai; ai kiểm soát hiện tại thì kiểm soát quá khứ. | | `manual` |
| 03/05/2026 | Tội ác và hình phạt | tr. 311 | Đau khổ và giày vò luôn là điều không tránh khỏi với một trí tuệ lớn và một trái tim sâu sắc. | Raskolnikov tự hành hạ mình nhiều hơn mọi hình phạt. | `ocr` |
| 11/04/2026 | Đêm trắng | tr. 118 | Trời ơi! Trọn một khoảnh khắc hạnh phúc! Chẳng lẽ thế còn chưa đủ cho cả một đời người sao? | Kết thúc buồn mà dịu dàng. | `manual` · phiên 11/04/2026 (ngày đọc xong) |
| 28/03/2025 | Không gia đình | tr. 12 | *(note `final`)* Cuốn sách tuổi thơ. Đọc lại vẫn khóc ở đoạn cụ Vitalis. | | `manual` · không gắn phiên |

**Trích đoạn tr. 54 (U13 → U14):** lúc 20:15, Lan Chi lật về đầu sách để chụp lại câu ở tr. 54 dù phiên đang đọc từ trang 298. Entry vẫn gắn `sessionId` của phiên đang chạy. Năm dòng OCR nhận dạng được (U13, dòng 2–5 là phần tiếp theo, tự dịch từ nguyên tác, chỉ dùng làm dòng không được chọn):

1. Trên hết, đừng tự dối lòng mình. *(dòng được chọn)*
2. Kẻ tự dối mình và nghe theo lời dối trá
3. của chính mình sẽ đến lúc không còn phân
4. biệt được sự thật ở trong mình hay quanh
5. mình, và thế là mất lòng tôn trọng với bản thân

**U15 lúc 20:15** hiện 3 mục đầu theo thứ tự: trích đoạn tr. 54 (vừa lưu) → ghi chú tr. 287 ("Hôm qua") → đánh dấu nhanh *Chiến tranh và hòa bình* "Đánh dấu tại Chương 12 · 18:42". Tổng **142 mục** đã gồm trích đoạn tr. 54.

**Ví dụ tìm kiếm (U17):** truy vấn `hanh phuc` (không dấu) → kết quả trích đoạn *Đêm trắng*, tô sáng "**hạnh phúc**".

## 6. Phiên đọc gần đây (U12)

| Ngày | Sách | Giờ | Thực đọc | Trang | Kích hoạt |
|---|---|---|---|---|---|
| 11/11 | Anh em nhà Karamazov | 19:33 – (đang chạy) | 42:18 | 298 → | NFC |
| 10/11 | Anh em nhà Karamazov | 20:05 – 20:55 | 45 phút | 271 → 298 | NFC |
| 10/11 | Chiến tranh và hòa bình | 07:10 – 07:32 | 22 phút | 🎧 Ch.11 → Ch.12 | Trình phát |
| 10/11 | Sapiens | 12:30 – 12:52 | 20 phút | 131 → 145 | Thủ công |
| 09/11 | Anh em nhà Karamazov | 21:00 – 21:41 | 38 phút | 248 → 271 | NFC |

## 6b. Thời gian theo ngày / tuần (U18, U19, seed)

Đơn vị: **phút**, dạng Đọc / Nghe / Thủ công. "Đọc" gồm mọi phiên `read` (cả phiên kích hoạt thủ công như Sapiens 10/11); "Thủ công" là check-in thủ công (CHK-02). Phiên đang chạy **không** cộng vào ngày cho tới khi kết thúc (CHK-01) — U18 vẽ nó thành lớp riêng (xem STAT-10).

**7 ngày gần nhất:**

| Ngày | Đọc | Nghe | Thủ công | Tổng | Heat |
|---|---|---|---|---|---|
| T5 05/11 | 52 | 25 | 0 | 77 | 4 |
| T6 06/11 | 40 | 0 | 0 | 40 | 3 |
| T7 07/11 | 75 | 30 | 0 | 105 | 4 |
| CN 08/11 | 60 | 0 | 15 | 75 | 4 |
| T2 09/11 | 38 | 0 | 0 | 38 | 3 |
| T3 10/11 | 65 | 22 | 0 | **87** | 4 |
| T4 11/11 | 0 (+ **42** đang chạy) | 0 | 0 | 0 | 0, viền "hôm nay" |

**12 tuần (tuần bắt đầu thứ Hai):**

| Tuần | Đọc | Nghe | Thủ công | Ghi chú |
|---|---|---|---|---|
| 24/08 | 510 | 0 | 0 | Bạch dạ hành (xong 28/08) + Chàng ngốc |
| 31/08 | 170 | 0 | 0 | Chàng ngốc |
| 07/09 | 170 | 0 | 0 | |
| 14/09 | 170 | 40 | 0 | Chàng ngốc xong 19/09; 20/09 bắt đầu nghe Đồi gió hú |
| 21/09 | 0 | 210 | 0 | chỉ nghe |
| 28/09 | 0 | 210 | 0 | chỉ nghe |
| 05/10 | 275 | 220 | 0 | bắt đầu Hai số phận |
| 12/10 | 275 | 40 | 0 | Đồi gió hú xong 12/10 |
| 19/10 | 370 | 30 | 0 | bắt đầu Karamazov 20/10; nghe Chiến tranh và hòa bình từ 25/10 |
| 26/10 | 415 | 160 | 0 | |
| 02/11 | 445 | 188 | 15 | bắt đầu Sapiens; Hai số phận xong 03/11 |
| 09/11 | 103 | 22 | 0 | đến hết 10/11 (+ 42 đang chạy hôm nay) |

Kiểm tra chéo: Nghe Đồi gió hú = 40 + 210 + 210 + 220 + 40 = **720** phút (12 giờ). Nghe Chiến tranh và hòa bình = 30 + 160 + 188 + 22 = **400** phút (6 giờ 40). Đọc 05/10 → 08/11 = 1.780 phút ≈ Hai số phận 744 tr. + Karamazov 248 tr. + Sapiens 131 tr. ở 38 trang/giờ.

**Lịch nhiệt 12 tuần** (mỗi chuỗi = T2 → CN; ngưỡng CHK-04: 0 · 1–14 · 15–29 · 30–59 · ≥ 60 phút):

| Tuần | Heat | Tuần | Heat |
|---|---|---|---|
| 24/08 | 4434434 | 05/10 | 4444343 |
| 31/08 | 3023203 | 12/10 | 4333033 |
| 07/09 | 2303032 | 19/10 | 3344343 |
| 14/09 | 3203033 | 26/10 | 4440444 (29/10 = 0 → streak đứt) |
| 21/09 | 3303333 | 02/11 | **4444344** |
| 28/09 | 3333033 | 09/11 | 34 + hôm nay (0, viền) |

- Streak hiện tại **12** = 30/10 → 10/11. Streak dài nhất **21** = 01/07 → 21/07/2026 (ngoài khung 12 tuần). Seed phải cắt chuỗi trước 24/08 sao cho không chuỗi nào khác đạt 21.
- U19 chạm ngày 10/11 → **87 phút**: Karamazov 45 (NFC) · Sapiens 20 (thủ công) · Chiến tranh và hòa bình 22 (nghe).

## 7. Sách nói LibriVox gợi ý (U29)

Tên tiếng Anh như trên LibriVox; thời lượng xấp xỉ, **cần xác minh ở POC**.

| Tên trên LibriVox | Tác giả | Ngôn ngữ | ≈ Thời lượng | Liên quan sách mẫu |
|---|---|---|---|---|
| War and Peace | Leo Tolstoy | English | 61 giờ | #6 |
| Crime and Punishment | Fyodor Dostoyevsky | English | 22 giờ | #12 |
| The Brothers Karamazov | Fyodor Dostoyevsky | English | 37 giờ | #13 |
| The Idiot | Fyodor Dostoyevsky | English | 24 giờ | #11 |
| White Nights and Other Stories | Fyodor Dostoyevsky | English | 9 giờ | #10 |
| Wuthering Heights | Emily Brontë | English | 12 giờ | #19 |
| Nobody's Boy | Hector Malot | English | 13 giờ | #1 |

- Số chương đã dùng trong Figma: *War and Peace* **365 chương**, *White Nights and Other Stories* **12 chương**.
- Tên và thời lượng từng chương trong Figma là **minh hoạ**, sẽ thay bằng số thật sau POC LibriVox: sheet chi tiết U29 (*White Nights* — First Night 42:10 · Second Night 58:31 · Third Night 24:05) và U31 (*War and Peace* Book One: Chapter X 22:47 · XI 19:56 · **XII 24:10** · XIII 21:34 · XIV 17:02 · XV 20:18 · XVI 18:45). Riêng Chương 12 = 24:10 là số cố định của dữ liệu mẫu.

## 7b. Sách nói từ file (ví dụ cho U30, U32)

**Không gia đình (bản thu của nhóm)** — ví dụ **ngoài** 22 cuốn, **không** tính vào thư viện của Lan Chi, công cụ seed **không** tạo (nhóm thêm trực tiếp qua U32 khi demo, xem [08-audiobook.md §11](08-audiobook.md#11-ghi-chú-bản-quyền--demo)).

| Trường | Giá trị |
|---|---|
| Tên sách · tác giả | Không gia đình (bản thu của nhóm) · Hector Malot |
| Định dạng · nguồn | `audio` · `audio.source = local` |
| Thể loại | Văn học nước ngoài, Thiếu nhi |
| Tổng | **5 file · 42 phút · 38 MB** |
| Chương 1 — Ở làng | `khong-gia-dinh-01.mp3` · 08:12 |
| Chương 2 — Người cha nuôi | `khong-gia-dinh-02.mp3` · 09:40 |
| Chương 3 — Gánh hát của cụ Vitalis | `khong-gia-dinh-03.mp3` · 07:55 |
| Chương 4 — Ngôi nhà của mẹ | `khong-gia-dinh-04.mp3` · 08:30 |
| Chương 5 — Lên đường | `khong-gia-dinh-05.mp3` · 07:43 |

- U30 "File không có trên máy này": đang ở **Chương 2 — Người cha nuôi** (dòng phụ là tên chương, không phải tên file).
- U32 bước 3 "đang sao chép": **2/5 file**.

## 8. Dữ liệu cho phân hệ Admin

| Tên | Email | Role | Trạng thái | Sách | Giờ đọc | Hoạt động cuối | Tạo tài khoản |
|---|---|---|---|---|---|---|---|
| Lan Chi | lanchi@example.com | user | active | 22 | 191 | hôm nay | 01/03/2025 |
| Minh Khang | minhkhang@example.com | user | active | 14 | 41 | hôm qua | 21/09/2026 |
| Thu Hà | thuha@example.com | user | active | 31 | 120 | hôm nay | 15/02/2026 |
| Gia Bảo | giabao@example.com | user | **locked** 30/10/2026 (lý do: "Spam đơn bookmark") | 3 | 2 | 12 ngày trước (30/10) | 26/10/2026 |
| Ngọc Anh | ngocanh@example.com | user | active | 9 | 17 | 3 ngày trước | 12/10/2026 |
| Đức Huy | duchuy@example.com | user | active | 6 | 11 | **8 ngày trước** (03/11) | 19/10/2026 |
| Quản trị Readora | admin@readora.app | **admin** | active | 0 | 0 | hôm nay | 05/01/2026 |

- Lan Chi tạo tài khoản **01/03/2025** (trước khi bắt đầu *Không gia đình* 02/03/2025 và ghi chú 28/03/2025 ở §5 — `createdAt` của entry không thể sớm hơn ngày tạo tài khoản).
- "5 hoạt động 7 ngày" = Lan Chi, Thu Hà, Minh Khang, Ngọc Anh, Quản trị. Đức Huy (8 ngày) và Gia Bảo (12 ngày) nằm ngoài.
- A02 chip lọc: Tất cả 7 · Hoạt động 6 · Bị khoá 1 · Admin 1.

**A01 — tổng quan:** **7** người dùng · **5** hoạt động 7 ngày · **85** sách · **382** giờ đọc và nghe · thiết bị **2/3** online · **2** đơn bookmark chờ xử lý (RD-0012, RD-0011). Biểu đồ "Người dùng mới theo tuần", 8 tuần (tuần bắt đầu thứ Hai): 21/09 → **1** · 28/09 → 0 · 05/10 → 0 · 12/10 → **1** · 19/10 → **1** · 26/10 → **1** · 02/11 → 0 · 09/11 → 0.

**A07 — đơn bookmark** (mã tăng theo ngày tạo):

| Mã | Khách | Bookmark | Gửi yêu cầu | Trạng thái |
|---|---|---|---|---|
| RD-0012 | Thu Hà | 3 | 10/11/2026 | Chờ xử lý |
| RD-0011 | Minh Khang | 2 | 08/11/2026 | Chờ xử lý |
| RD-0010 | Đức Huy | 1 | 05/11/2026 | Đã huỷ (khách tự huỷ 06/11) |
| RD-0009 | Lan Chi | 2 | 03/11/2026 | Đã gửi hàng 09/11 (chi tiết ở §4) |
| RD-0008 | Gia Bảo | 20 trống | 28/10/2026 | Đã huỷ (admin huỷ 30/10, lý do "Spam đơn bookmark") |
| RD-0007 | Ngọc Anh | 1 | 20/10/2026 | Hoàn tất 28/10 |

**A08 — RD-0012** (vẽ "minh hoạ lúc admin nhận xử lý RD-0012", giống cách làm U23; A01/A07 lúc 20:15 vẫn "Chờ xử lý"): Thu Hà · 0912 345 678 · 8 Lê Lợi, Phường Sài Gòn, TP.HCM *(dữ liệu giả)*. Item: 1 × *Bạch dạ hành* (đã ghi ✓) · 1 × *Trăm năm cô đơn* (đang chờ chạm thẻ) · 1 bookmark trống (chưa ghi).

**A09 — kho bookmark:** đã ghi **8** thẻ chính hãng · **7** đã có chủ · **1** chưa có chủ. Danh sách hiện `tg9b4d2h7j5k` (chưa có chủ, ghi 01/11/2026), `tg3n8w5r1c6v` (Lan Chi nhận 02/11/2026) và dòng "6 thẻ khác đã có chủ".

**A04 — danh mục:** 85 bản ghi, **9 chưa xác minh** — đều do người dùng lưu qua tra cứu. ISBN **minh hoạ** (đầu 978-604, đúng chữ số kiểm tra), trừ *Algorithms to Live By* dùng ISBN thật đã có ở U05/U06.

| Sách | ISBN | Nguồn |
|---|---|---|
| Anh em nhà Karamazov | 978-604-1-00001-8 | Google Books |
| Sapiens: Lược sử loài người | 978-604-1-00002-5 | Google Books |
| Hai số phận | 978-604-1-00003-2 | Google Books |
| Bạch dạ hành | 978-604-1-00004-9 | Google Books |
| Rừng Na Uy | 978-604-1-00005-6 | Google Books |
| Tư duy nhanh và chậm | 978-604-1-00006-3 | Google Books |
| Algorithms to Live By | 978-1-62779-036-9 | Google Books (khớp U06 "Điền sẵn từ Google Books") |
| Why We Sleep | 978-604-1-00007-0 | OpenLibrary |
| 1984 | 978-604-1-00008-7 | OpenLibrary |

**A05:** sửa bản ghi *Sapiens* — 560 trang, nguồn Google Books, **NXB để trống** (cho thấy chỗ cần bổ sung), nút "Đánh dấu đã xác minh".

**Thiết bị (A10, A11):** `rd-k7m2q9x4wp3h` "Góc đọc phòng ngủ" (Lan Chi, online, fw 1.0.0) · `rd-p2x8n4v6b1q7` "Bàn học" (Thu Hà, online, fw 1.0.0) · `rd-m5c3z9t2y8w4` "Thiết bị mới" (chưa liên kết, offline). `secrets.h` trên A11 chỉ hiện chỗ giữ `<cluster>`, `<mật khẩu thiết bị>` — không bao giờ hiện bí mật thật.

## 9. Công cụ seed dữ liệu demo (Nhi — STAT)

Màn hình debug (chỉ bản dev, ẩn sau 7 lần chạm vào số phiên bản ở U28) có nút **"Tạo dữ liệu demo"**:
1. Xoá dữ liệu của tài khoản hiện tại (xác nhận 2 bước).
2. Tạo 22 sách theo §3, entries theo §5 + entries ngẫu nhiên cho đủ **142** mục.
3. Sinh phiên đọc/nghe từ 01/01/2026 đến hôm nay sao cho khớp tổng giờ, số trang, tốc độ, streak, số sách theo tháng ở §3 và **đúng từng ngày/tuần ở §6b** cho 12 tuần gần nhất.
4. Tạo check-in tương ứng (streak hiện tại 12, dài nhất 21).
5. Ghi `users/{uid}.stats` khớp các con số trên.

Ngày giờ seed tính **tương đối với ngày chạy** (ví dụ "streak 12 ngày kết thúc hôm nay") để demo ngày 14/12 vẫn đúng.

## Đối chiếu với mẫu trong build — 19/11/2026

Widget test dùng năm dòng U13 ở §5, trích đoạn và cảm nghĩ của Lan Chi ở U14, các mục đầu và dấu mốc Chương 12 ở U15. U16/U17 dùng trích đoạn *Đêm trắng* trang 118. Truy vấn mẫu `hanh phuc` khớp “hạnh phúc”, còn `loi hua` dùng ở màn không có kết quả. Các mã đơn và số kho bookmark tiếp tục lấy theo §8 trong ảnh minh họa.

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

## Fixture kiểm tra U09, U18 và U19 · 19/11/2026

Widget test sử dụng mốc 20:15 ngày 11/11/2026. U19 trước khi lưu có 12 ngày đủ điều kiện, hôm nay heat-0 và phiên đang chạy 42 phút. Fixture sau khi lưu có 42 phút Đọc, hôm nay heat-3, streak 13. U18 kiểm tra lớp phút đang chạy riêng với Đọc/Nghe/Thủ công và trạng thái trống. Fixture thay dữ liệu trước/sau trong provider để kiểm tra phản ứng của UI; dữ liệu tổng hợp tháng/năm của mockup đầy đủ chưa dùng trong lượt này.

## Fixture kiểm tra U25–U32 · 19/11/2026

Ảnh kiểm tra dùng Lan Chi, Góc đọc phòng ngủ trực tuyến với độ sáng 180, mục tiêu đọc 60 phút, thời gian tự tạm dừng 2 phút và mốc trình phát 18:42 / 24:10. Dữ liệu LibriVox và thao tác tải/nhập dùng phản hồi mô phỏng. Số chương và thời lượng các kết quả LibriVox trong ảnh test là dữ liệu kiểm thử. Ảnh sao chép dùng 1/2 file để kiểm tra cập nhật tiến độ.

## Dùng bộ dữ liệu demo ở U18 và U19 · 19/11/2026

Bản debug có công cụ tạo/xoá bộ dữ liệu trong bộ nhớ từ dòng phiên bản U28. Dữ liệu hiển thị riêng trên thống kê và lịch demo. Tài khoản thật giữ nguyên sách, phiên, sổ tay và số liệu. Fixture chứa 22 sách, 142 mục mẫu, chuỗi 12/21 ngày, tổng 6.535 trang và dữ liệu phút ở §6b tại mốc 11/11. Các lượt tạo sau dùng ngày gần ngày chạy. Nhóm tuần lịch có thể dịch khi ngày chạy rơi vào thứ khác mốc Figma. Nội dung 142 mục dùng văn bản mẫu cho mục đích thử thống kê.

## Số liệu thẻ sách A01 · 20/11/2026

85 là tổng cột **Sách** của các hồ sơ ở §8. Đây là số hiển thị của A01 sau cập nhật. Danh mục ISBN A04 được kiểm tra bằng bộ dữ liệu riêng.

## Seed bền trong tài khoản emulator · 20/11/2026

U28 gọi helper chỉ chạy trên localhost với một UID demo chỉ định. Helper thay dữ liệu sách, sổ tay, phiên và lịch cùng số tổng hợp trong một commit. Bộ seed có 22 sách, 142 mục (96 trích đoạn, 46 ghi chú), các trích đoạn định sẵn ở §5 và streak 12/21. U18 lọc năm 2026 hiện 141 mục vì ghi chú Không gia đình ở năm 2025. Tổng ở Sổ tay là 142. Kéo dài chuỗi tháng trước bằng phiên lịch sử gộp để bộ seed vẫn vừa một commit, đồng thời giữ số liệu và lịch chi tiết 12 tuần gần nhất.

Bản APK đã cấu hình Firebase Emulator và helper chỉ chạy ở bản debug. Hướng dẫn mở helper trong README của app.

## Kiểm tra seed thể loại ở lượt tích hợp · 20/11/2026

A06 seed 13 id ở §2 theo thứ tự 1–13. Khi tạo mặc định, giao dịch bỏ qua bản ghi đã có để giữ tên, vị trí và trạng thái của thể loại mà Admin đã chỉnh.
