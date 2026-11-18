# 05 — NFC: Bookmark thông minh & dịch vụ cấu hình (Quân)

## 1. Định dạng dữ liệu trên thẻ

Chip **NTAG213** (144 byte bộ nhớ người dùng). Thẻ chứa **một NDEF message** gồm 2 record:

| # | Loại | Nội dung | Mục đích |
|---|---|---|---|
| 1 | URI record | `readora://tag/{tagId}` | Định danh bookmark |
| 2 | Android Application Record (AAR) | `com.readora.app` | Đảm bảo Android mở đúng app Readora |

- `tagId`: 12 ký tự `[a-z0-9]` ngẫu nhiên. Tổng dung lượng ≈ 50 byte — dư nhiều.
- **Không** lưu id sách trên thẻ. Liên kết thẻ ↔ sách nằm ở `tags/{tagId}.bookId` → đổi sách không cần ghi lại thẻ.
- **Không khoá vĩnh viễn** thẻ (để còn ghi lại khi cần). Đặt mật khẩu ghi NTAG: ngoài phạm vi.
- Ghi thêm `tagUid` (UID phần cứng 7 byte, dạng hex) vào Firestore để tham khảo.
- Bookmark **chỉ gán cho sách `format = paper`** (ebook và sách nói không có bản giấy để kẹp bookmark). Mọi danh sách chọn sách trong U21, U22, U23 lọc `format == paper`.

## 2. Đọc thẻ

| Tình huống | Cơ chế |
|---|---|
| App đang đóng / ở nền | Android phát intent `NDEF_DISCOVERED` (khớp `scheme=readora host=tag`) → `MainActivity` → `MethodChannel("readora/nfc_intent")` → Dart điều hướng `/nfc/tag/{tagId}` |
| App đang mở | `NfcService` bật `NfcManager.startSession` khi app ở foreground → đọc URI → cùng luồng xử lý |
| Thẻ trắng / không phải Readora | Chỉ đọc được khi app đang mở (không có intent) → đề nghị "Ghi bookmark mới" |

> Điện thoại phải **mở khoá màn hình** thì Android mới đọc NFC. Ghi chú này vào màn onboarding và kịch bản demo.

## 3. Định tuyến khi chạm thẻ (`/nfc/tag/{tagId}` → U09)

```
Đọc tags/{tagId}
├─ Không tồn tại ............................. "Bookmark không hợp lệ" + [Ghi lại thẻ này]
├─ status == revoked ......................... "Bookmark đã bị thu hồi"
├─ ownerUid == null (thẻ kho) ................ "Nhận bookmark này?" → [Nhận] → chọn sách (U22)
├─ ownerUid != tôi ........................... "Bookmark thuộc tài khoản khác"
├─ ownerUid == tôi, bookId == null ........... "Bookmark chưa gán sách" → chọn sách (U22)
└─ ownerUid == tôi, bookId != null
   ├─ Có phiên active của chính sách này ..... mở U11 (Kết thúc phiên)
   ├─ Có phiên active của sách khác .......... "Đang đọc X. Kết thúc và chuyển sang Y?"
   └─ Không có phiên active .................. U09: bìa, tên, trang đang đọc, ghi chú gần nhất,
                                                 [Bắt đầu đọc] (đếm ngược 3 giây, chạm để huỷ)
```

## 4. Ba cách cấp bookmark

### ① Tự cấu hình — `source = self` (User, P0)

1. User mở **Bookmark của tôi (U20)** → **Ghi bookmark mới (U21)**.
2. Chọn sách giấy cần gán (hoặc để trống) và đặt tên (mặc định "Bookmark {n}", n = số bookmark đang có + 1).
3. Màn chờ: "Đặt thẻ NFC trắng vào mặt sau điện thoại".
4. App sinh `tagId`, ghi NDEF, đọc lại kiểm tra → tạo `tags/{tagId}` (`ownerUid = uid`, `source = self`) → cập nhật `books.tagId`.
5. Thành công: "Đã tạo bookmark cho *Algorithms to Live By*" (ví dụ ở [10-sample-data.md §4](10-sample-data.md#4-trạng-thái-đang-diễn-ra-lúc-2015-ngày-11112026)).

Lỗi phải xử lý: thẻ không ghi được (đã khoá, không phải NDEF), thẻ đã là bookmark Readora của người khác (không ghi đè), rút thẻ quá sớm ("Chưa ghi xong. Giữ thẻ yên sau điện thoại đến khi máy rung, rồi thử lại.").

**Tên bookmark (`label`):** thẻ tự ghi và thẻ kho vừa nhận dùng mặc định "Bookmark {n}" (đổi được ở U20); thẻ do admin ghi cho đơn đặt dịch vụ tự đặt "Bookmark {mã đơn}-{i}", ví dụ "Bookmark RD-0009-1".

### ② Bookmark chính hãng chưa có chủ — `source = stock` (Admin ghi, User nhận, P1)

1. Admin mở **Kho bookmark (A09)** → "Ghi hàng loạt".
2. Chạm lần lượt từng thẻ trắng; mỗi thẻ: sinh `tagId`, ghi NDEF, tạo `tags/{tagId}` với `ownerUid = null`, `source = stock`. Bộ đếm "Đã ghi 7 thẻ".
3. User mua bookmark, chạm lần đầu → "Nhận bookmark này?" → bookmark thành của user → chọn sách.

### ③ Đặt dịch vụ cấu hình sẵn — `source = order` (P1)

```
User (U23)                         Admin (A07, A08)                    User
──────────                         ────────────────                    ────
Chọn sách trong thư viện
+ số bookmark trống thêm
+ người nhận, SĐT, địa chỉ, ghi chú
→ Gửi yêu cầu ── pending ──────► Hàng đợi đơn
                                   [Nhận xử lý] ── processing
                                   Với mỗi item: chạm thẻ trắng
                                   → ghi NDEF, tạo tags với
                                     ownerUid = khách, bookId = item.bookId,
                                     source = order, orderId
                                   → items[i].tagId = tagId
                                   [Đã gửi hàng] ── shipped ──────────► U24 hiện "Đang giao"
                                                                        Nhận thẻ, chạm là đọc ngay
                                   [Hoàn tất] ── completed
Huỷ khi còn pending ── cancelled   Huỷ kèm lý do ── cancelled
```

- Đơn chỉ chứa **bản sao** `bookId` + `bookTitle` mà user chọn → admin không cần (và không được) đọc thư viện của user.
- Mỗi lần đổi trạng thái thêm một dòng vào `history`.
- **Không có thanh toán** — ghi rõ trong UI: "Readora sẽ liên hệ để xác nhận".
- Khi khách đã xoá sách trong đơn trước lúc admin ghi thẻ: thẻ vẫn tạo với `bookId` đó; lần chạm đầu app phát hiện sách không tồn tại → chuyển sang "chưa gán sách".

## 5. Quản lý bookmark (U20, U22)

- Danh sách: tên bookmark, bìa nhỏ + tên sách đang gán, nguồn (Tự ghi / Chính hãng / Đặt dịch vụ), ngày (`createdAt`; thẻ kho dùng `claimedAt`). Thẻ của đơn chưa `completed` hiện thêm nhãn trạng thái đơn ("Đang xử lý" / "Đang giao") — thẻ đã thuộc về user từ lúc admin ghi.
- Hành động: đổi sách, đặt tên, thu hồi (thẻ vật lý vẫn còn nhưng chạm sẽ báo đã thu hồi).
- Khi sách chuyển `finished`: gợi ý "Chuyển bookmark sang sách khác?" (danh sách sách `reading`/`want`).
- Đồng bộ hai chiều: đổi sách cho tag → cập nhật `books.tagId` của sách cũ (null) và sách mới, dùng `WriteBatch`.

## 6. POC Sprint 0 (Quân)

1. Ghi `readora://tag/test123` + AAR lên NTAG213 bằng app thử.
2. Tắt app → chạm thẻ → app mở và in ra `tagId`.
3. App đang mở → chạm thẻ → đọc được trong app, không bị Android bật màn hình chọn app.
4. Đo thời gian từ chạm đến hiển thị: mục tiêu ≤ 1,5 giây.
