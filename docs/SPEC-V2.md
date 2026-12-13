# Readora v2 — Đặc tả nghiệm thu

**Nghiệm thu:** 14/12/2026 · **Tài liệu:** Tổng kết phạm vi và phân công Readora V2

V2 bổ sung đọc và nghe ebook trong app, quản lý giờ sử dụng góc học tập cho gia đình, và chia sẻ nội dung trong cộng đồng đọc sách. Tài liệu này cập nhật phạm vi v1 về ebook, đọc thành tiếng, quyền phụ huynh và chia sẻ. Nền tảng vẫn là Android minSdk 26, Flutter, Firebase Auth + Firestore và gateway IoT hiện có. [Spec v1](SPEC.md) · [Hợp đồng module](spec/09-module-contracts.md) · [Triển khai IoT](spec/12-release.md)

## 1. Phạm vi bản nghiệm thu

| Nhóm | Cần có trên APK nghiệm thu | Mở rộng sau khi luồng chính ổn định |
| --- | --- | --- |
| Ebook | Nhập PDF/EPUB từ máy. Đọc, lưu vị trí, nghe bằng giọng máy từ vị trí hiện tại đối với nội dung trích được chữ. | Xuất cả cuốn thành tệp âm thanh, OCR PDF scan, đồng bộ tệp giữa các máy. |
| Góc học tập | Một góc gán cho một tài khoản con. Hai bên xem lịch sử ngày và tổng hợp tháng/quý. Nhắc theo lịch đã đồng bộ về máy con. | Điểm danh theo tài khoản tại góc dùng chung, push khi lịch thay đổi, gửi lời nhắc tức thời. |
| Cộng đồng | Hồ sơ cộng đồng, theo dõi, bài sách/trích đoạn/cảm nghĩ, quyền xem, cảm xúc, bình luận, chuyển tiếp liên kết, thêm sách riêng. Tạo ảnh Story và bàn giao sang Instagram khi tích hợp đã được xác minh. | Hộp thư, đăng lại bài, bảng tin đề xuất, chia sẻ tệp sách. |

## 2. Ebook · EBOOK

**Luồng chính.** Thư viện → Thêm sách → Nhập ebook → chọn PDF/EPUB → xác nhận thông tin → mở chi tiết sách. Một mục ebook có hai thao tác **Đọc** và **Nghe**. PDF giữ bố cục trang. EPUB văn bản có mục lục và điều chỉnh cỡ chữ. Trình đọc cho phép **Nghe từ đây**. Trình nghe có phát/tạm dừng, tốc độ, chuyển đoạn và **Quay lại trang đang nghe**.

**Dữ liệu và tích hợp.** Tệp nằm trong vùng riêng của app theo tài khoản. `BookFormat.ebook` đã có trong v1. Lưu vị trí PDF theo trang và vị trí đoạn khi xác định được, EPUB theo vị trí nội dung ổn định qua đổi cỡ chữ. Tệp thiếu trên máy khác mở trạng thái **Gắn lại tệp**. Khi gắn tệp khác nội dung, yêu cầu xác nhận trước khi đặt lại vị trí. Luồng phiên dùng `SessionsRepository` và quy tắc một phiên hoạt động. Khi chuyển Đọc ↔ Nghe, hoàn tất hoặc xử lý phiên cũ trước khi mở phiên mới. Lịch sử góc học và phiên nghe ebook dùng hai luồng riêng.

| ID | Tiêu chí nghiệm thu |
| --- | --- |
| EBOOK-01 | Nhập và mở được một PDF có chữ, một PDF scan và một EPUB văn bản. Tệp hỏng, bị khóa hoặc định dạng ngoài phạm vi hiện lỗi có thể xử lý. Hủy chọn tệp không tạo mục sách. |
| EBOOK-02 | Đóng rồi mở lại app khôi phục trang PDF hoặc vị trí EPUB. Đổi cỡ chữ EPUB giữ đoạn đang đọc. Mất tệp vẫn mở được chi tiết sách và có hành động gắn lại. |
| EBOOK-03 | Nghe được PDF có lớp chữ và EPUB tiếng Việt mẫu. Tạm dừng, tiếp tục và quay về vị trí tương ứng hoạt động. Trang scan hiển thị **“Tệp này chưa có văn bản để đọc thành tiếng”** khi không có văn bản đọc được. Máy thiếu giọng phù hợp hiện hướng dẫn cài giọng. |
| EBOOK-04 | Chuyển giữa ebook, chế độ nghe và sách nói v1 vẫn chỉ có một phiên hoạt động. Tổng thời lượng tách đọc/nghe theo quy tắc hiện có. |

**Thử kỹ thuật trước khi chọn thư viện.** Kiểm tra PDF tiếng Việt, thứ tự đọc PDF nhiều cột và EPUB tiếng Việt trên máy Android thuộc dải hỗ trợ. `PdfRenderer.Page.getTextContents()` có từ API 35, nên PDF có chữ cần giải pháp tương thích API 26 trước khi chốt. Readium là ứng viên cho EPUB. Giọng hệ thống phụ thuộc giọng đã cài trên máy. Ưu tiên phát theo đoạn và giữ vị trí tại đoạn đang nghe. [Android PdfRenderer](https://developer.android.com/reference/kotlin/android/graphics/pdf/PdfRenderer.Page) · [Readium Kotlin](https://readium.org/kotlin-toolkit/latest/) · [Android TextToSpeech](https://developer.android.com/reference/android/speech/tts/TextToSpeech)

## 3. Góc học tập và gia đình · FAMILY

**Quyền phụ huynh.** Tài khoản phụ huynh vẫn dùng thư viện của mình. Quyền quản lý phát sinh từ liên kết đang hiệu lực giữa hai tài khoản. Phụ huynh tạo lời mời một lần có hạn dùng, con đăng nhập và xác nhận. Mỗi con có một phụ huynh quản lý trong phạm vi nghiệm thu. Mỗi bên có thể ngắt liên kết. Sau đó, máy chủ ngừng trả báo cáo của con cho phụ huynh, và máy con loại lịch của liên kết khi đồng bộ lại. Thư viện, sổ tay, phiên đọc/nghe và thông tin đăng nhập nằm ngoài quyền phụ huynh. Admin giữ phạm vi quyền riêng theo v1.

**Mã liên kết.** Phụ huynh dùng mã tài khoản của con để tạo mã mời. Con dùng mã mời 20 ký tự để xác nhận. Hệ thống ghi liên kết và dấu đã dùng trong cùng giao dịch. App có thông báo riêng cho mã sai định dạng, mã không tìm thấy, hết hạn, đã dùng, tự liên kết, tài khoản đã liên kết, mất kết nối và thiếu quyền.

**Xóa tài khoản.** App kiểm tra liên kết của chính tài khoản trên máy chủ và giải thích hạn chế đối với tài khoản con đang được quản lý. Bản hiện tại chưa có luồng xóa Firebase Auth hoặc dọn dữ liệu. Quyền ngắt liên kết hiện hành được giữ theo mục Quyền phụ huynh. Firestore Rules kiểm soát hồ sơ và quan hệ gia đình, còn dịch vụ Firebase Auth xử lý xóa danh tính riêng.

**Câu hỏi cần thống nhất.** Ai được duyệt yêu cầu xóa tài khoản con, cần xác minh sự đồng ý ra sao và xử lý dữ liệu cùng các liên kết khi xóa thế nào? Cần chốt cách áp quyền ở Firebase Auth trước khi triển khai xóa có điều kiện.

**Đo thời gian.** Tài khoản con liên kết một góc được gán riêng. ESP32 báo chuyển trạng thái hiện diện và gửi tín hiệu định kỳ. Gateway lưu lịch sử bền theo thiết bị và lần gán, xử lý bản tin trùng, đóng lượt tại mốc cuối có dữ liệu khi mất tín hiệu và đánh dấu khoảng thiếu dữ liệu. Khi đổi người dùng, lượt mới thuộc lần gán mới. Báo cáo gọi chỉ số **Thời gian tại góc học**, có số lượt và giờ bắt đầu/kết thúc. Tính theo múi giờ cấu hình cho góc học, mặc định `Asia/Ho_Chi_Minh`. Khi một lượt qua nửa đêm, chia thời lượng theo phần giao với từng ngày và tính lượt vào ngày bắt đầu. Báo cáo có trạng thái **Đang có mặt**, **Chưa có lượt** và **Thiếu dữ liệu**.

**Lịch nhắc.** Phụ huynh đặt giờ, ngày lặp và nội dung cho con. Con xem lịch được giao và tự quản lý lịch cá nhân. Bản ghi lịch có phiên bản. Máy con chỉ báo **Đã đồng bộ** sau khi cập nhật lịch Android tương ứng với phiên bản và có quyền thông báo. Phụ huynh thấy **Chờ máy con đồng bộ** khi chưa nhận xác nhận. Nếu thiếu quyền báo đúng giờ, giao diện nói rõ lịch có thể nhắc trễ. Máy con đồng bộ khi mở app hoặc kết nối lại trong lúc app đang hoạt động. Lịch đã đặt có thể nhắc khi app đóng theo quyền và cơ chế báo thức Android. [Lịch báo Android](https://developer.android.com/develop/background-work/services/alarms)

| ID | Tiêu chí nghiệm thu |
| --- | --- |
| FAMILY-01 | Tạo, xác nhận và ngắt liên kết bằng hai tài khoản. Người ngoài, lời mời hết hạn và lời mời đã dùng bị từ chối. Phụ huynh chỉ xem báo cáo của con có liên kết đang hiệu lực. |
| FAMILY-02 | Đóng app trên máy con, tạo hai lượt trên bo thật, rồi xem hai khoảng giờ, số lượt và tổng thời lượng trên cả hai tài khoản. Kiểm tra dữ liệu lặp, mất kết nối và lượt qua nửa đêm. |
| FAMILY-03 | Đặt lịch lặp lúc 09:00. Phân biệt đúng chờ đồng bộ, đã đồng bộ và thiếu quyền. Sau khi máy con nhận lịch, thông báo xuất hiện theo điều kiện báo thức của máy. |
| FAMILY-04 | Con sửa được lịch cá nhân. Yêu cầu sửa/xóa lịch được giao bằng tài khoản con bị từ chối tại tầng dữ liệu. Xóa một lịch từ máy phụ huynh sẽ hủy báo thức cũ trên máy con sau khi đồng bộ. |

## 4. Cộng đồng và chia sẻ · SOCIAL

**Hồ sơ và bài viết.** Hồ sơ cộng đồng chứa tên hiển thị, tên người dùng và giới thiệu ngắn. Người dùng tìm hồ sơ theo tên người dùng, theo dõi hoặc bỏ theo dõi. Màn Cộng đồng hiển thị bài công khai. Trang cá nhân hiển thị các bài mà người xem có quyền đọc. Từ sách hoặc sổ tay, người dùng chọn **Đăng lên Readora** rồi xem trước nội dung và chọn **Công khai trong Readora** hoặc **Chỉ người theo dõi**. Công khai áp dụng cho tài khoản Readora đã đăng nhập. Bài giữ một bản sao của phần đã chọn. Nếu sửa mục riêng, tác giả sửa bài riêng khi muốn cập nhật nội dung đã đăng.

**Tương tác và thêm sách.** Người đọc bài có thể thả một cảm xúc, bình luận một cấp hoặc chia sẻ liên kết đến bài gốc. Liên kết được kiểm tra quyền khi người nhận mở. Người đọc có thể **Thêm vào thư viện** từ thẻ sách. App sao chép metadata được phép chia sẻ, kiểm tra trùng ISBN hoặc nguồn đã lưu, rồi tạo tiến độ riêng từ đầu. Nếu muốn đọc ebook, người nhận tự nhập tệp của mình. Tác giả có thể đổi đối tượng xem hoặc gỡ bài. Khi gỡ, luồng bài gốc và tương tác trở nên không truy cập được, còn mục sách đã thêm thuộc thư viện của người nhận.

**Instagram Story.** Từ sách, trích đoạn hoặc cảm nghĩ, người dùng chọn **Tạo Story**. Mẫu bìa ưu tiên bìa, tên sách và tác giả. Mẫu chữ ưu tiên đoạn trích hoặc cảm nghĩ, kèm thông tin nguồn. Cả hai dùng thương hiệu Readora, khung dọc 9:16 và chừa vùng giao diện Instagram ở đầu/cuối. Nội dung dài mở bước chọn đoạn hiển thị. App xuất ảnh trên máy, cho **Lưu ảnh** hoặc chuyển ảnh sang màn soạn Story để người dùng tự đăng. Tích hợp trực tiếp cần Meta App ID và kiểm thử Android với Instagram thật. [Meta Sharing to Stories](https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories)

| ID | Tiêu chí nghiệm thu |
| --- | --- |
| SOCIAL-01 | Tài khoản B theo dõi A và xem được bài giới hạn của A. Tài khoản C chưa theo dõi không lấy được bài hoặc bình luận bằng truy vấn, mã bài hay liên kết trực tiếp. Khi B bỏ theo dõi hoặc A đổi quyền xem, hệ thống áp quyền mới. |
| SOCIAL-02 | Tạo được bài sách, trích đoạn và cảm nghĩ, mỗi bài có xem trước và chọn quyền. Người được xem có thể thả/bỏ cảm xúc, bình luận và mở bài qua liên kết. Trạng thái bài đã gỡ hoặc hết quyền có thông báo riêng. |
| SOCIAL-03 | B thêm sách A chia sẻ và giữ nguyên màn hình Bài viết. Nút tạm khóa khi đang lưu, sau đó hiển thị **Đã thêm vào thư viện** và thông báo **Đã thêm sách vào thư viện**. Nếu lưu lỗi, hiển thị thông báo và cho thử lại. Sách có sẵn được nhận biết theo ISBN hoặc nguồn chia sẻ. B tự mở **Thư viện → Muốn đọc** để kiểm tra sách mới chỉ có một mục. Tiến độ, trạng thái và ghi chú của B độc lập với A. Quyền đọc dữ liệu riêng của A vẫn bị chặn. |
| SOCIAL-04 | Xuất được hai kiểu Story 9:16 với chữ tiếng Việt và phần chữ dài đã được lựa chọn. Thử **Mở Instagram** khi có tích hợp và thử **Lưu ảnh** khi thiết bị chưa cài Instagram hoặc tích hợp chưa sẵn sàng. |

**BUG-01 và BUG-02 · Thêm sách từ Bài viết.** Bản trước lưu sách rồi mở chi tiết sách trong tab Thư viện. Báo cáo QA ghi nhận vùng nội dung đen trong lúc chuyển và người đọc mất ngữ cảnh. Luồng SOCIAL-03 xác nhận ngay trên Bài viết. Khi tự mở Thư viện, người đọc tìm sách mới trong mục Muốn đọc.

## 5. Ranh giới dữ liệu và triển khai

| Nơi lưu | Dữ liệu và quyền |
| --- | --- |
| Android | Tệp ebook, vị trí mở cục bộ, bộ đệm giọng đọc, ảnh Story và lịch báo thức theo tài khoản. |
| Firestore riêng | Sách, entries, phiên và check-in v1. Liên kết gia đình, lịch nhắc và phiên bản đồng bộ có quyền theo quan hệ. Hồ sơ riêng giữ email và vai trò hệ thống. |
| Firestore cộng đồng | Hồ sơ cộng đồng, quan hệ theo dõi, bản chụp nội dung bài, bình luận và cảm xúc. Rules kiểm tra quyền của bài cha khi truy cập tương tác. Dùng truy vấn công khai có bộ lọc quyền và truy vấn theo tác giả cho bài giới hạn. |
| Gateway IoT | Nhật ký hiện diện và các khoảng sử dụng theo lần gán thiết bị. API kiểm tra Firebase ID token, trạng thái tài khoản và liên kết hiện hành trước khi trả dữ liệu. Gateway xử lý ghi nhật ký từ bo qua MQTT TLS. |

Tên collection, schema chi tiết và chữ ký Dart sẽ được chốt khi chuyển sang triển khai. Mọi đổi trường Firestore đi cùng model, Rules, indexes và tài liệu dữ liệu. Kiểm thử Rules dùng Emulator với tài khoản chủ, phụ huynh, người theo dõi, người ngoài và Admin. Truy vấn danh sách phải phù hợp với quyền ngay tại server. Tài khoản con dùng cho luồng gia đình chưa có hồ sơ công khai tự động. [Firestore Security Rules và truy vấn](https://firebase.google.com/docs/firestore/security/rules-query) · [Đặc tả dữ liệu v1](spec/03-data-model.md)

## 6. Bàn giao Figma và demo

| Trang bổ sung trong file Figma | Frame và trạng thái cần giao |
| --- | --- |
| [V2 · Ebook](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=146-18) | Bắt đầu ở `E01`. Chọn tệp, chi tiết ebook, PDF/EPUB reader, trình nghe, thiếu giọng, PDF scan và gắn lại tệp. |
| [V2 · Góc học tập](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=147-18) | Bắt đầu ở `F01` phía phụ huynh hoặc `F04` phía con. Liên kết, báo cáo ngày/tháng/quý, chi tiết lượt, mất tín hiệu và lịch nhắc. |
| [V2 · Cộng đồng](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=148-18) | Bắt đầu ở `S00` từ Trang chủ, `S05` khi chia sẻ hoặc `S03` khi theo dõi. Bài viết, nội dung đã chọn, quyền xem, bình luận và thêm sách. |
| [V2 · Instagram Story](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup?node-id=149-18) | Bắt đầu ở `I01` cho bìa, `I02` cho trích đoạn hoặc `I02N` cho cảm nghĩ. Chọn đoạn, mở Instagram, lưu ảnh và thông báo khi không mở được Instagram. |

Dùng component, token và tiếng Việt của Readora. Nối prototype theo ba kịch bản nghiệm thu và gắn ID yêu cầu lên frame để Huy tra cứu. Dùng cùng dữ liệu mẫu giữa bản Figma và APK khi trình bày. [Design system](mockup/MOCKUP-SPEC.md) · [File Readora Mockup](https://www.figma.com/design/n7yvB3b9aKqX64p5fFQVZN/Readora---Mockup)

1. **Ebook:** nhập EPUB tiếng Việt, đọc một đoạn, bấm **Nghe từ đây**, quay lại vị trí tương ứng. Mở PDF mẫu có chữ rồi thử PDF scan để thấy trạng thái giới hạn.
2. **Góc học:** liên kết hai tài khoản, xác nhận hai lượt đã ghi khi app con đóng, đặt lịch lặp và xem cả hai phía sau khi đồng bộ. Dùng hai lượt đã ghi trên bo thật để minh họa báo cáo tháng/quý.
3. **Cộng đồng:** A chia sẻ sách cho người theo dõi, B xem và thêm vào thư viện của mình, C bị từ chối. A tạo thẻ trích đoạn và mở Instagram hoặc lưu ảnh theo trạng thái tích hợp đã kiểm chứng.

## 7. Phân công báo cáo và bàn giao V2

| Thành viên | Phần phụ trách | Phạm vi bàn giao |
| --- | --- | --- |
| **Lộc** | **Ebook** · EBOOK-01 đến EBOOK-04 | Nhập PDF và EPUB, đọc và khôi phục vị trí, gắn lại tệp, đọc thành tiếng khi tệp có văn bản, đồng bộ phiên khi chuyển giữa đọc và nghe. |
| **Huy** | **Góc học tập và Gia đình** · FAMILY-01 đến FAMILY-04 | Liên kết tài khoản phụ huynh và con, gán ESP32 cho góc học, xem báo cáo ngày/tháng/quý và chi tiết lượt, tạo và theo dõi việc đồng bộ lịch nhắc. |
| **Quân** | **Cộng đồng và tương tác bài viết** · SOCIAL-01 và SOCIAL-02 | Bảng tin, hồ sơ và tìm người dùng, theo dõi, đăng sách/trích đoạn/cảm nghĩ, chọn đối tượng xem, cảm xúc, bình luận và mở bài qua liên kết. |
| **Nhi** | **Thêm sách từ Cộng đồng và tạo Story** · SOCIAL-03 và SOCIAL-04 | Lưu sách được chia sẻ vào thư viện riêng, nhận biết sách trùng, tạo ảnh Story từ bìa hoặc đoạn chữ, chọn đoạn và lưu ảnh 9:16. Bàn giao ảnh sang Instagram theo điều kiện tích hợp ở mục 4. |

Quân và Nhi cùng bàn giao nhóm **Cộng đồng và chia sẻ**. Quân phụ trách luồng đăng, truy cập và tương tác với bài viết. Nhi phụ trách luồng đưa sách từ bài viết vào thư viện riêng và xuất ảnh Story. Phân công này áp dụng cho phần bổ sung V2, theo các mã yêu cầu ở mục 2 đến mục 4.
