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
| App đang mở | `MainActivity` bật Reader Mode khi activity ở tiền cảnh → đọc URI NDEF → gửi tới cùng kênh Flutter |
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
- Chủ thẻ có thể đổi sách, đặt tên, thu hồi và khôi phục. Thu hồi gỡ liên kết sách và giữ mã thẻ vật lý. Khi thẻ đang thu hồi, chạm thẻ sẽ báo đã thu hồi.
- Chủ thẻ vào U20, mở menu của thẻ và chọn **Khôi phục bookmark**. Thẻ trở về **Chưa gán** với cùng chủ sở hữu, mã NFC và tên cũ. Chọn **Đổi sách** hoặc chạm lại để chọn một cuốn sách giấy. Thẻ của đơn bị hủy vẫn bị chặn.
- Khi sách chuyển `finished`: gợi ý "Chuyển bookmark sang sách khác?" (danh sách sách `reading`/`want`).
- Đồng bộ hai chiều: đổi sách cho tag → cập nhật `books.tagId` của sách cũ (null) và sách mới, dùng `WriteBatch`.

## 6. POC Sprint 0 (Quân)

1. Ghi `readora://tag/test123` + AAR lên NTAG213 bằng app thử.
2. Tắt app → chạm thẻ → app mở và in ra `tagId`.
3. App đang mở → chạm thẻ → đọc được trong app, không bị Android bật màn hình chọn app.
4. Đo thời gian từ chạm đến hiển thị: mục tiêu ≤ 1,5 giây.

## Ghi nhận lượt build bookmark — 19/11/2026

- U20 đọc mã và trạng thái đơn gần nhất. U21 có chọn sách hoặc để trống, chờ chạm, đang ghi, thành công và thử lại sau lỗi. U24 hiển thị danh sách và chi tiết đơn.
- A07 minh họa sáu đơn, gồm RD-0010 do khách hủy và RD-0008 do admin hủy với lý do “Spam đơn bookmark”. A08 dùng sự kiện ghi để phân biệt chờ chạm và đang ghi. A09 hiển thị kho từ dữ liệu thẻ.
- Các trạng thái ghi và kho 8/7/1 được đối chiếu bằng widget test với dữ liệu mẫu. Kiểm tra đọc, ghi và đọc lại NDEF trên điện thoại/thẻ thật là lượt riêng. Xem [bản build và ảnh](07-roadmap.md#nhật-ký-build-flutter--19112026).

## Lượt đối chiếu U22–U23 — 19/11/2026

U22 đã chỉnh bìa sách, trạng thái đang gán và nhãn bookmark từ đơn đang giao. Luồng chọn sách tiếp tục chỉ nhận sách giấy và ưu tiên nhóm đang đọc. U23 đã chỉnh bìa, checkbox chọn nhiều và khoảng cuộn form người nhận. Địa chỉ dùng ô hai dòng có thể cuộn khi nội dung dài hơn. Gửi yêu cầu tiếp tục dùng mã yêu cầu ổn định để thử lại.

Ba frame Figma dùng làm chuẩn là U22 74:21, U23 79:178 và U23 người nhận 79:262. Dữ liệu U23 minh họa lúc tạo RD-0009, khi Why We Sleep chưa có bookmark. Ảnh và thao tác dựng bằng widget test có dữ liệu mô phỏng.

- [Ảnh Figma · trước · sau](../../Readora_firmware/app/build/order-review/Readora-Figma-U22-U23.zip)
- [APK debug Android Emulator](../../Readora_firmware/app/build/readora-figma-u22-u23-debug.apk)
- Kiểm tra thực tế đổi liên kết bookmark và gửi đơn với Firestore/Android cần thực hiện trong lượt thử tích hợp.

## Rà U09 trên Flutter · 19/11/2026

Widget test dựng năm nhánh thẻ đã gán, thẻ kho, chưa gán, của người khác và đã thu hồi. Nhánh đã gán mở đúng sách, sử dụng bìa có ruy băng và hiện ghi chú mới nhất của sách nếu có. Ca Android với thẻ vật lý, NDEF và mở app từ trạng thái tắt được giữ cho lượt tích hợp. Đếm ngược 3 giây theo mockup cần xác nhận ở bước bắt đầu đọc.

## Đếm ngược U09 · 19/11/2026

Sheet của thẻ đã gán mở xác nhận trang bắt đầu sau 3 giây. Nút chính mở bước xác nhận ngay. Chạm vùng tối hoặc đóng sheet huỷ bộ đếm. Nếu đúng cuốn đang có phiên đọc, app mở U11. Ca dùng thẻ NFC thật vẫn cần chạy trên Android.

## Kiểm thử thẻ vật lý · 26/11/2026

Người dùng đã thử trên Android thật và xác nhận thẻ tự ghi có nhãn **Tự ghi**, gán đúng bìa, tên và số trang, mở được sách khi app đang mở hoặc đã đóng, bắt đầu và kết thúc phiên, đổi tên và đổi sách. Ca thu hồi tái hiện được trạng thái **Đã thu hồi** trên U20, từ đó bổ sung thao tác khôi phục. Bản APK sau đó đã có nút khôi phục, nhưng lần thử trên Android thật vẫn báo không khôi phục được.

Flutter 106 test đạt, gồm ca U20 khôi phục thành **Chưa gán**. Firebase Emulator xác nhận chủ đang hoạt động khôi phục được thẻ tự ghi và thẻ kho của mình. Tài khoản khác, thẻ kho chưa có chủ và thẻ của đơn hủy bị từ chối. Firestore Rules chỉ cho phép đổi trạng thái và thời điểm cập nhật trong thao tác khôi phục.

### Sửa lỗi khôi phục trên Firebase thật · 26/11/2026

Rules đang chạy trên `readora-cf9a0` chỉ cho cập nhật bookmark còn hoạt động. Chạy đúng Rules đó trong Emulator tái hiện HTTP 403 khi chủ thẻ chuyển `revoked` sang `active`. Chạy Rules mới xác nhận chủ thẻ khôi phục được và tài khoản khác hoặc thẻ từ đơn đã hủy vẫn bị từ chối. Sau khi triển khai, bản Rules đọc lại từ Firebase khớp bản đã kiểm thử.

U20 có thông báo riêng khi máy chủ từ chối quyền và khi app không kết nối được máy chủ. Flutter analyze báo 0 lỗi và 108 test đạt, gồm hai ca phân biệt lỗi quyền và kết nối. Các lỗi nghiệp vụ như bookmark thuộc tài khoản khác vẫn dùng thông báo tương ứng. Với APK đã có nút **Khôi phục bookmark**, kiểm thử lại bằng dấu ba chấm của thẻ **Đã thu hồi** → **Khôi phục bookmark** → kiểm tra trạng thái **Chưa gán** → **Đổi sách** → chạm lại thẻ vật lý. Cần xác nhận ca này trên thiết bị của người báo lỗi.

## Gỡ bookmark khi xóa sách · 20/11/2026

Khi kết thúc xóa U07, Firestore gỡ `tags.bookId` trong cùng giao dịch với tài liệu sách. Thẻ và chủ sở hữu được giữ, để U20/U22 có thể gán lại.

## Đọc thẻ khi Readora đang mở · 01/12/2026

Android dùng Reader Mode để đọc NDEF khi activity ở tiền cảnh. Khi ghi bookmark, chế độ ghi tạm thay chế độ đọc và trả quyền đọc khi ghi hoặc huỷ xong. Khi app ở nền, Android vẫn mở bookmark qua intent NDEF. Kênh chuyển thẻ vào Flutter dùng chung cho hai trường hợp.

Widget test xác nhận bookmark vẫn mở đúng sách với cấu hình có góc đọc liên kết. Cần nghiệm thu trên Android và thẻ vật lý cho cả ba trạng thái app đang mở, app ở nền và vừa hoàn tất ghi thẻ.
