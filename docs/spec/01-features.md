# 01 — Yêu cầu chức năng

> Đọc [SPEC.md](../SPEC.md) trước. Mã màn hình (C.., U.., A..) xem [06-screens.md](06-screens.md). Field dữ liệu xem [03-data-model.md](03-data-model.md). Interface code xem [09-module-contracts.md](09-module-contracts.md). Dữ liệu mẫu xem [10-sample-data.md](10-sample-data.md).

## 0. Quy ước chung

- **Mã yêu cầu:** `<MODULE>-<số>` (ví dụ `BOOK-03`). Commit và PR ghi kèm mã: `feat(book): add genre filter [BOOK-05]`.
- **Ưu tiên:** **P0** bắt buộc khi nghiệm thu · **P1** nên có · **P2** có thể cắt (thứ tự cắt: [07-roadmap.md §3](07-roadmap.md#3-nếu-bị-trễ--thứ-tự-cắt-bỏ)).
- **Tiêu chí nghiệm thu (AC):** viết dạng kiểm tra được. Yêu cầu chỉ "xong" khi mọi AC đạt **trên máy Android thật**.
- **Áp dụng cho mọi màn hình (không nhắc lại ở từng mục):**
  1. Có trạng thái *đang tải* (skeleton hoặc spinner), *rỗng* (EmptyState có lời mời hành động), *lỗi* (nói rõ lỗi gì + cách xử lý + nút Thử lại).
  2. Thao tác ghi có phản hồi (Snackbar dùng cùng động từ với nút: "Lưu phiên" → "Đã lưu phiên đọc").
  3. Không mất dữ liệu khi offline (Firestore offline persistence); thao tác cần mạng (tra cứu sách, LibriVox, đăng nhập) báo rõ "Cần kết nối mạng".
  4. Ngày giờ hiển thị theo `vi_VN`, múi giờ máy; lưu `Timestamp`.
  5. Chuỗi giao diện tiếng Việt trong `AppStrings`; không viết cứng trong widget.
  6. Hành động phá huỷ (xoá, khoá, thu hồi) luôn có hộp xác nhận nêu rõ hậu quả.
  7. Vùng chạm ≥ 48 dp; nút chỉ có biểu tượng có `semanticLabel`.

---

## 1. AUTH — Xác thực & phân quyền (Quân; AUTH-06, 08, 10: Huy)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| AUTH-01 | Đăng ký email + mật khẩu (≥ 8 ký tự, có chữ và số) + tên hiển thị (1–50 ký tự). Tạo `users/{uid}` với `role = user`, `status = active`, `stats` = 0, `settings` mặc định (03 §users) | P0 |
| AUTH-02 | Đăng nhập email/mật khẩu và **Google Sign-In**. Google lần đầu → tự tạo `users/{uid}` như AUTH-01 (tên, ảnh từ Google). Sai thông tin → một thông báo chung "Email hoặc mật khẩu không đúng." (không nói sai email hay sai mật khẩu). Nút Google trong app thật dùng logo và kiểu nút theo hướng dẫn thương hiệu Google Sign-In (mockup chỉ vẽ chữ) | P0 |
| AUTH-03 | Quên mật khẩu: nhập email → `sendPasswordResetEmail`; luôn báo "Nếu email tồn tại, liên kết đặt lại đã được gửi" (không tiết lộ email có tồn tại hay không) | P0 |
| AUTH-04 | Điều hướng theo vai trò: `user` → U01; `admin` → A01. Admin có nút "Về chế độ đọc" (A01) và "Chế độ quản trị" (U27) | P0 |
| AUTH-05 | Tài khoản bị khoá: khi đăng nhập **hoặc** khi đang dùng mà `status` đổi thành `locked` (lắng nghe `users/{uid}`) → hiện C06 (kèm `statusReason`, vẫn giữ phiên đăng nhập để đọc được lý do; Rules chặn mọi thao tác ghi vì `isActive()` sai). Nút "Đăng xuất" trên C06 (hoặc nút Back) → đăng xuất → C03. Khi hiện C06: dừng trình phát và đồng hồ phiên trên máy, **không** ghi Firestore (Rules đã chặn); phiên `active` còn lại được xử lý như app bị kill ở lần mở sau khi được mở khoá | P0 |
| AUTH-06 | Hồ sơ (U27): đổi tên hiển thị, ảnh từ Google (không upload), xem email, số liệu tóm tắt, lối vào Bookmark/Thiết bị/Đơn/Lịch sử phiên/Cài đặt, Đăng xuất | P1 |
| AUTH-07 | Onboarding 3 trang lần đầu mở app (C02) — có nhắc "mở khoá màn hình khi chạm bookmark" | P2 |
| AUTH-08 | Cài đặt (U28): Switch tự tạm dừng phiên đọc (`users.settings.autoPause`); dòng "Tạm dừng sau" là **lối tắt** hiện `awayTimeoutSec` của góc đọc mặc định ("2 phút · Góc đọc phòng ngủ"), chạm → U26 (giá trị chỉ lưu ở `devices.settings`); chưa liên kết góc đọc → Switch disabled kèm dòng "Liên kết góc đọc để dùng", ẩn dòng "Tạm dừng sau". Mục tiêu đọc mỗi ngày (5–240 phút), nhắc check-in, giao diện sáng/tối/hệ thống, phiên bản app (chạm 7 lần trong 3 giây → màn debug, chỉ bản dev) | P1 |
| AUTH-09 | C03 mở C07 Đăng nhập quản trị bằng email/mật khẩu. Chỉ Admin đã được cấp quyền theo UID được vào A01. App đọc quyền từ Firestore máy chủ trước khi mở phân hệ. Tài khoản thường hoặc thiếu hồ sơ nhận thông báo "Tài khoản chưa được cấp quyền quản trị" và bị đăng xuất. Admin bị khoá đi C06. C07 dùng C05 để đặt lại mật khẩu và trở về C07. Admin đầu tiên cấp qua Firebase Console, các Admin tiếp theo cấp/thu ở A03. | P0 |
| AUTH-10 | **Huy · Xem lại giới thiệu.** Mở **Xem giới thiệu** từ đầu Trang chủ hoặc màn Đăng nhập để xem lại ba trang C02 từ trang đầu. Nút **Đóng** hoặc Quay lại đưa người dùng về màn trước, giữ phiên đăng nhập, dữ liệu đã nhập và cờ hoàn tất lần đầu. Luồng tự hiện C02 lần đầu tiếp tục theo AUTH-07. | P2 |

**AC:**
- Gọi trực tiếp Firestore để tự sửa `role` của mình → bị Security Rules từ chối.
- Admin khoá user B → app của B (đang mở) hiện C06 trong ≤ 5 giây.
- Đăng xuất rồi đăng nhập tài khoản khác → không còn bất kỳ dữ liệu nào của tài khoản cũ (invalidate toàn bộ provider theo uid; dừng trình phát sách nói; ngắt MQTT).
- Sai mật khẩu → "Email hoặc mật khẩu không đúng." Không có mạng → "Cần kết nối mạng để đăng nhập."

---

## 2. BOOK — Quản lý sách & phân loại (Huy)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| BOOK-01 | Thêm sách (U04) bằng **4 cách**: Quét ISBN (U05) · Tìm theo tên (Google Books) · Nhập tay (U06) · **Sách nói** (→ U29 LibriVox hoặc U32 file từ máy, module AUDIO) | P0 |
| BOOK-02 | Thông tin sách: tên, tên gốc, tác giả (nhiều), ISBN, bìa (URL), số trang, NXB, năm, mô tả, ngôn ngữ, **định dạng** (`paper`/`ebook`/`audio`), **thể loại** (nhiều, từ `genres`), trạng thái, ngày bắt đầu/kết thúc | P0 |
| BOOK-03 | Trạng thái `want` → `reading` → `finished` / `abandoned`; cho chuyển ngược. Tự đặt `startedAt` khi lần đầu `reading` hoặc phiên đầu tiên; `finishedAt` khi `finished`; `abandonedAt` khi `abandoned`. Cho sửa tay các ngày (không cho `finishedAt < startedAt`) | P0 |
| BOOK-04 | Thư viện (U02): tab Đang đọc · Muốn đọc · Đã đọc · Bỏ dở (kèm số lượng); sắp xếp: cập nhật gần nhất (mặc định) / tên A–Z / ngày thêm / đánh giá; chế độ lưới bìa và danh sách | P0 |
| BOOK-05 | Lọc theo **định dạng** (Sách giấy · Ebook · Sách nói) và **thể loại** (nhiều lựa chọn, kết hợp AND với tab). Xem theo **tác giả** (U03: danh sách tác giả A–Z theo `authorsNorm`, kèm số sách → chạm xem sách của tác giả) | P0 |
| BOOK-06 | Chi tiết sách (U07): bìa, tên, tên gốc, tác giả, sao; tiến độ (trang hoặc thời lượng); tổng thời gian, số phiên, tốc độ đọc của sách; bookmark đang gán; nút chính: **Bắt đầu đọc** (giấy/ebook) hoặc **Nghe tiếp** (sách nói); tab Sổ tay / Phiên đọc / (sách nói) Chương | P0 |
| BOOK-07 | Cập nhật trang đang đọc thủ công (sheet với bước ±1, ±10) — chỉ sách giấy/ebook | P0 |
| BOOK-08 | Đọc xong (U08): khi chuyển `finished` → **đánh giá 1–5 sao** + **cảm nghĩ cuối** (NOTE-03) + ngày hoàn thành + gợi ý chuyển bookmark (nếu có) — mọi bước bỏ qua được | P0 |
| BOOK-09 | Xoá sách: xác nhận 2 bước; xoá kèm entries, sessions của sách; gỡ bookmark (`tags.bookId = null`); xoá file sách nói trên máy; trừ `users.stats` | P1 |
| BOOK-10 | Trang chủ (U01): lời chào theo giờ; thẻ Streak; thẻ Hôm nay (phút / mục tiêu); thẻ Góc đọc (nếu có thiết bị); carousel Đang đọc (gồm cả sách nói, nút "Đọc tiếp"/"Nghe tiếp"); trích đoạn ngẫu nhiên; lối tắt Thêm sách, Check-in | P0 |

**AC:**
- Lọc "Thể loại = Triết học" + "Định dạng = Sách giấy" ở tab Đã đọc với dữ liệu mẫu → Nhà giả kim, Chàng ngốc, 1984 (đúng 3 cuốn).
- Sách `finished` luôn có `finishedAt`.
- Thêm sách trùng ISBN → "Sách đã có trong thư viện" + nút "Mở sách".
- Thêm/xoá sách → `users.stats.totalBooks` thay đổi tương ứng.

---

## 3. LOOKUP — Tra cứu sách & danh mục chung (Quân)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| LOOKUP-01 | Quét mã vạch EAN-13 (U05, `mobile_scanner`); nhập tay ISBN-10/13; chuẩn hoá ISBN-13; ISBN sai → "Mã ISBN không hợp lệ" | P0 |
| LOOKUP-02 | Theo ISBN: `catalog/{isbn13}` → Google Books (`q=isbn:`) → OpenLibrary (`/api/books?bibkeys=ISBN:...&jscmd=data&format=json`) → form nhập tay điền sẵn ISBN | P0 |
| LOOKUP-03 | Theo tên/tác giả: Google Books (`intitle:`, thử `inauthor:` nếu chưa có kết quả theo tên), tối đa 20 kết quả kèm bìa, tác giả, năm | P0 |
| LOOKUP-04 | Sau khi user lưu sách tra được (không phải từ catalog) → ghi `catalog/{isbn13}` (`verified = false`) | P0 |
| LOOKUP-05 | Ảnh bìa: đổi `http://` → `https://`; OpenLibrary dùng `covers.openlibrary.org/b/isbn/{isbn}-M.jpg`; không có → BookCover tự vẽ | P0 |
| LOOKUP-06 | Lỗi mạng / HTTP 429 (hết quota) → thử nguồn dự phòng. Nếu chưa ra kết quả và có lỗi tra cứu, thông báo lỗi thay vì báo không tìm thấy. Nút Nhập thông tin sách giữ ISBN đã nhập. Google Books nhận `GOOGLE_BOOKS_API_KEY` qua cấu hình build. U05 gọi Open Library ngay khi Google trả 429. U04 hiển thị nguyên nhân và hướng dẫn cấu hình key khi thiếu và Google trả 429/403 | P0 |

**AC:** quét ISBN có trên Google Books → U06 điền sẵn ≤ 3 giây (4G). ISBN đã có trong catalog → không gọi Google.

**Kiểm tra nhập ISBN tay · 20/11/2026.** Mã 978 604 354 138 0 hợp lệ và được chuẩn hóa thành 9786043541380. Lúc kiểm tra, Google Books trả HTTP 429 và Open Library không có kết quả cho mã này. U05 giữ lỗi tra cứu khi nguồn dự phòng không tìm được sách. Nút **Nhập thông tin sách** mở U06 với ISBN đã điền. Test hồi quy kiểm tra cả trường hợp hai nguồn cùng không có kết quả và trường hợp Open Library tìm được sau khi Google Books bị giới hạn. Flutter analyze sạch, 91 test qua. Bản debug trên Medium_Phone đã hiện thông báo giới hạn lượt tìm và mở U06 với ISBN 9786043541380 được điền sẵn.

---

## 4. CHK — Check-in hằng ngày & streak (Huy)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| CHK-01 | **Tự check-in:** mỗi khi một phiên (đọc **hoặc** nghe) kết thúc, `CheckinService.recordSession` cộng `activeSec` vào `autoReadSec`/`autoListenSec` của ngày `localDate`; ngày `qualified` khi tổng ≥ 300 giây | P0 |
| CHK-02 | **Check-in thủ công** (sheet trong U19 và lối tắt U01): số phút và/hoặc số trang, sách (tuỳ chọn), ghi chú. Chỉ cho **hôm nay và hôm qua** | P0 |
| CHK-03 | Streak hiện tại = số ngày `qualified` liên tiếp tính lùi từ hôm nay (hôm nay chưa qualified → tính từ hôm qua, streak chưa đứt). Streak dài nhất = chuỗi dài nhất từng có | P0 |
| CHK-04 | Lịch check-in (U19): lịch tháng, ô tô màu `heat-0…4` theo tổng phút (0 · 1–14 · 15–29 · 30–59 · ≥ 60); chạm ngày → các phiên và check-in của ngày | P0 |
| CHK-05 | Sau mỗi thay đổi check-in → ghi `users.stats.currentStreak`, `longestStreak` | P0 |
| CHK-06 | Nhắc check-in lúc 21:00 nếu hôm nay chưa qualified (thông báo cục bộ, bật/tắt ở U28) | P2 |

**AC:** qualified 08, 09, 10/11; hôm nay 11/11 chưa → streak 3. Qualified 11/11 → 4. Hôm nay 12/11 mà 11/11 trống → 0. Nghe sách nói 6 phút → ngày qualified.

---

## 5. NOTE — Ghi chú cảm nghĩ (Lộc)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| NOTE-01 | Tạo note gắn sách, trang (tuỳ chọn) **hoặc** mốc sách nói (`audioRef`), `sessionId` nếu đang trong phiên. `noteKind`: `during` / `session_end` / `final` | P0 |
| NOTE-02 | Cuối phiên đọc (U11): ô "Cảm nghĩ sau phiên đọc" tuỳ chọn → note `session_end` | P0 |
| NOTE-03 | Đọc xong sách (U08): ô cảm nghĩ cuối → note `final`; mỗi sách tối đa **1** note `final` (lần sau mở lại để sửa) | P0 |
| NOTE-04 | Sửa / xoá note (xoá có xác nhận, trừ `stats.entryCount`) | P0 |
| NOTE-05 | Gắn nhãn tự do (`tags`) | P2 |

---

## 6. QUOTE — Trích đoạn & OCR (Quân)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| QUOTE-01 | Tạo quote gõ tay: nội dung, trang, cảm nghĩ kèm theo, `sessionId` nếu đang đọc | P0 |
| QUOTE-02 | **Camera + OCR** (U13): chụp/chọn ảnh → cắt vùng (`image_cropper`) → ML Kit `TextRecognitionScript.latin` → chuẩn hóa NFC và khoảng trắng → danh sách dòng có ô chọn (theo thứ tự đọc) → ghép bằng khoảng trắng → sửa → lưu (`source = ocr`) | P0 |
| QUOTE-03 | Ảnh **không lưu lên cloud**; xoá file tạm sau khi lưu hoặc huỷ | P0 |
| QUOTE-04 | Sửa / xoá / sao chép / chia sẻ (share sheet Android, dạng `"<nội dung>" — <tên sách>`) | P1 |
| QUOTE-05 | Yêu thích (`favorite`) + lọc yêu thích ở U15 | P2 |

**AC:** chụp trang sách tiếng Việt in rõ → ≥ 90% từ đúng dấu (đo ở POC; thấp hơn → ghi nhận trong báo cáo, giữ bước sửa tay). Chụp → lưu ≤ 30 giây.

**Model dùng chung `Entry`** (QUOTE + NOTE + đánh dấu sách nói) — một repository `EntriesRepository` ([09 §4](09-module-contracts.md#4-entries-quote--quân-note--lộc-repository-chung)).

---

## 7. SES — Phiên đọc & thời gian đọc (Lộc)

Phiên **đọc** (`kind = read`) do module này điều khiển. Phiên **nghe** (`kind = listen`) dùng chung repository nhưng do module AUDIO điều khiển ([08-audiobook.md §6](08-audiobook.md#6-phiên-nghe--thống-kê)).

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| SES-01 | Bắt đầu phiên đọc từ: chạm NFC (U09), nút "Đọc" giữa thanh điều hướng, nút "Bắt đầu đọc" ở U07. Xác nhận trang bắt đầu (mặc định `currentPage`). Chỉ sách `paper`/`ebook` | P0 |
| SES-02 | Màn phiên đọc (U10): LED Ring + đồng hồ, trạng thái góc đọc (Có người / Vắng / Offline / không có thiết bị), Tạm dừng/Tiếp tục, Kết thúc, nút nhanh Chụp trích đoạn (→ U13) và Ghi chú (→ U14), thanh trượt độ sáng đèn (khi có thiết bị) | P0 |
| SES-03 | **Tính từ mốc thời gian, không đếm tick:** `activeSec = (now − startedAt) − Σ tạm dừng`. Kill app / khởi động lại → khôi phục đúng (cache cục bộ + Firestore). `lastHeartbeatAt` cập nhật mỗi 60 giây | P0 |
| SES-04 | **Tự tạm dừng** khi `presence = false` (nếu `settings.autoPause`), lý do `away`; **tự tiếp tục** khi `presence = true` *và* lần tạm dừng đó là `away`. Tạm dừng thủ công không tự tiếp tục. **Chỉ áp dụng phiên `read`** | P0 |
| SES-05 | Kết thúc (U11): trang cuối (`startPage ≤ endPage ≤ pageCount`), cảm nghĩ nhanh (NOTE-02). Lưu phiên; cập nhật sách (`currentPage`, `totalReadingSec`, `sessionCount`, `lastSessionAt`); `users.stats.totalReadingSec`; gọi CHK-01; publish `session = ended` | P0 |
| SES-06 | Tối đa **một** phiên `active` (đọc hoặc nghe). Bắt đầu phiên đọc khi đang có phiên → hỏi "Kết thúc phiên đang chạy (*X*)?" — với phiên nghe thì dừng trình phát | P0 |
| SES-07 | Foreground service khi app ở nền và có phiên **đọc** chạy: thông báo cố định với đồng hồ + nút Tạm dừng / Kết thúc | P1 |
| SES-08 | Lịch sử phiên (U12): nhóm theo ngày; mỗi dòng: bìa, tên sách, giờ bắt đầu–kết thúc, thời gian thực, trang (đọc) hoặc chương (nghe), biểu tượng nguồn (NFC / thủ công / trình phát); xoá phiên sai (trừ lại số liệu) | P0 |
| SES-09 | Phiên đọc < 60 giây khi kết thúc → hỏi "Phiên quá ngắn, vẫn lưu?" | P1 |

**AC:** bắt đầu 20:00, tạm dừng tay 20:10–20:15, thiết bị báo vắng 20:30 → quay lại 20:40, kết thúc 21:00 → `activeSec` = 45 phút (± độ trễ thiết bị). Kill app 20:20, mở lại → đồng hồ hiện 15:00 và tiếp tục chạy.

---

## 8. NFC — Bookmark thông minh (Quân)

Chi tiết: [05-nfc.md](05-nfc.md).

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| NFC-01 | Chạm bookmark khi app đóng → Android mở app tới xử lý thẻ (intent `NDEF_DISCOVERED`, `readora://tag/...`) | P0 |
| NFC-02 | Chạm khi app đang mở → đọc trong app, cùng luồng | P0 |
| NFC-03 | Định tuyến theo 05-nfc §3 (không tồn tại / thu hồi / kho / người khác / chưa gán / đã gán ± phiên đang chạy) | P0 |
| NFC-04 | **Tự cấu hình:** ghi bookmark mới (U21) → tạo `tags` (`self`) → gán sách | P0 |
| NFC-05 | Gán / đổi sách (U22) — **chỉ sách `paper`**; đặt tên; thu hồi và khôi phục bookmark thuộc tài khoản đang hoạt động (U20) | P0 |
| NFC-06 | Chạm bookmark của sách đang có phiên đọc → mở U11 kết thúc phiên | P0 |
| NFC-07 | Nhận bookmark kho (`stock`) | P1 |
| NFC-08 | Đặt dịch vụ cấu hình (U23) + theo dõi đơn (U24) + huỷ khi `pending` | P1 |
| NFC-09 | Danh sách bookmark (U20) | P0 |

---

## 9. IOT — Góc đọc thông minh (Lộc)

Chi tiết: [04-iot.md](04-iot.md). **Không liên quan sách nói** (phương án D đã bỏ).

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| IOT-01 | Firmware: LD2410C + chống nhiễu theo `awayTimeoutSec` | P0 |
| IOT-02 | Firmware: LED `off / welcome / reading / away / test` + độ sáng | P0 |
| IOT-03 | Firmware: WiFiManager, MQTT TLS, tự kết nối lại, LWT | P0 |
| IOT-04 | Firmware: đèn chào chỉ khi phòng tối (BH1750) | P2 |
| IOT-05 | Firmware: nhấn ngắn bật/tắt đèn, giữ 5 giây mở mạng cài đặt Wi-Fi và báo LED nháy | P1 |
| IOT-06 | App: `MqttService` (kết nối, subscribe, publish, reconnect backoff) | P0 |
| IOT-07 | App: liên kết thiết bị bằng QR (U25) | P0 |
| IOT-08 | App: chi tiết thiết bị (U26) — trạng thái, điều khiển đèn, cấu hình, gỡ liên kết | P0 |
| IOT-09 | App: trạng thái góc đọc ở U01 và U10 | P0 |

**AC:** người ngồi vào → app nhận `presence = true` ≤ 2 giây. Rời chỗ → sau `awayTimeoutSec` app tự tạm dừng. Rút điện ESP32 → "Góc đọc offline" ≤ 60 giây.

---

## 10. SRCH — Tìm kiếm (Nhi)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| SRCH-01 | Ô tìm kiếm chung (U17), mở từ kính lúp trên U01, U02, U15 | P0 |
| SRCH-02 | Phạm vi: Tất cả · Trích đoạn · Ghi chú · Tên sách · Tác giả | P0 |
| SRCH-03 | Không phân biệt hoa/thường và dấu ("hanh phuc" khớp "hạnh phúc"; "d" khớp "đ") | P0 |
| SRCH-04 | Nhiều từ: mọi từ phải có (AND); `"cụm từ"` tìm chính xác cụm | P0 |
| SRCH-05 | Tô sáng từ khoá trên văn bản gốc có dấu (Highlight `lamp-soft`) | P0 |
| SRCH-06 | Lọc: sách, khoảng thời gian tạo, thể loại, định dạng | P1 |
| SRCH-07 | Xếp hạng: khớp nguyên cụm > khớp đủ từ; cùng nhóm thì mới hơn trước | P1 |
| SRCH-08 | 10 truy vấn gần nhất (trên máy) | P2 |
| SRCH-09 | Sổ tay (U15) + chi tiết entry (U16); entry sách nói hiện chip **▶ Chương · mm:ss**, chạm → phát đúng mốc (AUDIO-12) | P0 |

Tìm trên `entries.content`, `entries.reflection`, `entries.bookTitle`, `entries.audioRef.trackTitle`, `books.title`, `books.originalTitle`, `books.authors`. Thuật toán: [02-architecture.md §6](02-architecture.md#6-tìm-kiếm-tiếng-việt).

**AC:** 3.000 entries → kết quả ≤ 200 ms sau debounce 300 ms. Dữ liệu mẫu: `hanh phuc` → *Đêm trắng*, tô "hạnh phúc"; `dostoevsky` (phạm vi Tác giả) → 4 sách.

---

## 11. STAT — Thống kê & Dashboard (Nhi)

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| STAT-01 | Sách hoàn thành theo **tháng** (12 cột) và **quý** (4 cột) của năm chọn; Segmented Tháng/Quý | P0 |
| STAT-02 | Thời gian theo **ngày** (7 / 30 ngày) và **tuần** (12 tuần) | P0 |
| STAT-03 | Streak: hiện tại, dài nhất, lịch nhiệt 12 tuần | P0 |
| STAT-04 | Tốc độ đọc: trang/giờ trung bình 30 ngày (chỉ phiên `read` có `pagesRead > 0`); tốc độ từng sách ở U07 | P0 |
| STAT-05 | Thẻ số liệu: sách đã đọc năm nay, tổng giờ (đọc + nghe), số mục sổ tay, giờ nghe năm nay (STAT-09); số trang năm nay hiện trong thẻ tốc độ đọc. Mọi thẻ và biểu đồ ở U18 (kể cả STAT-06, STAT-07) theo **năm đang chọn** | P0 |
| STAT-06 | Phân bố thể loại sách đã đọc (thanh ngang, top 6) | P1 |
| STAT-07 | Phân bố đánh giá sao | P2 |
| STAT-08 | Bộ chọn năm; chú thích; chạm cột → số chính xác | P0 |
| STAT-09 | **Đọc / Nghe:** STAT-02 là cột chồng 3 lớp (Đọc `primary` · Nghe `primary-soft` có viền `primary` · Thủ công `surface-2`); thẻ "Giờ nghe năm nay" | P0 |
| STAT-10 | **Phiên đang chạy:** cột hôm nay ở STAT-02 thêm lớp "Đang chạy" (nền `primary-soft`, viền nét đứt `primary`) = thời gian của phiên `active`, không cộng vào tổng giờ/thẻ số liệu. Ô hôm nay ở lịch nhiệt (U18, U19) giữ `heat` theo check-in đã có + viền "hôm nay"; U19 hiện dòng "Phiên đang chạy sẽ tự check-in khi kết thúc". **AC:** dữ liệu mẫu 20:15 → cột 11/11 chỉ có lớp đang chạy 42 phút, ô 11/11 `heat-0`; lưu phiên ở U11 → cột thành Đọc 42, ô lên `heat-3`, streak 13 | P1 |

**Định nghĩa (bắt buộc thống nhất):**
- Sách hoàn thành trong kỳ = `status = finished` và `finishedAt` trong kỳ.
- Thời gian ngày D = Σ `activeSec` phiên `completed` có `localDate = D` (tách theo `kind`) + `checkins/D.manualMinutes × 60`.
- Tuần bắt đầu **thứ Hai**. Q1 = T1–T3 …
- Tốc độ = Σ `pagesRead` / Σ `activeSec` × 3600 (chỉ `kind = read`, `pagesRead > 0`).

**AC:** với dữ liệu mẫu, năm 2026: Tháng = `1,2,1,1,1,0,2,1,1,1,1,0`; Quý = `4,2,4,2`.

---

## 12. ADMIN — Phân hệ quản trị (Quân, Lộc, Huy, Nhi)

| Mã | Yêu cầu | Chủ | Ưu tiên |
|---|---|---|---|
| ADMIN-01 | Tổng quan (A01): người dùng (tổng / hoạt động 7 ngày), tổng sách, tổng giờ đọc + nghe, thiết bị online/tổng, đơn chờ xử lý (chạm → A07), biểu đồ người dùng mới theo tuần. Chỉ từ `users.stats` | Nhi | P1 |
| ADMIN-02 | Người dùng (A02, A03): tìm tên/email; lọc Hoạt động/Bị khoá/Admin; chi tiết + khoá/mở (bắt buộc lý do) + cấp/thu quyền admin; không tự khoá/hạ quyền mình | Quân | P1 |
| ADMIN-03 | Danh mục sách (A04, A05): lọc chưa xác minh; sửa; đánh dấu `verified`; xoá | Quân | P1 |
| ADMIN-04 | Thể loại (A06): thêm/sửa/ẩn/sắp xếp. Seed 13 thể loại (10-sample-data §2) | Huy | P0 (seed) / P1 (màn hình) |
| ADMIN-05 | Đơn bookmark (A07, A08): hàng đợi → nhận xử lý → ghi thẻ từng item → đã gửi → hoàn tất; huỷ có lý do | Quân | P1 |
| ADMIN-06 | Kho bookmark (A09): ghi hàng loạt thẻ kho; danh sách + trạng thái đã nhận | Quân | P1 |
| ADMIN-07 | Thiết bị IoT (A10, A11): đăng ký (sinh `deviceId`, QR, đoạn `secrets.h`), online/offline qua MQTT, chủ sở hữu, lệnh thử đèn, thu hồi liên kết | Lộc | P1 |

**AC:** đăng nhập admin, thử đọc `users/{B}/entries` bằng mọi cách → bị từ chối.

---

## 13. AUDIO — Sách nói (Nhi)

Chi tiết kỹ thuật: [08-audiobook.md](08-audiobook.md). **Không** dính tới IoT.

| Mã | Yêu cầu | Ưu tiên |
|---|---|---|
| AUDIO-01 | Khám phá LibriVox (U29): tìm theo tên hoặc tác giả, 7 gợi ý cổ điển sẵn có (10-sample-data §7; sách đã có trong thư viện hiện "Đã có trong thư viện" thay nút thêm), danh sách kết quả (tên, tác giả, ngôn ngữ, tổng thời lượng, số chương), sheet chi tiết + [Thêm vào thư viện] → `books` (`format = audio`, `source = librivox`, `status = reading`) | P0 |
| AUDIO-02 | Chuẩn hoá dữ liệu LibriVox: `sections` map/list, `num_sections` sai, fallback RSS, `http` → `https`, `playtime` chuỗi | P0 |
| AUDIO-03 | Thêm từ file máy (U32): chọn nhiều file (`mp3, m4a, m4b, aac, ogg, wav`), sắp xếp kéo thả, đổi tên chương, nhập tên/tác giả/thể loại; copy vào `<AppDocs>/audio/<bookId>/`; đọc thời lượng; cảnh báo > 500 MB | P0 |
| AUDIO-04 | Trình phát (U30): phát/tạm dừng, −10 giây/+30 giây (biểu tượng `replay_10` / `forward_30`), thanh tua, chương trước/sau | P0 |
| AUDIO-05 | Phát nền + thông báo media + điều khiển màn hình khoá/tai nghe Bluetooth; rút tai nghe → tạm dừng; audio focus (cuộc gọi) | P0 |
| AUDIO-06 | Tốc độ 0.75 / 1.0 / 1.25 / 1.5 / 1.75 / 2.0, lưu theo sách | P0 |
| AUDIO-07 | Hẹn giờ tắt: 15/30/45/60 phút, hết chương này; giảm âm dần 5 giây | P1 |
| AUDIO-08 | Danh sách chương (U31): chương hiện tại tô sáng, thời lượng, chương đã nghe xong có dấu ✓, chạm để chuyển | P0 |
| AUDIO-09 | Lưu vị trí: cục bộ mỗi 5 giây; Firestore khi tạm dừng/đổi chương/đóng/mỗi 60 giây; mở lại → phát tiếp chỗ mới nhất | P0 |
| AUDIO-10 | Phiên nghe tự ghi (`ListeningSessionTracker`) theo 08 §6: tạo/tạm dừng/kết thúc; tạm dừng ≥ 15 phút → kết thúc; < 60 giây → tự huỷ; hết sách → hỏi đánh dấu đọc xong (→ U08) | P0 |
| AUDIO-11 | **Đánh dấu theo mốc** (sheet từ U30): mốc chỉ đọc + nghe lại 10 giây, câu nghe được (tuỳ chọn), cảm nghĩ (tuỳ chọn), loại Trích đoạn/Ghi chú → entry có `audioRef`, `source = audio` | P0 |
| AUDIO-12 | Chip **▶ Chương · mm:ss** ở U07, U15, U16, U17; chạm → mở U30 tại `positionSec − 3` và phát | P0 |
| AUDIO-13 | Mini player khi có sách nói đang mở **và không có phiên đọc đang chạy**, chỉ trên màn có thanh điều hướng (U01, U02, U03, U07, U15, U16, U18, U19): bìa XS, tên, mốc, phát/tạm dừng; chạm → U30. **AC:** đang có phiên đọc → chỉ hiện Mini session bar; kết thúc phiên đọc mà sách nói vẫn mở → Mini player hiện lại; nút Đọc theo cùng thứ tự ưu tiên (06-screens §1) | P1 |
| AUDIO-14 | Lỗi: mất mạng khi phát LibriVox ("Mất kết nối. Đã giữ vị trí nghe."), LibriVox không phản hồi, file không có trên máy này (nút "Chọn lại file"), định dạng không hỗ trợ | P0 |

**AC:**
- Tìm "war and peace" → có kết quả của Leo Tolstoy; thêm vào thư viện → phát chương 1 ≤ 3 giây (4G).
- Tắt màn hình 5 phút → vẫn phát; điều khiển được từ màn hình khoá.
- Nghe 6 phút → tạm dừng 20 phút → mở app: có 1 phiên `listen` `completed`, `activeSec ≈ 360`, ngày hôm nay `qualified`.
- Đánh dấu ở Chương 12 · 18:42 → entry hiện trong Sổ tay với chip; chạm chip → phát từ 18:39.
- Kill app khi đang ở Chương 3 · 10:00 → mở lại sách → tiếp tục từ ≈ 10:00 (sai số ≤ 5 giây).

## Ghi nhận triển khai — 19/11/2026

- **SES · U01, U10–U12:** Đã có build đối chiếu Trang chủ, phiên đọc đang chạy/tạm dừng/offline, kết thúc và lịch sử phiên.
- **NFC/Admin · U20, U21, U24, A07–A09:** U20 lấy trạng thái đơn gần nhất. U21 có tiến trình ghi thẻ và lỗi. A07 có tab Đã hủy và lý do từ admin. A08 phân biệt chờ chạm, đang ghi và đã ghi. A09 lấy số lượng từ dữ liệu kho.
- **QUOTE/NOTE · U13–U14:** Chọn nguồn ảnh từ camera/thư viện, cắt ảnh, chọn dòng theo thứ tự nhận dạng, xem trước và sửa tay. Form giữ nguồn OCR và gắn phiên đúng sách khi lưu. Ghi chú có loại giữa chừng, sau phiên hoặc khi đọc xong.
- **SRCH · U15–U17:** Sổ tay lọc loại, sách và mục yêu thích. Chi tiết hỗ trợ sửa, sao chép, chia sẻ và xóa. Tìm kiếm hỗ trợ phạm vi, lọc sách/định dạng/thể loại/ngày, AND nhiều từ, tìm cụm trong ngoặc kép và tô sáng trên câu có dấu.
- **Kiểm thử nghiệm thu:** Kiểm tra camera, cắt ảnh và chất lượng OCR tiếng Việt trên máy Android thật. Đo ngưỡng SRCH với 3.000 mục trước khi đánh dấu đạt chỉ tiêu hiệu năng. Kiểm tra NFC trên thẻ vật lý theo [05-nfc.md](05-nfc.md).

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

## Tiến độ triển khai U09, U18 và U19 · 19/11/2026

- U09 hiển thị ghi chú gần nhất của sách đã gán nếu có. Nhánh thẻ kho khóa nút Nhận bookmark khi đang xử lý yêu cầu.
- CHK-02/04 · U19 có chọn sách khi check-in thủ công, lịch tháng với năm mức nhiệt, chi tiết các phiên đã lưu và thông báo khi phiên còn chạy.
- STAT-01/02/03/04/05/08/09 · U18 giữ biểu đồ sách theo tháng/quý và các thẻ theo năm, thêm thời gian đọc/nghe/thủ công theo 7 ngày, 30 ngày và 12 tuần, lịch nhiệt, streak, tốc độ 30 ngày và số trang năm chọn.
- STAT-10 · Phút phiên đang chạy hiển thị riêng; nhiệt và tổng giờ dựa trên dữ liệu đã lưu. Lớp đang chạy hiện dùng viền liền. CHK-05 ghi streak vào hồ sơ Firestore, STAT-06 thể loại và STAT-07 sao vẫn cần hoàn thiện. Streak trên giao diện tính từ ngày đủ điều kiện.

## Lượt triển khai U25–U32 · 19/11/2026

- IOT-07/08 · U25 hiển thị trạng thái kết nối và hiện diện. U26 rà các chế độ đèn và mức sáng. Mức hiển thị 1–100% được đổi sang giá trị MQTT; thao tác đèn khả dụng khi góc đọc trực tuyến.
- AUTH-06/08 · U27 dùng ảnh HTTPS của hồ sơ và chữ viết tắt dự phòng, có lối trở về quản trị theo vai trò. U28 cho biết phiên bản 1.0.0 và dẫn về U26 để chỉnh thời gian tự tạm dừng. Chưa liên kết góc đọc thì công tắc tự tạm dừng bị vô hiệu.
- AUDIO-01/03/04/06/07/08 · U29 có bảy truy vấn gợi ý, chi tiết trước khi thêm và thêm vào Đang đọc. U30 có trạng thái tải, lỗi, thử lại và tốc độ 1.75×. U31 hiển thị lựa chọn hẹn giờ, chương hiện tại và chương đã nghe xong trong lượt mở trình phát. U32 cho đổi thứ tự, đổi tên chương, chọn thể loại và xem tiến độ theo file.
- Còn mở · CHK-06 thông báo 21:00, lối debug bảy lần chạm và gắn lại file cho cùng mục sách ở U30. Trạng thái file thiếu hiện dẫn đến luồng nhập U32. Kiểm thử tương tác Android thật xem 07-roadmap.

## Triển khai C06 và A03 · 19/11/2026

- AUTH-05 · Mất quyền truy cập do khoá, đăng xuất hoặc đổi tài khoản làm trình phát cũ bị giải phóng, bộ hẹn giờ và tác vụ đồng bộ của trình phát bị hủy. Luồng thu hồi không gọi lệnh kết thúc phiên và không ghi bổ sung vào Firestore. Phiên đang khởi tạo cũng không phát sau khi tài khoản đã đổi.
- ADMIN-02 · Sheet khoá hiện tên, hậu quả và lý do người dùng sẽ thấy. Nút xác nhận bị vô hiệu nếu lý do trống hoặc chỉ chứa khoảng trắng. C06 hiện email, lý do và cung cấp thao tác đăng xuất hoặc sao chép email admin.
- Khi mở khoá, tài khoản có thể ghi lại theo Rules. Phiên còn active trong Firestore tiếp tục dùng cơ chế phiên đã có. Kiểm tra hệ điều hành dừng phát nền khi app thực sự ở nền vẫn nằm trong lượt Android thực tế.

## Triển khai U09–U12 · 19/11/2026

- **SES-01** — U09 đếm ngược 3 giây khi bookmark liên kết đúng sách. Có thể bấm để đi tiếp ngay hoặc đóng sheet để huỷ. Hết giờ mở xác nhận trang bắt đầu.
- **SES-06** — Khi bắt đầu đọc sách khác, app hỏi xác nhận. Với phiên đọc, người dùng lưu ở U11 trước khi chuyển. Với phiên nghe, app dừng trình phát, xác nhận phiên đã kết thúc rồi bắt đầu đọc.
- **SES-07** — Android có thông báo nền với đồng hồ, Tạm dừng hoặc Tiếp tục và Kết thúc. Kết thúc mở U11 để xác nhận trang và lưu. Thao tác từ thông báo cần kiểm tra trên thiết bị thật.
- **SES-08** — Xoá phiên đã lưu ở U12 yêu cầu xác nhận. Số liệu tương ứng được trừ trong cùng giao dịch. Check-in thủ công, trang hiện tại và ghi chú được giữ.

## Triển khai U29–U32 · 19/11/2026

- **AUDIO-01/02** — U29 đọc `sections` dạng danh sách hoặc map, sắp theo số chương và dùng RSS khi dữ liệu chương thiếu URL. Kết quả lấy số chương từ danh sách có thể phát.
- **AUDIO-03/14** — U32 chọn nhiều file, sắp xếp và đổi tên chương qua ba bước. Khi U30 thiếu file, U32 gắn lại vào sách cũ. Số file phải khớp số chương để giữ mốc nghe và thứ tự.
- **AUDIO-09/10/12** — Khôi phục vị trí mới nhất theo tài khoản, phát tiếp khi chạm mốc Sổ tay, kết thúc phiên tại thời điểm tạm dừng nếu quá 15 phút và hỏi đánh dấu hoàn thành khi nghe hết sách.
- **AUDIO-13** — Thanh mini xuất hiện ở shell khi đã mở sách nói. Phiên đọc có ưu tiên. Hộp xác nhận và U11 xử lý chuyển từ đọc sang nghe.

## Triển khai U18, U19 và U28 · 19/11/2026

- **CHK-05** — Ghi streak hiện tại và dài nhất cùng giao dịch check-in tay, ghi phiên đủ điều kiện hoặc xoá phiên đã lưu. Xoá phiên nghe mới cũng trừ số liệu của sách khi phiên đã cộng vào sách.
- **CHK-06** — U28 bật/tắt một thông báo cục bộ nhắm mốc 21:00 giờ máy. Ngày đã đủ điều kiện theo trạng thái đã đồng bộ sẽ được bỏ qua. Chạm thông báo mở U19 cho tài khoản hiện tại. Android có thể giao muộn khi quyền báo thức chính xác chưa được cấp.
- **STAT-06/07/10** — U18 hiển thị top sáu thể loại, biểu đồ đủ năm mức sao theo năm đã chọn và viền nét đứt cho phút phiên đang chạy. Phút chưa lưu vẫn được giữ riêng.
- **AUTH-08** — U28 tách Về Readora và Phiên bản. Bản debug mở công cụ tạo dữ liệu mẫu sau bảy lần chạm vào phiên bản.

## U06–U07, U14–U17 và U25–U26 · 20/11/2026

- BOOK-03/09. U07 có mục **Trạng thái và ngày đọc**. Chuyển qua lại giữa bốn trạng thái giữ tiến độ và ngày bắt đầu. Ngày kết thúc cùng ngày với lần bắt đầu được lưu theo thứ tự hợp lệ. Xóa có hai xác nhận, dọn entry và phiên đã lưu, gỡ liên kết bookmark và dọn file sách nói trên máy đang giữ file. Nếu bị gián đoạn, mở lại U07 để tiếp tục xóa. Phần tự chuyển trạng thái từ phiên đầu tiên và cập nhật bộ đếm mọi đường ghi được theo dõi ở [07-roadmap.md](07-roadmap.md#đối-chiếu-toàn-bộ-project--20112026).
- NOTE-05/SRCH. U14 nhận nhãn phân cách bằng dấu phẩy. Tối đa 10 nhãn, mỗi nhãn tối đa 40 ký tự. U15 và U16 hiện nhãn. U17 lưu tối đa 10 truy vấn mỗi tài khoản trên máy khi xác nhận tìm hoặc mở kết quả.
- IOT/ADMIN. A10 hiện tên chủ thiết bị, A11 hiện tên và email. A01/A10/A11 theo dõi online qua MQTT status. Chi tiết phiên đọc và hiện diện dùng trong luồng của chủ thiết bị. Firmware có cổng Wi-Fi và BH1750 điều khiển đèn chào. Cách giữ nút 5 giây trên firmware hiện tại được ghi trong [spec IoT](04-iot.md).

## Đồng bộ sách, sổ tay và A01 · 20/11/2026

BOOK-02/03/08/09 và NOTE-02/03/04. U06 cho chọn ngày và trạng thái khi tạo hoặc sửa sách. Phiên đầu tiên chuyển sách Muốn đọc sang Đang đọc và điền ngày bắt đầu nếu chưa có. U08 mở lại đánh giá, ngày hoàn thành và ghi chú cuối đã lưu. Tạo, đổi trạng thái hoàn thành, xóa sách, tạo và xóa mục sổ tay cập nhật bộ đếm trong giao dịch. Ghi chú cuối phiên đọc cũng được tính.

A01 hiện tổng số sách từ số liệu hồ sơ. Với dữ liệu mẫu, 22 + 14 + 31 + 3 + 9 + 6 = 85.

## T14, AUTH-02, IOT-06 và U28 · 20/11/2026

- T14. U06 lưu sách mới và U14 lưu trích đoạn gõ tay/OCR vào hàng đợi trên máy. Mục chờ hiện trong thư viện và sổ tay, còn sau khi khởi động lại. Sau khi kiểm tra đúng tài khoản đang hoạt động, app tự đồng bộ và giữ nguyên số lượng khi gửi lại. ISBN trùng với sách cũ được dùng lại cho các trích đoạn còn chờ. Mục lỗi có thể thử lại hoặc bỏ bản lưu trên máy.
- AUTH-02. C03 dùng logo và phông Google Sans chính thức. APK dùng khóa release riêng hoặc khóa QA khi kiểm thử. Google Sign-In thật cần bật provider, Web OAuth client ID và đăng ký fingerprint chứng chỉ APK trên Firebase.
- IOT-06/IOT-08/ADMIN-07. Chủ thiết bị nhận trạng thái chi tiết và quyền điều khiển. Admin dùng luồng trạng thái/firmware và lệnh thử riêng. Các thao tác đi qua cổng HTTPS xác minh Firebase ID token.
- U28. Bản debug ghi bộ dữ liệu vào tài khoản được chỉ định của Firebase Emulator. U28 yêu cầu hai lần xác nhận. Rules môi trường thật không được mở thêm quyền ghi đè toàn bộ dữ liệu.

## Rà tích hợp AUTH, SES, IOT và ADMIN · 20/11/2026

- AUTH-01, AUTH-05 và SES chờ hồ sơ hoạt động trước khi mở luồng Firestore cho phiên và check-in. Rà lại sau khi thấy lỗi quyền thoáng qua trong log Android lúc tạo tài khoản.
- SES-01 giữ góc đọc mặc định khi vào từ bookmark hoặc từ màn chưa tải danh sách thiết bị. SES-04 chỉ tự tạm dừng khi đã nhận trạng thái vắng. Khi thiết bị online lại trong phiên, app gửi lại trạng thái đang đọc/tạm dừng.
- ADMIN-04 dùng thứ tự 13 thể loại trong §2 dữ liệu mẫu. A06 xem được danh sách mặc định trong preview và thao tác ghi chỉ bật khi dùng Firebase.

## Rà APK Android · 22/11/2026

- AUTH-09. C07 phân biệt sai thông tin đăng nhập, tài khoản Firebase Auth bị vô hiệu hóa và hồ sơ thiếu quyền quản trị.
- T14. U06 hiện thông báo chờ đồng bộ khi thực sự phải lưu cục bộ. Giao dịch trực tiếp và lần gửi lại dùng chung ID để giữ số đếm nhất quán.
- LOOKUP-05. Bìa dự phòng M/L dùng token và canh trái dưới theo BookCover. Tên sách xuống dòng giữa các từ, giảm cỡ chữ đến 10 rồi dùng chữ cái đầu nếu vẫn quá dài.

## Luồng tải hồ sơ đăng nhập · 28/11/2026

- AUTH-02/04/05/09. C03, Google và C07 mở màn theo hồ sơ vừa đọc từ Firestore máy chủ. Theo dõi hồ sơ tiếp tục sau khi mở màn để cập nhật khoá tài khoản và vai trò. Khi đăng nhập User, cập nhật `lastActiveAt` chạy nền. Lượt đọc hồ sơ có giới hạn 8 giây và dùng thông báo riêng nếu hết thời gian.
- Kiểm thử 112 ca Flutter và `flutter analyze` không có lỗi. Các ca hồi quy xác minh lượt ghi hoạt động chạy nền, bỏ qua bản cache cũ sau xác minh, cách ly hồ sơ theo UID và giới hạn chờ. APK IoT đã ký cùng chứng chỉ của bản trước. Thời gian đăng nhập trên điện thoại thật còn cần đo.

## Thêm lại sách theo ISBN sau khi xoá · 01/12/2026

- BOOK-09 và LOOKUP-01. Màn quét xác nhận ISBN trong thư viện bằng dữ liệu Firestore máy chủ. Sách đang xoá hiện trạng thái và có lối trở về để tiếp tục xoá. Sau khi giao dịch xoá hoàn tất, người đọc có thể tra và thêm lại cùng ISBN. Lượt thêm mới kiểm tra trùng trên máy chủ, còn lượt thử lại hàng đợi giữ cơ chế gộp theo ID.
- Khi xoá sách đã đồng bộ, app yêu cầu thử lại nếu lượt ghi liên quan vẫn đang chạy. Sau khi đánh dấu sách đang xoá trên Firestore, app dọn các mục còn chờ của sách trên máy trước khi hoàn tất xoá. Nếu chưa đánh dấu được sách, hàng đợi vẫn giữ dữ liệu. Cơ chế này dùng Rules và dữ liệu Firestore hiện tại.
- Firebase Emulator xác minh thêm, đánh dấu xoá, xoá rồi tạo lại cùng ID ISBN với Rules hiện tại. Bộ đếm được kiểm tra theo thứ tự 1, 0, 1. Toàn bộ 116 test Flutter đã qua và phân tích tĩnh báo 0 vấn đề.
