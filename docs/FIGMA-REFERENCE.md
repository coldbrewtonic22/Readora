# Readora — Figma reference

Saved at the user's request on 2026-11-18 as the visual reference for future app UI implementation.

- Design file: [Readora — Mockup](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup)
- Starting page: [U · Home & Library](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=6-4)
- File key: `n7yvB3b9aKqX64p5fFQVZN`
- Starting page ID: `6:4`
- Related repository: https://github.com/coldbrewtonic22/Readora

Before implementing UI, read `../AGENTS.md`, `SPEC.md`, `mockup/MOCKUP-SPEC.md`, and the relevant files in `spec/`. Inspect the current Figma frames for the requested screens; the file may change after this reference was saved.

File access and read-only Plugin API execution were verified on 2026-11-18. No design changes were made, and write/save permission has not yet been verified by a mutation.

The user instructed that GitHub must not be modified. Saving this reference locally does not authorize commits, pushes, pull requests, or remote edits.

## Figma dùng cho lượt U13–U17

- [U · Notebook & Search](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=6-6)
- U13 `64:77`, `64:120`, `64:174`, U14 `66:120`, `59:21`, U15 `66:169`, `66:311`, U16 `67:331`, U17 `67:432`, `67:500`.
- Xem [nhật ký build cục bộ](spec/07-roadmap.md#nhật-ký-build-flutter--19112026) để mở ảnh Figma cùng ảnh Flutter trước và sau.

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

## Quy trình Figma → Flutter

- Trước mỗi lượt build hoặc sửa giao diện, mở frame hiện tại trong Readora — Mockup và ghi mã frame. Rà bố cục, typography, màu, khoảng cách, component và các trạng thái liên quan cùng spec.
- Chỉnh Flutter bằng component và token của dự án. Chụp màn hình ở cùng kích thước và dữ liệu mẫu với frame. Dùng 360 × 800 khi frame được thiết kế theo kích thước này. Với màn có sẵn, lưu ảnh Figma, Flutter trước và Flutter sau.
- Ghi đường dẫn frame, bộ ảnh và chênh lệch còn lại vào các spec liên quan. Nếu phiên chưa mở được Figma, dùng PNG xuất từ frame để đối chiếu và ghi rõ phiên bản hoặc ngày xuất. Nếu chưa có cả hai nguồn, đánh dấu phần giao diện đang chờ đối chiếu.
- U09, U18 và U19 đang chờ rà lại với frame gốc. Bộ ảnh đã bàn giao gồm ảnh Flutter và ảnh Android cũ của U09. Xem [ghi nhận tại spec màn hình](spec/06-screens.md).

## Lượt U25–U32 · 19/11/2026

Các trang cần so frame gốc gồm U · Bookmarks & Devices (U25, U26), U · Profile & Settings (U27, U28) và U · Audiobook (U29–U32). Flutter đã được rà theo mockup spec và asset Figma cục bộ. Phiên này chưa truy cập được frame gốc. Xem [spec màn hình](spec/06-screens.md) và [ảnh Flutter trước/sau](../Readora_firmware/app/build/device-audio-review/Readora-U25-U32-Flutter.zip).

## Lượt C06 và A03 · 19/11/2026

Đã đọc design context và ảnh trực tiếp từ ba frame gốc: [C06](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=87-288), [A03](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=90-274) và [sheet khoá A03](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=90-359). Xem [bộ ảnh đối chiếu 360 × 800](../Readora_firmware/app/build/account-lock-review/Readora-C06-A03-Figma-Flutter.zip) và [kết quả kiểm thử](spec/07-roadmap.md).

## Lượt U09–U12 · 19/11/2026

Đã lấy thiết kế và ảnh trực tiếp từ bốn frame U09 52:451, U10 53:320, U11 54:423 và U12 54:484. [Liên kết từng frame và hành vi](spec/06-screens.md#đối-chiếu-u09u12--19112026) · [Bộ ảnh 360 × 800](../Readora_firmware/app/build/session-flow-review/Readora-U09-U12-Figma-Flutter.zip)

## Lượt sách nói U29–U32 · 19/11/2026

Đã đọc thiết kế và ảnh trực tiếp từ tám frame của trang U · Audiobook, gồm bốn màn chính, biến thể thiếu file, hẹn giờ, chọn file và minh hoạ mini player. Flutter dùng asset nút kéo từ Figma ở U30 và các thành phần chung của Readora. [Frame gốc theo màn](spec/06-screens.md) · [Bộ ảnh 360 × 800](../Readora_firmware/app/build/audiobook-flow-review/Readora-U29-U32-Figma-Flutter.zip)

## Lượt U18, U19 và U28 · 19/11/2026

Đã đọc thiết kế và ảnh từ 10 frame của hai trang U · Stats & Check-in và U · Profile & Settings. [Bảng frame theo màn](spec/06-screens.md) · [Bộ ảnh trước/sau 360 × 800](../Readora_firmware/app/build/progress-flow-review/Readora-U18-U19-U28-Figma-Flutter.zip)

## Lượt sách, sổ tay và thiết bị · 20/11/2026

Đã đọc thiết kế và xuất PNG của 10 frame gốc. Nguồn Figma và ảnh Flutter có trong [thư mục đối chiếu](../Readora_firmware/app/build/books-device-review/).

| Màn | Node |
| --- | --- |
| U06 / U07 | `50:762` / `51:656` |
| U14 / U15 / U16 / U17 | `66:120` / `66:169` / `67:331` / `67:432` |
| U25 / U26 | `74:101` / `80:269` |
| A10 / A11 | `91:629` / `91:816` |

[Readora — Mockup](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup)

Ảnh Flutter 360 × 800 sử dụng dữ liệu widget test. Ảnh trước sửa lấy từ các lượt gần nhất ở tám màn U. A10/A11 có ảnh Figma và ảnh Flutter mới. Các thao tác mới về trạng thái và nhãn dùng thành phần hiện có của app.

[Bộ ảnh ZIP](../Readora_firmware/app/build/books-device-review/Readora-Figma-Flutter-U06-U17-U25-A11.zip) · [Ảnh tổng hợp](../Readora_firmware/app/build/books-device-review/Readora-comparison.png). A10/A11 được đối chiếu theo danh sách, ô thuộc tính và nút hành động. U25/U26 dùng pill trạng thái và khối cài đặt theo bố cục gốc.

## Lượt đồng bộ sách và sổ tay · 20/11/2026

Đối chiếu U06 `50:762`, U08 `51:932` và A01 `90:21` từ [Readora Mockup](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup). Đã dùng phần nhập hiện có của U06 và cách trình bày ngày ở U08 cho ngày đọc. A01 dùng tổng sách hồ sơ theo §8 dữ liệu mẫu và đổi nhãn để khớp nguồn số liệu. Ảnh widget dùng fixture kiểm thử, gồm ảnh khi cuộn đến phần ngày U06.

[Bộ ảnh đối chiếu](../Readora_firmware/app/build/library-consistency/Readora-Figma-Flutter-U06-U08-A01.zip)

## T14, IoT, đăng nhập Google và demo

Đối chiếu trực tiếp C03 (87:90), U06 (50:762), U14 (66:120), U26 (80:269), A10 (91:629), A11 (91:816) và U28 (83:104) trong Readora Mockup. C03 giữ bố cục đăng nhập và dùng nhận diện Google chính thức cho nút Google. T14 dùng form hiện có, bổ sung phản hồi lưu trên máy và trạng thái trên mục đang chờ. U26/A10/A11 dùng khối trạng thái hiện có cho kết nối lại và firmware từ thiết bị. Seed là thao tác trong menu debug mở qua U28.

[Bộ ảnh Figma và Flutter 360 × 800](../Readora_firmware/app/build/five-deliverables/Readora-Figma-Flutter-Five-Deliverables.zip)

## Rà nghiệm thu sau 5 nhóm · 20/11/2026

Đã kiểm kê 49 mã màn trên 9 trang chức năng và đọc lại các frame gốc C01 `86:21`, U01 người dùng mới `48:726`, U06 `50:762`, U10 offline `53:458`, U14 `66:120`, U18 rỗng `70:299`, U26 `80:269`, A01 `90:21` và A06 `91:262`. Các chỉnh sửa C01, U01 rỗng, A01 và A06 theo [spec màn hình](spec/06-screens.md#rà-giao-diện-tích-hợp--20112026). A01 dùng dữ liệu fixture, U01 và A06 có ảnh từ Android Emulator. Giờ, tên tài khoản và số liệu động trên máy ảo theo dữ liệu QA.

[Bộ ảnh gốc Figma, trước/sau và kiểm thử Android 360 × 800](../Readora_firmware/app/build/total-qa/Readora-QA-Figma-Android.zip)

## Đăng nhập quản trị C07 · 20/11/2026

C07 nằm trong khung bao của trang **C · Auth** và dùng lại các instance ô nhập, nút và thanh trạng thái hiện có. Chú thích ngoài màn mô tả nhánh C06 và A01 theo quyền trên hồ sơ.

| Màn | Node |
| --- | --- |
| C03 · Đăng nhập và biến thể sai thông tin | `87:90`, `87:136` |
| C07 · Đăng nhập quản trị | `136:204` |
| C07 · Đang xác thực | `136:228` |
| C07 · Sai thông tin | `136:252` |
| C07 · Chưa có quyền | `136:276` |
| C06 · Tài khoản bị khoá | `87:288` |

[Trang C · Auth](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=6-3) · [Ảnh đối chiếu Figma và Android](../Readora_firmware/app/build/admin-auth-review/Readora-C03-C07-Figma-Android.png)

Ảnh đối chiếu dùng khung Figma và viewport Android 360 × 800. C03 trên Android có logo Google theo AUTH-02. Thanh hệ thống và dữ liệu nhập là giá trị thực của máy ảo. Trạng thái đang xác thực được kiểm tra bằng widget test.
