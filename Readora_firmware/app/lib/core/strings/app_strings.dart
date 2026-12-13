abstract final class AppStrings {
  static const family = 'Gia đình';
  static const familyHomeDescription = 'Theo dõi góc học và lịch nhắc.';
  static const familyScheduleDescription =
      'Đặt giờ học và xem trạng thái đồng bộ.';
  static const familyCornerDescription =
      'Xem thời lượng và từng lượt trong ngày.';
  static const familyChildScheduleDescription =
      'Lịch phụ huynh và lịch cá nhân.';
  static const familyLinked = 'Đã liên kết';
  static const familyCorner = 'Góc học tập';
  static const familySignIn = 'Đăng nhập để sử dụng Góc học tập.';
  static const familyChildren = 'Tài khoản đã liên kết';
  static const familyNone = 'Chưa có tài khoản liên kết.';
  static const familyChild = 'Tài khoản con';
  static const familyParent = 'Phụ huynh';
  static const familyInvite = 'Mời liên kết tài khoản';
  static const familyAccept = 'Xác nhận liên kết';
  static const familyChildId = 'Mã tài khoản con';
  static const familyCopyId = 'Sao chép mã tài khoản của tôi';
  static const familyCopyInvite = 'Sao chép mã mời';
  static const familyCopied = 'Đã sao chép';
  static const familyInviteCode = 'Mã mời';
  static const familyInviteTitle = 'Mã mời của bạn';
  static const familyInviteValidity = 'Mã dùng một lần và hết hạn sau một giờ.';
  static const familyContinueOnChild = 'Tiếp tục trên máy con';
  static const familyReminderSyncHint =
      'Trạng thái phản ánh lịch Android trên máy con.';
  static const familyInviteHint =
      'Mã mời dùng một lần và có hiệu lực trong một giờ.';
  static const familyInvalidInvite =
      'Mã mời sai, đã hết hạn hoặc đã được dùng.';
  static const familyInviteUnknown = 'Không tìm thấy mã mời này.';
  static const familyInviteFormat =
      'Hãy nhập mã mời 20 ký tự do phụ huynh gửi.';
  static const familyAccountCodeInvalid = 'Mã tài khoản con không hợp lệ.';
  static const familyInviteExpired = 'Mã mời đã hết hạn. Hãy xin mã mới.';
  static const familyInviteUsed = 'Mã mời này đã được dùng.';
  static const familyInviteSelf = 'Bạn không thể liên kết với chính mình.';
  static const familyAlreadyLinked = 'Tài khoản con đã có phụ huynh liên kết.';
  static const familyInvitePermission =
      'Tài khoản hiện tại không có quyền thực hiện lời mời này. Hãy kiểm tra đúng tài khoản.';
  static const familyInviteNetwork =
      'Chưa kết nối được với máy chủ gia đình. Hãy thử lại.';
  static const familyInviteFailed = 'Chưa xử lý được lời mời. Hãy thử lại.';
  static const familyAccountCodeHelp =
      'Dán mã từ nút “Sao chép mã tài khoản của tôi” trên máy con.';
  static const familyInviteCodeHelp =
      'Dán mã từ nút “Sao chép mã mời” trên máy phụ huynh.';
  static const familyDeleteAccount = 'Xóa tài khoản';
  static const familyManagedDeletionDenied =
      'Tài khoản đang được phụ huynh quản lý nên không thể tự xóa trong Readora.';
  static const familyDeletionUnavailable =
      'Readora chưa hỗ trợ xóa tài khoản trong ứng dụng.';
  static const familyUnlink = 'Ngắt liên kết';
  static const familyUnlinkConfirm = 'Bạn muốn ngắt liên kết gia đình này?';
  static const familyAssign = 'Gán góc học tập';
  static const familyChooseDevice = 'Chọn thiết bị';
  static const familyTimeZone = 'Múi giờ góc học';
  static const familyNoCorner =
      'Chưa gán góc học. Hãy liên kết thiết bị và chọn một góc học.';
  static const familyGatewayError =
      'Chưa tải được báo cáo từ máy chủ góc học. Hãy thử lại.';
  static const familySyncUnavailable =
      'Chưa xác nhận được dữ liệu gia đình với máy chủ. Hãy thử lại.';
  static const familySyncLoading = 'Đang đồng bộ dữ liệu gia đình…';
  static const familyReportLoading = 'Đang tải báo cáo góc học…';
  static const familyShowReport = 'Xem góc học';
  static const familyStudyTime = 'Thời gian tại góc học';
  static const familyDay = 'Ngày';
  static const familyMonth = 'Tháng';
  static const familyQuarter = 'Quý';
  static const familyPresent = 'Đang có mặt';
  static const familyNoVisits = 'Chưa có lượt';
  static const familyMissingData = 'Thiếu dữ liệu';
  static const familyVisit = 'Lượt tại góc học';
  static const familyReportVisits = 'Các lượt hiện diện';
  static const familyVisitsStarted = 'Bắt đầu trong kỳ';
  static const familyVisitsStartedToday = 'Bắt đầu trong ngày';
  static String familyDayHeading(int day, int month, {required bool today}) {
    final date =
        '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}';
    return today ? 'Hôm nay · $date' : date;
  }

  static const familyReportAway = 'Vắng';
  static const familyPreviousDay = 'Ngày trước';
  static const familyTodayVisits = 'Xem các lượt hôm nay';
  static const familyCurrentMonth = 'Xem tháng hiện tại';
  static const familyIntervalDetails = 'Chi tiết lượt';
  static const familyIntervalRecorded = 'Hiện diện đã ghi nhận';
  static const familyIntervalStart = 'Bắt đầu';
  static const familyIntervalEnd = 'Kết thúc';
  static const familyBackToReport = 'Quay lại báo cáo';
  static const familyReportByWeek = 'Thời gian theo tuần';
  static const familyReportByMonth = 'Thời gian theo tháng';
  static String familyWeekLabel(int week) => 'Tuần $week';
  static String familyMonthLabel(int month) => 'Tháng $month';
  static String familyMonthHeading(int month, int year) => 'Tháng $month/$year';
  static String familyQuarterHeading(int quarter, int year) =>
      'Quý $quarter · $year';
  static String familyChartHours(String value) => '$value h';
  static String familyVisitNumber(int number) => 'Lượt $number';
  static const familySchedule = 'Lịch nhắc';
  static const familyChildSchedule = 'Lịch nhắc của con';
  static const familyOwnSchedule = 'Lịch nhắc của tôi';
  static const familyEveryDay = 'Mỗi ngày';
  static const familyReminderTime = 'Giờ nhắc';
  static const familyRepeats = 'Lặp lại';
  static const familyWeekdays = 'Ngày trong tuần';
  static const familySaveSchedule = 'Lưu lịch';
  static const familyPersonalSchedule = 'Lịch cá nhân';
  static const familyAssignedSchedule = 'Lịch được giao';
  static const familyAddSchedule = 'Thêm lịch nhắc';
  static const familyEmptySchedule = 'Chưa có lịch nhắc.';
  static const familyReminderText = 'Nội dung nhắc';
  static const familyInvalidSchedule =
      'Nhập nội dung và chọn ít nhất một ngày nhắc.';
  static const familyPending = 'Chờ máy con đồng bộ';
  static const familySynced = 'Đã đồng bộ';
  static const familyNeedsNotification =
      'Cần quyền thông báo để lịch nhắc hoạt động.';
  static const familyInexact =
      'Chưa có quyền báo đúng giờ. Lịch có thể nhắc trễ.';
  static const familyAlarmSettings = 'Mở cài đặt quyền';
  static const familyDeleteSchedule = 'Xóa lịch';
  static const familyDays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static String familyVisits(int count) => '$count lượt';
  static String familyDuration(int seconds) {
    final minutes = seconds ~/ 60;
    return switch (minutes) {
      0 => '$seconds giây',
      < 60 when seconds % 60 == 0 => '$minutes phút',
      < 60 => '$minutes phút ${seconds % 60} giây',
      _ => '${minutes ~/ 60} giờ ${minutes % 60} phút',
    };
  }

  static String familyDate(int day, int month, int year) => '$day/$month/$year';
  static const community = 'Cộng đồng';
  static const communityHomeTitle = 'Cộng đồng đọc sách';
  static const communityHomeDescription =
      'Khám phá bài chia sẻ và tìm người đọc.';
  static const communityShareBook = 'Chia sẻ sách';
  static const communityShareQuote = 'Chia sẻ trích đoạn';
  static const communityShareReflection = 'Chia sẻ cảm nghĩ';
  static const communityBook = 'Sách';
  static const communityPostDescription =
      'Chọn người có thể xem bài trong cộng đồng.';
  static const storyCreateDescription = 'Tạo ảnh dọc để đăng lên Instagram.';
  static const communityMessage = 'Lời nhắn';
  static const communityAudience = 'Đối tượng xem';
  static const communityChooseAudience = 'Chọn đối tượng xem';
  static const communityAudienceQuestion = 'Ai có thể xem bài viết?';
  static const communityPublicDescription =
      'Mọi tài khoản đã đăng nhập có thể xem.';
  static const communityFollowersDescription =
      'Những người đang theo dõi bạn có thể xem.';
  static const communitySelectAudience = 'Chọn';
  static const communitySelectedAudience = 'Đã chọn';
  static const communityPreview = 'Xem trước';
  static const communityPreviewPublic = 'Xem trước công khai';
  static const storyQuoteMark = '“';
  static const storyNoExcerpt = 'Sách này chưa có đoạn chữ cho Story.';
  static const storyNoExcerptHint =
      'Bạn có thể nhập một trích đoạn hoặc cảm nghĩ để xem trước và xuất ảnh.';
  static const storyAddExcerpt = 'Thêm đoạn chữ';
  static const storyExcerptInput = 'Trích đoạn hoặc cảm nghĩ';
  static const communityPostPublic = 'Đăng công khai';
  static const communityPostFollowers = 'Đăng cho người theo dõi';
  static const communitySearch = 'Tìm tên hiển thị hoặc @tên người dùng';
  static const communityProfile = 'Hồ sơ cộng đồng';
  static const communityName = 'Tên hiển thị';
  static const communityHandle = 'Tên người dùng';
  static const communityBio = 'Giới thiệu ngắn';
  static const communityFollow = 'Theo dõi';
  static const communityUnfollow = 'Bỏ theo dõi';
  static const communityPost = 'Đăng lên Readora';
  static const communityPublic = 'Công khai trong Readora';
  static const communityFollowers = 'Chỉ người theo dõi';
  static const communityText = 'Nội dung chia sẻ';
  static const communityLike = 'Thích';
  static const communityUnlike = 'Đã thích';
  static const communityComment = 'Bình luận';
  static const communityPostTitle = 'Bài viết';
  static String communityComments(int count) => 'Bình luận · $count';
  static const communityShare = 'Chia sẻ';
  static const communityOpenLink = 'Mở liên kết bài viết';
  static const communityLink = 'Liên kết bài viết';
  static const communityAddBook = 'Thêm vào thư viện';
  static const communityBookSaving = 'Đang thêm vào thư viện…';
  static const communityBookInLibrary = 'Đã thêm vào thư viện';
  static const communityBookSaved = 'Đã thêm sách vào thư viện';
  static const communityBookAdded = 'Sách đã có trong thư viện';
  static const communityRemoved = 'Bài viết đã được gỡ hoặc không còn tồn tại.';
  static const communityDenied = 'Bạn chưa có quyền xem bài viết này.';
  static const communityEmpty = 'Chưa có bài viết.';
  static const communityNoProfiles = 'Không tìm thấy hồ sơ phù hợp.';
  static const communitySignIn = 'Đăng nhập để sử dụng Cộng đồng.';
  static const communityNeedProfile = 'Hãy tạo hồ sơ cộng đồng trước.';
  static const communityPublishDenied =
      'Tài khoản này chưa được phép đăng bài. Kiểm tra hồ sơ và thử lại.';
  static const communityInvalidProfile =
      'Nhập tên và tên người dùng từ 3–24 ký tự thường, số hoặc dấu gạch dưới.';
  static const communityInvalidPost =
      'Kiểm tra nội dung bài viết hoặc bình luận.';
  static const communityEdit = 'Sửa bài';
  static const communityRemove = 'Gỡ bài';
  static const communityRemoveConfirm = 'Bạn muốn gỡ bài viết này?';
  static const communityError = 'Thao tác chưa thành công. Vui lòng thử lại.';
  static const communityQuotes = 'Trích đoạn';
  static const communityReflection = 'Cảm nghĩ';
  static const storyCreate = 'Tạo Story';
  static const storyCover = 'Bìa';
  static const storyText = 'Đoạn chữ';
  static const storySourceBook = 'Từ thư viện riêng';
  static const storySourceText = 'Đoạn chữ đã chọn';
  static const storyChooseExcerpt = 'Chọn đoạn hiển thị';
  static const storyInstagram = 'Mở Instagram';
  static const storySave = 'Lưu ảnh';
  static const storySaved = 'Đã lưu ảnh';
  static const storySavedHint =
      'Mở Thư viện ảnh trên điện thoại để tìm ảnh Readora.';
  static const storySavedFile = 'Mở thư mục đã chọn để tìm ảnh Readora.';
  static const storyBack = 'Quay lại xem trước';
  static const storyInstagramUnavailable =
      'Không mở được Instagram. Bạn có thể lưu ảnh rồi đăng từ Instagram.';
  static const storySaveError = 'Chưa lưu được ảnh Story. Vui lòng thử lại.';
  static const storyBrand = 'Readora';
  static const ebookImport = 'Nhập ebook';
  static const bookSourceHeading = 'Chọn nguồn sách';
  static const bookAddAudio = 'Thêm sách nói';
  static const bookAddAudioHint = 'Khám phá LibriVox hoặc chọn tệp âm thanh.';
  static const bookScanSourceHint = 'Dùng mã vạch trên bìa sách giấy.';
  static const bookSearchSource = 'Tìm theo tên';
  static const bookSearchSourceHint = 'Tìm sách trong danh mục.';
  static const bookManualSource = 'Nhập tay';
  static const bookManualSourceHint = 'Tự nhập thông tin đầu sách.';
  static const ebookDetails = 'Chi tiết ebook';
  static const ebookFile = 'Tệp ebook';
  static const ebookDeviceFile = 'Tệp trên thiết bị';
  static const ebookDeviceFileHint =
      'Readora lưu tệp cho tài khoản trên điện thoại này.';
  static const ebookOnDevice = 'Có trên máy';
  static const ebookLastPosition = 'Vị trí đọc gần nhất';
  static String ebookProgress(int percent) => '$percent% đã đọc';
  static const ebookImportHint = 'Mở PDF hoặc EPUB có sẵn trên điện thoại.';
  static const ebookPick = 'Chọn tệp PDF hoặc EPUB';
  static const ebookConfirm = 'Xác nhận thông tin';
  static const ebookTitle = 'Tên sách';
  static const ebookAuthor = 'Tác giả';
  static const ebookRead = 'Đọc';
  static const ebookListen = 'Nghe';
  static const ebookListenTitle = 'Nghe ebook';
  static const ebookListenHere = 'Nghe từ đây';
  static const ebookReadHere = 'Quay lại trang đang nghe';
  static const ebookMissing = 'Tệp ebook chưa có trên thiết bị này.';
  static const ebookRelink = 'Gắn lại tệp';
  static const ebookReplace =
      'Tệp đã chọn có nội dung khác. Đặt lại vị trí đọc?';
  static const ebookFileError =
      'Không mở được tệp. Hãy chọn một PDF hoặc EPUB hợp lệ và không bị khóa.';
  static const ebookUnavailable = 'Không mở được ebook. Vui lòng thử lại.';
  static const ebookNoText = 'Tệp này chưa có văn bản để đọc thành tiếng';
  static const ebookNoVoice = 'Thiết bị chưa có giọng đọc tiếng Việt.';
  static const ebookInstallVoice = 'Cài giọng tiếng Việt';
  static const ebookSystemVoice = 'Giọng hệ thống · Tiếng Việt';
  static const ebookContents = 'Mục lục';
  static const ebookFont = 'Cỡ chữ';
  static const ebookPrevious = 'Đoạn trước';
  static const ebookNext = 'Đoạn sau';
  static const ebookPreviousPage = 'Trang trước';
  static const ebookNextPage = 'Trang sau';
  static const ebookPause = 'Tạm dừng';
  static const ebookResume = 'Tiếp tục';
  static const v2Cancel = 'Hủy';
  static const v2Confirm = 'Xác nhận';
  static const v2Save = 'Lưu';
  static String ebookPage(int page, int total) => 'Trang $page / $total';
  static String ebookChapter(int chapter) => 'Chương $chapter';
  static String ebookParagraph(int index, int total) => 'Đoạn $index / $total';
  static String ebookRate(double rate) => 'Tốc độ $rate×';
  static const bookMissing = 'Không tìm thấy sách.';
  static const bookLookupNotFound = 'Chưa tìm thấy sách theo ISBN này.';
  static const bookLookupRateLimited =
      'Nguồn tra cứu đang giới hạn lượt tìm. Bạn có thể thử lại hoặc nhập thông tin sách.';
  static const bookLookupUnavailable =
      'Chưa tra cứu được sách. Bạn có thể thử lại hoặc nhập thông tin sách.';
  static const bookLookupNetworkError =
      'Không thể kết nối nguồn tra cứu. Kiểm tra mạng rồi thử lại.';
  static const googleBooksForbidden =
      'Google Books từ chối yêu cầu. Kiểm tra quyền sử dụng Books API.';
  static const googleBooksApiKeySetup =
      'Để thử tìm sách, cấu hình GOOGLE_BOOKS_API_KEY trong env/dev.json rồi chạy hoặc build lại app.';
  static const bookLookupSearchHint = 'Tìm theo tên hoặc tác giả';
  static const bookEdit = 'Sửa thông tin sách';
  static const bookUpdatePage = 'Cập nhật trang';
  static const bookTotalHours = 'Tổng giờ đọc';
  static const bookPagesPerHour = 'Trang mỗi giờ';
  static const bookRemainingPages = 'Trang còn lại';
  static const bookListeningSessions = 'Phiên nghe';
  static const bookNoSessions = 'Chưa có phiên đọc.';
  static const bookAudioOptions = 'Thêm sách nói';
  static const bookLibrivoxDetail =
      'Sách nói miền công cộng, tiếng Anh, nghe trực tuyến miễn phí';
  static const bookLocalDetail =
      'mp3, m4a, m4b, aac, ogg, wav — file chỉ lưu trên máy này';
  static String bookPages(int page, int? total, int percent) =>
      total == null ? 'Trang $page' : 'Trang $page/$total · $percent%';
  static String bookAudioRemaining(int percent, int hours, int minutes) =>
      '$percent% · còn $hours giờ $minutes phút';
  static String bookAudioPosition(int chapter, String position, double speed) =>
      'Chương $chapter · $position · tốc độ $speed×';
  static String bookStarted(String start, String last) =>
      'Bắt đầu $start · lần đọc trước: $last';
  static String bookOpenSession(String time) => 'Mở phiên đọc · $time';
  static String bookHours(double hours) => '${hours.toStringAsFixed(1)} giờ';
  static String bookChapter(int index) => 'Chương ${index + 1}';
  static String bookYearCount(int count, int year, String title, int? pages) =>
      'cuốn đã đọc trong năm $year · $title${pages == null ? '' : ', $pages trang'}';

  static const duplicateBook = 'Sách này đã có trong thư viện.';
  static const nfcNext = 'Tiếp';
  static const nfcResumeWrite = 'Tiếp tục ghi bookmark';
  static const nfcResumeTap = 'Đặt lại thẻ đang ghi để hoàn tất kiểm tra.';
  static const nfcOptionalBook = 'Gán cho sách (không bắt buộc)';
  static const nfcBindLater = 'Để trống, gán sau';
  static const nfcBindLaterDetail = 'Chạm bookmark lần đầu để chọn sách';
  static const nfcShowAllPaper = 'Xem tất cả sách giấy';
  static const nfcTapBlank = 'Đặt thẻ NFC trắng vào mặt sau điện thoại';
  static const nfcWriting = 'Đang ghi bookmark…';
  static const nfcWritingDetail =
      'Giữ yên thẻ. App ghi xong sẽ đọc lại để kiểm tra.';
  static const nfcWriteErrorTitle = 'Chưa ghi xong';
  static const nfcIncompleteWrite =
      'Giữ thẻ yên sau điện thoại đến khi máy rung, rồi thử lại.';
  static const nfcWriteTimeout =
      'Chưa nhận được thẻ NFC. Đặt thẻ sát mặt sau điện thoại rồi thử lại.';
  static const nfcWriteUnavailable =
      'Không mở được NFC. Hãy bật NFC trên điện thoại tương thích rồi thử lại.';
  static const nfcWriteOccupied = 'Thẻ đã có dữ liệu. Hãy dùng thẻ NFC trắng.';
  static const nfcWriteUnsupported =
      'Thẻ chưa hỗ trợ định dạng NDEF. Hãy thử với thẻ NTAG213 đã được định dạng.';
  static const nfcWriteLocked =
      'Thẻ bị khoá ghi hoặc hết dung lượng. Hãy đổi thẻ.';
  static const nfcRetrySave =
      'Chưa hoàn tất đăng ký bookmark. Hãy kiểm tra mạng rồi thử lại.';
  static const nfcWriteAnother = 'Ghi thêm bookmark';
  static String nfcSuggestedName(int number) => 'Bookmark $number';
  static String nfcFreePaper(String status) => '$status · chưa có bookmark';
  static String nfcWritten(String? book) => book == null
      ? 'Đã tạo bookmark. Bạn có thể gán sách sau.'
      : 'Đã tạo bookmark cho $book';
  static String nfcTapDetail(String label, String? book) => book == null
      ? 'Giữ yên đến khi máy rung. Thẻ sẽ thành $label.'
      : 'Giữ yên đến khi máy rung. Thẻ sẽ thành $label cho $book.';
  static const nfcOwnedTitle = 'Bookmark của tôi';
  static const nfcOwnedEmpty = 'Bạn chưa có bookmark nào.';
  static const nfcListFailed = 'Chưa tải được danh sách bookmark.';
  static const nfcWriteNew = 'Ghi bookmark mới';
  static const nfcOrderIntro =
      'Readora ghi sẵn sách vào bookmark rồi gửi tới bạn. Nhận hàng, chạm là đọc ngay.';
  static const nfcOrderChoosePaper = 'Chọn sách giấy';
  static const nfcOrderAssignedHidden = 'Sách đã có bookmark không hiện ở đây.';
  static const nfcOrderNoEligible =
      'Thư viện chưa có sách giấy chưa gán bookmark.';
  static const nfcExtraBlank = 'Bookmark trống thêm';
  static const nfcExtraBlankHint = 'Chọn sách sau, khi chạm lần đầu';
  static const nfcAddBlank = 'Thêm bookmark trống';
  static const nfcRemoveBlank = 'Bớt bookmark trống';
  static const nfcOrderContactName = 'Họ tên';
  static const nfcOrderContactPhone = 'Số điện thoại';
  static const nfcOrderAddress = 'Địa chỉ';
  static const nfcOrderOptionalNote = 'Ghi chú (không bắt buộc)';
  static const nfcOrderNoPayment =
      'Không thanh toán trong app. Readora sẽ liên hệ để xác nhận đơn và phí giao hàng.';
  static const nfcSendOrder = 'Gửi yêu cầu';
  static const nfcOrderSubmitted = 'Đã gửi yêu cầu đặt bookmark.';
  static const nfcOrderNothingSelected =
      'Chọn sách giấy hoặc thêm ít nhất một bookmark trống.';
  static const nfcOrderNameError = 'Nhập họ tên người nhận, tối đa 50 ký tự.';
  static const nfcOrderPhoneError = 'Nhập số điện thoại từ 9 đến 15 chữ số.';
  static const nfcOrderAddressError =
      'Nhập địa chỉ nhận hàng, tối đa 250 ký tự.';
  static const nfcOrderNoteError = 'Ghi chú tối đa 500 ký tự.';
  static const nfcOrderSendError = 'Chưa gửi được yêu cầu. Hãy thử lại.';
  static const nfcOrderBooksChanged =
      'Sách đã thay đổi hoặc đã được gán bookmark. Hãy kiểm tra lại danh sách.';
  static String nfcOrderSelectionInvalid(int maxBooks) =>
      'Chọn tối đa $maxBooks sách giấy trong một đơn.';
  static String nfcOrderTotal(int total, int books, int blank) =>
      'Tổng $total bookmark: $books sách ghi sẵn, $blank trống';
  static const nfcAdminOrders = 'Đơn bookmark';
  static const nfcAdminRole = 'Quản trị';
  static const nfcAdminUsers = 'Người dùng';
  static const nfcAdminCatalog = 'Danh mục';
  static const nfcAdminDevices = 'Thiết bị';
  static const nfcAdminStock = 'Kho bookmark';
  static const nfcStockWritten = 'Đã ghi';
  static const nfcStockClaimed = 'Đã có chủ';
  static const nfcStockUnclaimed = 'Chưa có chủ';
  static const nfcStockBatch = 'Ghi hàng loạt';
  static const nfcStockWriteNext = 'Ghi thẻ tiếp theo';
  static const nfcStockList = 'Thẻ trong kho';
  static const nfcStockEmpty = 'Kho chưa có bookmark.';
  static String nfcStockBatchCount(int count) => 'Đã ghi $count thẻ';
  static String nfcStockRemaining(int count) => '$count thẻ khác đã có chủ';
  static String nfcStockReceived(String? name, String date) =>
      name == null ? 'Nhận $date' : '$name nhận $date';
  static String nfcStockRecorded(String date) => 'Ghi $date';
  static const nfcAdminWritten = '✓ Đã ghi';
  static const nfcAdminNotWritten = 'Chưa ghi';
  static const nfcAdminWriteTag = 'Ghi thẻ';
  static const nfcAdminWaiting = 'Đang chờ';
  static const nfcAdminWaitForTag =
      'Đang chờ chạm thẻ. Giữ thẻ trắng sau điện thoại.';
  static const nfcAdminCancelReason = 'Lý do hủy';
  static const nfcAdminFulfillError = 'Chưa lưu được thay đổi. Hãy thử lại.';
  static const nfcAdminOrderHistory = 'Lịch sử xử lý';
  static const nfcAdminMarkShipped = 'Đánh dấu đã gửi hàng';
  static const nfcAcceptOrder = 'Nhận xử lý';
  static const nfcOrderAlreadyTaken =
      'Đơn đã được nhận hoặc không còn chờ xử lý.';
  static String nfcAdminAll(int count) => 'Tất cả $count';
  static String nfcAdminWriteCount(int count) => 'Ghi thẻ cho $count bookmark';
  static String nfcAdminOrderReason(String code) => '$code · Lý do admin hủy';
  static String nfcAdminCancelledBy(bool byCustomer, String date) =>
      byCustomer ? 'Khách tự hủy $date' : 'Admin hủy $date';
  static const nfcOrderNew = 'Đặt bookmark cấu hình sẵn';
  static const nfcOrderNewDetail = 'Readora ghi sẵn sách và gửi tới bạn';
  static const nfcEmptyOrders = 'Bạn chưa có đơn bookmark nào.';
  static const nfcOrderUnavailable = 'Không tìm thấy đơn bookmark.';
  static const nfcCancelOrderUnavailable =
      'Đơn đã thay đổi hoặc không thể hủy lúc này.';
  static const nfcOrderListHint =
      'Đơn còn Chờ xử lý thì hủy được trong trang chi tiết.';
  static const nfcPendingOnly = 'Chỉ hủy được khi đơn còn Chờ xử lý.';
  static const nfcCancelOrder = 'Hủy đơn';
  static const nfcCancelOrderTitle = 'Hủy đơn bookmark?';
  static const nfcKeepOrder = 'Giữ đơn';
  static const nfcPending = 'Chờ xử lý';
  static const nfcOrderRequested = 'Gửi yêu cầu';
  static const nfcOrderDispatched = 'Đã gửi hàng';
  static const nfcOrderCompleted = 'Hoàn tất';
  static const nfcOrderCancelled = 'Đã hủy';
  static const nfcOrderCompletionHint = 'Khi bạn nhận được hàng';
  static const nfcOrderBooks = 'Sách trong đơn';
  static const nfcOrderRecipient = 'Người nhận';
  static const nfcBlankBookmark = 'Bookmark trống';
  static String nfcBlankCount(int count) => '$count bookmark trống';
  static String nfcWrittenCount(int count) => 'đã ghi $count bookmark';
  static String nfcOrderSent(String count, String date) =>
      '$count · gửi yêu cầu $date';
  static String nfcOrderBlankHint(String label) =>
      '$label · chọn sách khi chạm lần đầu';
  static String nfcOrderNote(String note) => 'Ghi chú: $note';
  static String nfcOrderedBookmark(String code, int item) =>
      'Bookmark ${code.replaceFirst("#", "")}-$item';
  static const nfcMyOrders = 'Đơn của tôi';
  static const nfcMyOrdersDetail = 'Theo dõi đơn cấu hình';
  static const nfcNoLinkedBook = 'Chưa gán sách';
  static const nfcUnboundShort = 'Chưa gán';
  static const nfcInUse = 'Đang dùng';
  static const nfcRevokedShort = 'Đã thu hồi';
  static const nfcOrderProcessing = 'Đang xử lý';
  static const nfcOrderShipped = 'Đang giao';
  static const nfcSelf = 'Tự ghi';
  static const nfcStock = 'Chính hãng';
  static const nfcOrder = 'Đặt dịch vụ';
  static const nfcChangeBook = 'Đổi sách';
  static const nfcRename = 'Đổi tên';
  static const nfcName = 'Tên bookmark';
  static const nfcInvalidLabel = 'Tên bookmark cần từ 1 đến 50 ký tự.';
  static const nfcCancel = 'Hủy';
  static const nfcRevoke = 'Thu hồi';
  static const nfcRevokeTitle = 'Thu hồi bookmark?';
  static String nfcRevokeDescription(String label) =>
      'Sau khi thu hồi $label, chạm thẻ sẽ không mở sách đã gán.';
  static const nfcRestore = 'Khôi phục bookmark';
  static const nfcRestored = 'Đã khôi phục bookmark. Bạn có thể gán sách.';
  static const nfcRestoreUnavailable = 'Bookmark này không thể khôi phục.';
  static const nfcRestorePermissionDenied =
      'Máy chủ từ chối khôi phục bookmark. Hãy liên hệ quản trị viên.';
  static const nfcRestoreNetwork =
      'Chưa kết nối được máy chủ. Kiểm tra mạng rồi thử khôi phục lại.';
  static const nfcRestoreFailed = 'Chưa khôi phục được bookmark. Hãy thử lại.';
  static String nfcManage(String label) => 'Quản lý $label';
  static String nfcSourceDate(String source, String date) => '$source · $date';
  static String nfcBookmarkCount(int count) => '$count bookmark';
  static const nfcBookmark = 'Bookmark';
  static const nfcBindTitle = 'Gán sách';
  static const nfcFindPaper = 'Tìm sách giấy trong thư viện';
  static const nfcNoPaper = 'Chưa có sách giấy trong thư viện.';
  static const nfcNoMatches = 'Không tìm thấy sách giấy phù hợp.';
  static const nfcSave = 'Lưu';
  static const nfcBindSaved = 'Đã gán sách cho bookmark.';
  static const nfcPaperOnly =
      'Chỉ có thể gán bookmark cho sách giấy trong thư viện.';
  static const nfcBindUnavailable = 'Bookmark hiện không thể gán sách.';
  static const nfcWriteFailed = 'Chưa lưu được bookmark. Hãy thử lại.';
  static const nfcClaimLost = 'Bookmark này vừa được tài khoản khác nhận.';
  static String nfcBindDelivery(String label) => 'Đang gán $label (đang giao)';
  static const nfcBindCurrent = 'Đang gán bookmark này';
  static String nfcBindReplaces(String? label) => label == null || label.isEmpty
      ? 'Đang gán bookmark khác — chọn sẽ gỡ khỏi bookmark đó'
      : 'Đang gán $label — chọn sẽ gỡ khỏi bookmark đó';
  static const nfcReceived = 'Đã nhận bookmark';
  static const nfcReceivedReadora = 'Đã nhận bookmark Readora';
  static String nfcReceivedWithLabel(String label) => '$nfcReceived · $label';
  static const nfcForeign = 'Bookmark thuộc tài khoản khác';
  static const nfcForeignDescription =
      'Bookmark này đang gán cho một tài khoản Readora khác nên bạn không dùng được. Nếu bạn vừa nhận lại từ người khác, hãy nhờ họ thu hồi bookmark trong mục Bookmark của tôi.';
  static const nfcClaimPrompt = 'Nhận bookmark này?';
  static const nfcClaimDescription =
      'Đây là bookmark chính hãng chưa có chủ. Nhận xong, bạn chọn một sách giấy để gán — đổi sách lúc nào cũng được.';
  static const nfcClaim = 'Nhận bookmark';
  static const nfcLater = 'Để sau';
  static const nfcRevoked = 'Bookmark đã bị thu hồi';
  static const nfcUnbound = 'Bookmark chưa gán sách';
  static const nfcInvalid = 'Bookmark không hợp lệ';
  static const nfcUnavailable =
      'Chưa tra được bookmark. Hãy kiểm tra kết nối mạng.';
  static const nfcOpenBook = 'Mở sách';
  static const nfcLatestNote = 'Ghi chú gần nhất';
  static const nfcStartReading = 'Bắt đầu đọc';
  static const nfcClose = 'Đóng';
  static const nfcToday = 'hôm nay';
  static const nfcYesterday = 'hôm qua';
  static String nfcPage(int current, int? pages) =>
      pages == null ? 'Trang $current' : 'Trang $current/$pages';
  static String nfcProgress(String page, String lastRead) =>
      '$page · lần đọc trước: $lastRead';
  static const nfcDemoTitle = 'Kiểm thử bookmark NFC';
  static String nfcDemoResult(String tagId) => 'Đã nhận mã bookmark $tagId';
  static const nfcDemoDone = 'Xong';
  static const appName = 'Readora';
  static const tagline = 'Nhật ký đọc sách của bạn';
  static const demoTitle = 'Bản thử điều hướng';
  static const demoDescription =
      'Chọn một vai trò để xem khung ứng dụng. Dữ liệu chỉ dùng để thử.';
  static const setupPending = 'Ứng dụng đang chờ cấu hình xác thực.';
  static const continueAsReader = 'Vào chế độ đọc';
  static const continueAsAdmin = 'Vào chế độ quản trị';
  static const previewLocked = 'Xem màn tài khoản bị khoá';
  static const signOut = 'Đăng xuất';
  static const home = 'Trang chủ';
  static const library = 'Thư viện';
  static const read = 'Đọc';
  static const notebook = 'Sổ tay';
  static const stats = 'Thống kê';
  static const adminOverview = 'Tổng quan';
  static const administration = 'Chế độ quản trị';
  static const adminDescription = 'Đây là điểm vào dành cho quản trị viên.';
  static const homeDescription =
      'Sách đang đọc và tiến độ hôm nay sẽ xuất hiện ở đây.';
  static const libraryDescription = 'Thư viện của bạn sẽ xuất hiện ở đây.';
  static const notebookDescription =
      'Trích đoạn, ghi chú và đánh dấu sẽ xuất hiện ở đây.';
  static const statsDescription = 'Thống kê đọc và nghe sẽ xuất hiện ở đây.';
  static const readDescription =
      'Thêm một cuốn sách vào thư viện để bắt đầu đọc.';
  static const openLibrary = 'Mở thư viện';
  static const lockedTitle = 'Tài khoản đã bị khoá';
  static const lockReason = 'Lý do';
  static const demoLockReason = 'Tài khoản thử nghiệm';
  static const openDemo = 'Mở bản thử điều hướng';
  static const signIn = 'Đăng nhập';
  static const adminSignIn = 'Đăng nhập quản trị';
  static const adminSignInChecking = 'Đang xác thực…';
  static const adminAccessRequired = 'Tài khoản chưa được cấp quyền quản trị';
  static const email = 'Email';
  static const displayName = 'Tên hiển thị';
  static const password = 'Mật khẩu';
  static const confirmPassword = 'Nhập lại mật khẩu';
  static const forgotPassword = 'Quên mật khẩu?';
  static const forgotTitle = 'Quên mật khẩu';
  static const createAccount = 'Tạo tài khoản';
  static const signInGoogle = 'Đăng nhập với Google';
  static const or = 'hoặc';
  static const hasAccount = 'Đã có tài khoản?';
  static const noAccount = 'Chưa có tài khoản?';
  static const showPassword = 'Hiện mật khẩu';
  static const hidePassword = 'Ẩn mật khẩu';
  static const sendLink = 'Gửi liên kết';
  static const resendLink = 'Gửi lại liên kết';
  static const resetDescription =
      'Nhập email đã đăng ký. Readora sẽ gửi liên kết để bạn đặt mật khẩu mới.';
  static const backToSignIn = 'Về đăng nhập';
  static const checkInbox = 'Kiểm tra hộp thư';
  static String resetSent(String email) =>
      'Nếu email $email tồn tại, liên kết đặt lại mật khẩu đã được gửi. Kiểm tra cả thư mục Spam.';
  static const badCredentials = 'Email hoặc mật khẩu không đúng.';
  static const authOffline = 'Cần kết nối mạng để tiếp tục.';
  static const authTimeout =
      'Máy chủ phản hồi chậm. Hãy kiểm tra kết nối rồi thử lại.';
  static const authUnavailable = 'Không thể xác thực lúc này. Hãy thử lại.';
  static const authAccountDisabled =
      'Tài khoản đã bị vô hiệu hóa. Hãy liên hệ quản trị viên.';
  static const googleUnavailable = 'Chưa thể đăng nhập với Google.';
  static const emailInUse = 'Email này đã được sử dụng.';
  static const emailInvalid = 'Nhập địa chỉ email hợp lệ.';
  static const nameInvalid = 'Tên hiển thị phải có từ 1 đến 50 ký tự.';
  static const passwordRequired = 'Nhập mật khẩu.';
  static const passwordRule = 'Ít nhất 8 ký tự, có cả chữ và số.';
  static const passwordMismatch = 'Mật khẩu nhập lại chưa khớp.';
  static const working = 'Đang xử lý…';
  static const retry = 'Thử lại';
  static const profilePending = 'Chưa tải được hồ sơ. Hãy thử lại.';
  static const adminEmail = 'admin@readora.app';
  static const lockedHelp =
      'Nếu bạn nghĩ đây là nhầm lẫn, liên hệ $adminEmail.';
  static const copyAdminEmail = 'Sao chép email admin';
  static const emailCopied = 'Đã sao chép email.';
  static const sessionAlreadyActive = 'Đã có một phiên đang chạy.';
  static String sessionSwitchTitle(String book) =>
      'Kết thúc phiên đang chạy ($book)?';
  static const sessionChooseAnother = 'Chọn sách khác';
  static const sessionDelete = 'Xoá phiên';
  static const sessionConfirmDelete = 'Xoá phiên đã lưu?';
  static const sessionDeleteDetail =
      'Thời gian của phiên sẽ được trừ khỏi thống kê và check-in.';
  static String nfcStartCountdown(int seconds) =>
      'Bắt đầu đọc sau $seconds giây';
  static const nfcCountdownCancelHint =
      'Chạm vào khoảng trống để huỷ tự bắt đầu';
  static const sessionUnavailable = 'Chưa thể cập nhật phiên. Hãy thử lại.';
  static const sessionInvalidPage = 'Số trang nằm ngoài phạm vi của sách.';
  static const sessionFinish = 'Kết thúc phiên';
  static const sessionSave = 'Lưu phiên';
  static const sessionHistory = 'Lịch sử phiên';
  static const sessionReadTime = 'Thời gian thực đọc';
  static const sessionBreakTime = 'Tạm dừng';
  static const sessionResume = 'Tiếp tục';
  static const sessionWithoutDevice = 'Đọc thủ công';
  static const sessionNoDevice = 'Chưa liên kết góc đọc';
  static const sessionStartPage = 'Bắt đầu từ trang nào?';
  static const sessionEndPage = 'Bạn dừng ở trang nào?';
  static const sessionReadShort = 'Phiên quá ngắn, vẫn lưu?';
  static const sessionSelectBook = 'Chọn sách để bắt đầu';
  static const sessionNoHistory = 'Chưa có phiên đọc hoặc nghe.';
  static const sessionActiveLabel = 'Đang chạy';
  static const sessionPauseLabel = 'Đang tạm dừng';
  static const sessionCheckinHint =
      'Lưu phiên để ghi nhận thời gian đọc hôm nay';
  static const sessionNfcSource = 'Bookmark';
  static const sessionManualSource = 'Thủ công';
  static const sessionPlayerSource = 'Trình phát';
  static String sessionToday(int minutes, int goal) =>
      'Hôm nay $minutes/$goal phút';
  static String sessionPageRange(int from, int to) =>
      'Từ trang $from → $to · ${to - from} trang trong phiên này';
  static String sessionBookStart(int page, String at) =>
      'Bắt đầu từ trang $page · lúc $at';
  static String sessionMinuteCount(int minutes) => '$minutes phút';
  static const adminUserSearch = 'Tìm theo tên hoặc email';
  static const adminUserAll = 'Tất cả';
  static const adminUserActive = 'Hoạt động';
  static const adminUserLocked = 'Bị khoá';
  static const adminUserRegular = 'Người dùng';
  static const adminUserAdmin = 'Admin';
  static const adminUserEmpty = 'Không tìm thấy người dùng.';
  static const adminUserToday = 'hôm nay';
  static const adminUserYesterday = 'hôm qua';
  static const adminUserNoActivity = 'Chưa có hoạt động';
  static String adminUserDaysAgo(int days) => '$days ngày trước';
  static const adminUserLastActive = 'hoạt động cuối';
  static const adminUserBooks = 'sách';
  static const adminUserReadHours = 'giờ đọc và nghe';
  static const adminUserPrivacy =
      'Admin không xem được sách, sổ tay và phiên đọc của người dùng.';
  static const adminUserLock = 'Khoá tài khoản';
  static const adminUserUnlock = 'Mở khoá tài khoản';
  static const adminUserReason = 'Lý do khoá';
  static const adminUserReasonRequired = 'Lý do (bắt buộc)';
  static const adminUserReasonHint = 'Người dùng sẽ thấy lý do này';
  static String adminUserLockTitle(String name) => 'Khoá tài khoản $name?';
  static const adminUserGrant = 'Cấp quyền admin';
  static const adminUserRevoke = 'Thu quyền admin';
  static const adminUserError = 'Chưa cập nhật được tài khoản. Hãy thử lại.';
  static String adminUserLockWarning(String name) =>
      '$name sẽ thấy màn tài khoản bị khoá kèm lý do và không ghi được dữ liệu cho đến khi được mở khoá.';
  static const ocrStep = 'Bước 3/3 · Chọn dòng cần lưu';
  static const ocrUnselectAll = 'Bỏ chọn tất cả';
  static const entriesClearSearch = 'Xóa từ khóa';
  static const entriesProfile = 'Hồ sơ';
  static const entriesBookTitle = 'Tên sách';
  static const entriesAuthor = 'Tác giả';
  static const entriesNewest = 'mới nhất trước';
  static const entriesFilters = 'Bộ lọc';
  static const entriesFavorites = 'Yêu thích';
  static const entriesSearchHint =
      'Thử bớt từ, bỏ dấu ngoặc kép hoặc tìm theo tên sách, tác giả.';
  static const entriesOtherNoMatches =
      'Không có ghi chú, tên sách hay tác giả nào khớp.';
  static const entriesFormat = 'Định dạng';
  static const entriesGenre = 'Thể loại';
  static const entriesDateRange = 'Khoảng ngày tạo';
  static const entriesApplyFilters = 'Áp dụng';
  static const entriesClearFilters = 'Xóa bộ lọc';
  static const entriesNotebookEmpty = 'Sổ tay còn trống';
  static const entriesNotebookEmptyHint =
      'Gặp câu hay khi đọc? Chụp trang sách hoặc gõ tay để lưu lại. Ghi chú và đánh dấu sách nói cũng nằm ở đây.';
  static const entriesSaveMark = 'Lưu đánh dấu';
  static const entriesAudioTitle = 'Đánh dấu khi đang nghe';
  static const entriesReplay = 'Nghe lại 10 giây';
  static const entriesChooseBook = 'Chọn sách';
  static const entriesHeard = 'Câu bạn nghe được';
  static const entriesNoteKind = 'Loại ghi chú';
  static const entriesAudioContentHint =
      'Gõ lại câu bạn vừa nghe — có thể bỏ trống';
  static const entriesOcrHint = 'Nhận dạng từ ảnh · kiểm tra dấu trước khi lưu';
  static const entriesReflectionShort = 'Cảm nghĩ';
  static const entriesAudioReflectionHint = 'Điều gì khiến bạn dừng lại ở đây?';
  static const entriesShare = 'Chia sẻ';
  static const entriesRelatedSession = 'Phiên đọc liên quan';
  static const entriesSourceManual = 'gõ tay';
  static const entriesSourceOcr = 'nhận dạng từ ảnh';
  static const entriesSourceAudio = 'sách nói';
  static const entriesRemoveFavorite = 'Bỏ yêu thích';
  static const entriesAddFavorite = 'Yêu thích';
  static const entriesNoteFinal = 'Khi đọc xong';
  static const entriesNoteAtEnd = 'Sau phiên';
  static const entriesNoteDuring = 'Giữa chừng';
  static const entriesToday = 'Hôm nay';
  static const entriesYesterday = 'Hôm qua';
  static String ocrRecognized(int count) =>
      '$count dòng nhận dạng · có thể sai dấu, sửa ở bước sau';
  static String entriesShortPage(int page) => 'tr. $page';
  static String entriesResults(int count) => '$count kết quả';
  static String entriesNothingFound(String query) => 'Không tìm thấy "$query"';
  static String entriesMarked(String mark) => 'Đánh dấu tại $mark';
  static String entriesActiveSession(String elapsed) =>
      'Gắn vào phiên đọc đang chạy · $elapsed';
  static String entriesAudioBlank(String mark) =>
      'Bỏ trống cả hai vẫn lưu được — Sổ tay sẽ ghi “Đánh dấu tại $mark”.';
  static String entriesCreated(String date, String source) =>
      'Tạo ngày $date · $source';
  static const entriesInvalid = 'Kiểm tra sách, nội dung hoặc số trang.';
  static const entriesNew = 'Thêm vào sổ tay';
  static const entriesQuote = 'Trích đoạn';
  static const entriesNote = 'Ghi chú';
  static const entriesEmpty = 'Chưa có trích đoạn hoặc ghi chú.';
  static const entriesNoResults = 'Không có kết quả phù hợp.';
  static const entriesSearch = 'Tìm kiếm';
  static const entriesBook = 'Sách';
  static const entriesAllBooks = 'Mọi sách';
  static const entriesPage = 'Trang';
  static const entriesReflection = 'Cảm nghĩ (không bắt buộc)';
  static const entriesSaveQuote = 'Lưu trích đoạn';
  static const entriesSaveNote = 'Lưu ghi chú';
  static const entriesEdit = 'Sửa';
  static const entriesCopy = 'Sao chép';
  static const entriesDelete = 'Xoá';
  static const entriesDeleteConfirm = 'Xoá mục này khỏi sổ tay?';
  static const entriesCopied = 'Đã sao chép';
  static const entriesError = 'Chưa lưu được mục. Hãy thử lại.';
  static const entriesOpenBook = 'Mở sách';
  static String entriesCount(int count) => '$count mục';
  static const catalogSearch = 'Tìm theo tên, tác giả hoặc ISBN';
  static const catalogUnverified = 'Chưa xác minh';
  static const catalogVerified = 'Đã xác minh';
  static const catalogVerify = 'Đánh dấu đã xác minh';
  static const catalogEdit = 'Sửa sách';
  static const catalogSave = 'Lưu thay đổi';
  static const catalogDelete = 'Xoá sách';
  static const catalogDeleteConfirm = 'Xoá sách này khỏi danh mục?';
  static const catalogError = 'Chưa cập nhật được danh mục.';
  static const catalogInvalid = 'Thông tin không hợp lệ.';
  static const catalogTitle = 'Tên sách';
  static const catalogOriginal = 'Tên gốc';
  static const catalogAuthors = 'Tác giả';
  static const catalogIsbn = 'ISBN';
  static const catalogPages = 'Số trang';
  static const catalogPublisher = 'Nhà xuất bản';
  static String catalogCount(int count, int pending) =>
      '$count bản ghi · $pending chưa xác minh';
  static const checkinTitle = 'Check-in';
  static const checkinManualTitle = 'Check-in thủ công';
  static const checkinDayToday = 'Hôm nay';
  static const checkinDayYesterday = 'Hôm qua';
  static const checkinMinutesExample = 'Ví dụ 20';
  static const checkinOptional = 'Tuỳ chọn';
  static const checkinManualHint =
      'Nhập số phút hoặc số trang. Phiên đang chạy sẽ tự cộng khi kết thúc, không cần nhập lại.';
  static const checkinNoteOptional = 'Ghi chú (không bắt buộc)';
  static const checkinNoteHint = 'Đọc ở đâu, đọc gì...';
  static const checkinChooseBook = 'Chọn sách';
  static const checkinShortMinutes = 'Số phút';
  static const checkinDayQualified = 'Đã check-in';
  static String checkinDayTitle(int weekday, int day, int month) {
    const days = [
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ Nhật',
    ];
    return '${days[weekday - 1]}, $day/$month';
  }

  static String checkinDayTotals(int read, int listen) => [
    checkinDayQualified,
    if (read > 0) 'Đọc $read phút',
    if (listen > 0) 'Nghe $listen phút',
  ].join(' · ');
  static const checkinEmptyDay = 'Chưa có phiên đọc hoặc nghe đã lưu';
  static const checkinNoManual = 'Không có check-in thủ công trong ngày này';
  static const checkinHistory = 'Xem lịch sử phiên';
  static const checkinSelectMonth = 'Chọn tháng';
  static const checkinWeekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static String checkinMonth(int month, int year) => 'Tháng $month, $year';
  static String checkinManualSummary(int minutes, int pages) =>
      'Thủ công · ${sessionMinuteCount(minutes)} · $pages trang';
  static const checkinStreak = 'ngày liên tiếp';
  static const checkinPending = 'Hôm nay chưa check-in';
  static const checkinDone = 'Đã check-in hôm nay';
  static const checkinMinutes = 'Số phút đọc';
  static const checkinInvalid =
      'Nhập số phút hoặc số trang hợp lệ cho hôm nay hoặc hôm qua.';
  static String checkinLongest(int days) => 'Dài nhất $days ngày';
  static String statsYear(int year) => 'Năm $year';
  static String statsBooksFinished(int year) => 'Cuốn đã đọc năm $year';
  static const statsGenres = 'Thể loại đã đọc';
  static const statsRatings = 'Đánh giá';
  static const statsInsufficient = 'Chưa đủ dữ liệu';
  static const statsFinishBookHint =
      'Đánh dấu một cuốn là Đã đọc để thấy biểu đồ theo tháng.';
  static String statsChartCaption(int number, int year) =>
      '$number cuốn năm $year';
  static String statsChartGenresCaption(int number, int year) =>
      '${statsChartCaption(number, year)} · một cuốn có thể thuộc nhiều thể loại';
  static String statsChartPeriod(int index, bool quarter) =>
      quarter ? 'Quý ${index + 1}' : 'Tháng ${index + 1}';
  static const librarySavedLocally =
      'Đã lưu trên máy. App sẽ đồng bộ khi có mạng.';
  static const librarySyncPending = 'Chờ đồng bộ';
  static const librarySyncFailed = 'Chưa đồng bộ được';
  static const librarySyncBusy =
      'Mục đang đồng bộ hoặc còn trích đoạn đang chờ.';
  static const libraryDiscardPending = 'Bỏ bản lưu trên máy';
  static const bookChooseReadingDate = 'Chọn ngày';
  static const finishBookEdit = 'Sửa cảm nghĩ cuối';
  static const bookReadingStatus = 'Trạng thái và ngày đọc';
  static const bookReadingStart = 'Ngày bắt đầu';
  static const bookReadingEnd = 'Ngày kết thúc';
  static const bookStatusError = 'Kiểm tra lại trạng thái và thứ tự ngày đọc.';
  static const bookDeleteAction = 'Xoá sách';
  static const bookDeletePrompt =
      'Trích đoạn, ghi chú, phiên và tệp nghe của cuốn này sẽ bị xoá. Bookmark được gỡ liên kết.';
  static const bookDeleteAgain = 'Xác nhận xoá vĩnh viễn';
  static const bookDeleteError =
      'Chưa xoá xong. Hãy thử lại và kết thúc phiên đang chạy nếu có.';
  static const bookDeletePending = 'Đang chờ xoá dữ liệu của sách';
  static const bookContinueDelete = 'Tiếp tục xoá sách';
  static const entryTagLabel = 'Nhãn';
  static const entryTagHint = 'Nhập nhãn, cách nhau bằng dấu phẩy';
  static const entryTagLimit = 'Tối đa 10 nhãn, mỗi nhãn tối đa 40 ký tự.';
  static const entriesRecent = 'Tìm kiếm gần đây';
  static const statsFinished = 'Sách hoàn thành';
  static const statsHours = 'Giờ đọc và nghe';
  static const statsEntries = 'Mục trong sổ tay';
  static const statsListen = 'Giờ nghe sách nói';
  static const statsTime = 'Thời gian đọc và nghe';
  static const statsSevenDays = '7 ngày';
  static const statsThirtyDays = '30 ngày';
  static const statsWeekly = 'Tuần';
  static const statsLegend = 'Đọc · Nghe · Thủ công · Đang chạy';
  static const checkinConflict = 'Dữ liệu check-in vừa thay đổi. Hãy thử lại.';
  static const statsEmpty = 'Chưa đủ dữ liệu thống kê cho năm này.';
  static const statsHeat = 'Lịch nhiệt 12 tuần';
  static const statsSpeed = 'Tốc độ đọc 30 ngày qua';
  static const checkinActive = 'Phiên đang chạy sẽ tự check-in khi kết thúc';
  static const checkinToday = 'Check-in hôm nay';
  static const checkinBookOptional = 'Sách (không bắt buộc)';
  static const checkinNoBook = 'Không chọn sách';
  static String statsTimeBreakdown(
    int read,
    int listen,
    int manual,
    int active,
  ) =>
      'Đọc $read phút · Nghe $listen phút · Thủ công $manual phút · Đang chạy $active phút';
  static String statsPageSpeed(int rate, int pages) =>
      '$rate trang/giờ · $pages trang trong năm';
  static const statsMonth = 'Tháng';
  static const statsQuarter = 'Quý';
  static const profileTitle = 'Hồ sơ';
  static const profileSettings = 'Cài đặt';
  static const profileName = 'Tên hiển thị';
  static const profileBooks = 'sách trong thư viện';
  static const profileAutoPause = 'Tự tạm dừng khi rời góc đọc';
  static const profileAutoPauseHint =
      'Cảm biến báo vắng thì tạm dừng phiên đọc, quay lại thì đọc tiếp';
  static const profileGoals = 'Mục tiêu và nhắc nhở';
  static const profileDailyGoal = 'Mục tiêu đọc mỗi ngày';
  static const profileGoalRange = 'Từ 5 đến 240 phút';
  static const profileReminder = 'Nhắc check-in';
  static const profileReminderHint = 'Lúc 21:00 nếu hôm nay chưa check-in';
  static const profileReadingSection = 'Phiên đọc';
  static const profileAboutSection = 'Giới thiệu';
  static const profileAboutHint =
      'Nhật ký đọc sách cá nhân · đồ án môn Phát triển ứng dụng di động';
  static const profileDebugTitle = 'Công cụ thử nghiệm';
  static const profileDemoSeed = 'Tạo dữ liệu demo';
  static const profileDemoStats = 'Mở thống kê demo';
  static const profileDemoCalendar = 'Mở lịch check-in demo';
  static const profileDemoClear = 'Xoá dữ liệu demo';
  static const profileDemoExplanation =
      'Dữ liệu demo chỉ tồn tại trong phiên app này.';
  static const profileDemoEntry = 'Ghi lại một ý sau khi đọc.';
  static const profileDemoAccountRequired =
      'Chỉ tài khoản demo được cấp quyền mới có thể tạo dữ liệu trên Firebase.';
  static const profileDemoPersistentHint =
      'Tạo lại thư viện, sổ tay, phiên đọc và lịch check-in cho tài khoản demo.';
  static const profileDemoReplace =
      'Thay thế dữ liệu hiện có của tài khoản demo?';
  static const profileDemoReplaceAgain =
      'Xác nhận thay toàn bộ sách, sổ tay, phiên và check-in của tài khoản demo.';
  static const profileDemoSaving = 'Đang tạo dữ liệu demo…';
  static const profileDemoSaved = 'Đã lưu dữ liệu demo trên Firebase.';
  static const profileDemoWriteFailed =
      'Chưa tạo được dữ liệu demo. Kiểm tra kết nối rồi thử lại.';
  static const profileDemoLinkedBook =
      'Gỡ liên kết bookmark trong thư viện trước khi tạo lại dữ liệu demo.';
  static const profileDemoHasPending =
      'Đợi mục đang chờ đồng bộ trước khi tạo dữ liệu demo.';
  static const profileDemoTooMany =
      'Tài khoản demo có quá nhiều dữ liệu để thay thế trong một lần.';
  static const profileDemoConflict =
      'Dữ liệu demo vừa thay đổi. Hãy xác nhận và thử lại.';
  static const profileDemoReady = 'Đã tạo dữ liệu thống kê và check-in demo.';
  static const profileAppearance = 'Giao diện';
  static const profileLight = 'Sáng';
  static const profileDark = 'Tối';
  static const profileSystem = 'Theo hệ thống';
  static const profileAbout = 'Về Readora';
  static const profileVersion = 'Phiên bản';
  static const appVersion = String.fromEnvironment(
    'FLUTTER_BUILD_NAME',
    defaultValue: '2.0.0',
  );
  static const profileNoDevice = 'Liên kết góc đọc để dùng';
  static const profileAwayTimeout = 'Tạm dừng sau';
  static const deviceAdminPrivacy =
      'Quản trị viên xem tình trạng trực tuyến của thiết bị.';
  static const deviceAdminTest = 'Gửi lệnh thử đèn';
  static const deviceUnowned = 'Chưa có chủ sở hữu';
  static const deviceOwner = 'Chủ sở hữu';
  static const deviceOnline = 'Trực tuyến';
  static const audioSuggestions = 'Gợi ý từ tủ sách của bạn';
  static const audioNetworkError = 'Danh mục LibriVox tạm thời chưa phản hồi.';
  static const audioSuggestionsFallback =
      'Bạn vẫn có thể tìm trong danh sách sách nói gợi ý.';
  static const audioSaveLocal = 'Lưu sách nói';
  static const audioRenameTrack = 'Đổi tên chương';
  static const audioPlay = 'Phát';
  static const audioPause = 'Tạm dừng';
  static String audioCopyProgress(int completed, int total) =>
      'Đang sao chép $completed/$total file';
  static String audioDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = seconds ~/ 60 % 60;
    if (hours == 0) return '$minutes phút';
    return minutes == 0 ? '$hours giờ' : '$hours giờ $minutes phút';
  }

  static const profileSaveError = 'Chưa lưu được cài đặt.';
  static const ocrCapture = 'Chụp trích đoạn';
  static const ocrCrop = 'Cắt ảnh';
  static const ocrSelect = 'Chọn dòng';
  static const ocrSelectAll = 'Chọn tất cả';
  static const ocrPreview = 'Xem trước';
  static const ocrNext = 'Tiếp';
  static const ocrGallery = 'Chọn ảnh từ máy';
  static const ocrPrivacy =
      'Giữ máy song song với trang sách · ảnh không lưu lên cloud';
  static const ocrFailure = 'Không đọc được chữ trong ảnh';
  static const ocrFailureHint =
      'Ảnh bị mờ hoặc thiếu sáng. Chụp gần hơn, giữ máy song song với trang sách hoặc gõ tay trích đoạn.';
  static const ocrRetry = 'Chụp lại';
  static const ocrManual = 'Gõ tay';
  static String ocrSelected(int selected, int total) =>
      'Đã chọn $selected/$total dòng';
  static const audioTitle = 'Sách nói';
  static const audioDiscover = 'Tìm trên LibriVox';
  static const audioLocal = 'Thêm sách nói từ máy';
  static const audioChooseFiles = 'Chọn file âm thanh';
  static const audioUnavailable = 'Chưa tải được sách nói. Hãy thử lại.';
  static const audioNoContent = 'Sách này chưa có nội dung âm thanh.';
  static const audioFileMissing = 'File không có trên máy này.';
  static const audioSearch = 'Tìm theo tên hoặc tác giả (tiếng Anh)';
  static const audioByTitle = 'Tên';
  static const audioTrack = 'Chương';
  static const audioListening = 'Đang nghe';
  static const audioContinue = 'Nghe tiếp';
  static String audioChapterSummary(int total, int chapter) =>
      '${audioCount(total)} · đang nghe Chương $chapter';
  static const audioSleep = 'Hẹn giờ';
  static const audioSleepAfter = 'Tạm dừng sau';
  static const audioSleepHint =
      'Khi hết giờ, âm lượng giảm dần trong 5 giây rồi tạm dừng.';
  static String audioSleepRemaining(String time) => 'Còn $time';
  static const audioBookmark = 'Đánh dấu';
  static const audioOff = 'Tắt';
  static const audioEndChapter = 'Hết chương này';
  static const audioCredit = 'Sách nói từ LibriVox — miền công cộng';
  static const audioPickHint =
      'mp3, m4a, m4b, aac, ogg, wav. Chọn nhiều file, mỗi file là một chương.';
  static const audioLocalHint =
      'File được sao chép vào bộ nhớ riêng của app và chỉ có trên máy này.';
  static const audioAdd = 'Thêm vào thư viện';
  static const audioInLibrary = 'Đã có trong thư viện';
  static const audioLargeFile = 'Thư mục sách nói sẽ chiếm hơn 500 MB.';
  static const audioRelink = 'Chọn lại file';
  static const audioRelinkTitle = 'File sách nói chỉ có trên thiết bị đã thêm';
  static const audioRelinkHint =
      'Chọn lại các file theo thứ tự chương để nghe trên máy này. Vị trí nghe vẫn được giữ.';
  static const audioRelinkCount = 'Chọn đủ số file theo số chương của sách.';
  static const audioRelinkSave = 'Gắn file vào sách';
  static const audioReachedEnd = 'Bạn đã nghe hết sách';
  static const audioFinishQuestion = 'Đánh dấu cuốn sách này là đã đọc xong?';
  static const audioFinishConfirm = 'Đánh dấu đọc xong';
  static const audioLater = 'Để sau';
  static const audioFinishReadingFirst = 'Kết thúc phiên đọc để bắt đầu nghe?';
  static const audioLocalSource = 'File trên máy này';
  static const audioImportNext = 'Tiếp';
  static const audioImportChoose = 'Chọn file';
  static const audioImportArrange = 'Sắp xếp chương';
  static const audioImportDetails = 'Thông tin sách';
  static const audioImportReorderHint = 'Kéo để đổi thứ tự.';
  static String audioImportStep(int number, String label) =>
      'Bước $number/3 · $label';
  static String audioImportSize(int count, int bytes) =>
      '$count file · ${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  static const audioStop = 'Kết thúc nghe';
  static String audioCount(int n) => '$n chương';
  static const deviceMine = 'Thiết bị của tôi';
  static const deviceAdmin = 'Thiết bị IoT';
  static const deviceReconnecting = 'Đang kết nối lại…';
  static const deviceConnectionFailed =
      'Chưa kết nối được với góc đọc. Hãy kiểm tra kết nối và thử lại.';
  static const deviceSimulationName = 'Góc đọc thử';
  static const deviceSimulationHint = 'Thiết bị mô phỏng trên máy này';
  static const deviceGeneric = 'Thiết bị';
  static const deviceId = 'Mã thiết bị';
  static const deviceFirmware = 'Firmware';
  static const deviceRevoke = 'Thu hồi liên kết';
  static const deviceWelcomeMode = 'Chào';
  static const deviceAwayHint = 'Khi bạn rời góc đọc (1–10 phút)';
  static const deviceLuxHint = 'Đèn chào chỉ bật khi phòng tối hơn mức này';
  static String deviceAdminCount(int total, int online) =>
      '$total thiết bị · $online trực tuyến';
  static String deviceLightState(String mode) => 'Đèn · $mode';
  static String deviceRoomLight(int lux) => 'Ánh sáng phòng $lux lux';
  static String deviceFirmwareVersion(String version) => 'phiên bản $version';
  static const deviceLink = 'Liên kết thiết bị';
  static const deviceEmpty = 'Chưa có thiết bị.';
  static const deviceRegister = 'Đăng ký thiết bị';
  static const deviceName = 'Tên thiết bị';
  static const deviceCode = 'Nhập mã thiết bị';
  static const deviceDefault = 'Mặc định';
  static const deviceMakeDefault = 'Đặt làm thiết bị mặc định';
  static const deviceShowQr = 'Mã QR thiết bị';
  static const deviceQrHint =
      'Mỗi góc đọc có mã QR dán trên hộp. Quét mã để liên kết thiết bị với tài khoản.';
  static const deviceInvalidId =
      'Mã thiết bị không hợp lệ hoặc đã được liên kết.';
  static const deviceError = 'Chưa thể cập nhật thiết bị. Hãy thử lại.';
  static const deviceOffline = 'Ngoại tuyến';
  static const devicePresent = 'Có người';
  static const deviceAwayStatus = 'Vắng';
  static const devicePresencePending = 'Đang nhận trạng thái hiện diện…';
  static const deviceLight = 'Đèn';
  static const deviceAuto = 'Tự động';
  static const deviceTest = 'Thử';
  static const deviceBrightness = 'Độ sáng đọc';
  static const deviceAway = 'Tự tạm dừng sau';
  static const deviceLux = 'Ngưỡng sáng cho đèn chào';
  static const deviceWelcome = 'Đèn chào khi có người';
  static const deviceRename = 'Đổi tên';
  static const deviceUnlink = 'Gỡ liên kết';
  static const deviceDelete = 'Xoá thiết bị';
  static const homeGreetingMorning = 'Chào buổi sáng';
  static const homeGreetingAfternoon = 'Chào buổi chiều';
  static const homeGreetingEvening = 'Chào buổi tối';
  static const homeReading = 'Đang đọc';
  static const homeSeeAll = 'Xem tất cả';
  static const homeAddBook = 'Thêm sách';
  static const homeStartLibrary = 'Bắt đầu tủ sách';
  static const homeNoReadingBooks = 'Chưa có cuốn nào đang đọc';
  static const homeAddFirstBookHint =
      'Quét mã ISBN sau bìa sách để thêm nhanh, hoặc nghe sách nói miễn phí từ LibriVox.';
  static const homeNoReadingDevice = 'Chưa có góc đọc';
  static const homeLinkDevice = 'Liên kết';
  static const homeLinkDeviceHint =
      'Liên kết thiết bị để đèn tự bật khi bạn ngồi đọc.';
  static const homeBookmarkTip = 'Chạm bookmark để bắt đầu đọc';
  static const homeBookmarkTipBody =
      'Mở khoá màn hình, rồi chạm bookmark vào mặt sau điện thoại. Readora tự mở đúng cuốn sách.';
  static const authorsSearch = 'Tìm tác giả';
  static String authorBooks(int count) => '$count cuốn';
  static String authorCount(int count) => '$count tác giả';
  static const finishBook = 'Đã đọc xong';
  static const finishBookRating = 'Bạn chấm cuốn này mấy sao?';
  static const finishBookReflection = 'Cảm nghĩ sau khi đọc xong';
  static const finishBookDate = 'Ngày hoàn thành';
  static const finishBookAction = 'Đánh dấu đã đọc xong';
  static const finishBookError = 'Chưa lưu được sách đã đọc xong.';
  static const finishBookBookmark = 'Chuyển bookmark sang sách khác?';
  static const onboardingSkip = 'Bỏ qua';
  static const onboardingStart = 'Bắt đầu';
  static const onboardingReplay = 'Xem giới thiệu';
  static const onboardingClose = 'Đóng';
  static const onboardingLibrary = 'Tủ sách và trích đoạn trong túi';
  static const onboardingLibraryDetail =
      'Ghi lại sách giấy, ebook, sách nói. Chụp một trang sách là có ngay trích đoạn.';
  static const onboardingNfc = 'Chạm bookmark để bắt đầu đọc';
  static const onboardingNfcDetail =
      'Mở khoá màn hình và chạm bookmark NFC vào mặt sau điện thoại.';
  static const onboardingStats = 'Xem hành trình đọc và nghe';
  static const onboardingStatsDetail =
      'Theo dõi số sách, thời gian và những ngày bạn đọc hoặc nghe sách.';
  static const adminNewUsers = 'Người dùng mới theo tuần';
  static const adminAccounts = 'người dùng';
  static const adminCatalogSize = 'sách trong danh mục';
  static const adminOnlineDevices = 'thiết bị online';
  static String adminActiveUsers(int count) => '$count hoạt động 7 ngày';
  static String adminPendingOrders(int count) =>
      '$count đơn bookmark chờ xử lý';
  static const adminGenres = 'Thể loại';
  static const adminGenreAdd = 'Thêm';
  static const adminGenresHint = 'Kéo để sắp xếp · tắt để ẩn khỏi form sách';
  static const adminGenreName = 'Tên thể loại';
  static const adminGenreSeed = 'Tạo danh sách thể loại mặc định';
  static String adminGenreCount(int count) => '$count thể loại';
  static const readingEndAction = 'Kết thúc';
  static const readingOffline = 'Offline';
  static const readingOfflineTitle = 'Góc đọc offline';
  static const readingOfflineHint = 'Đang đếm giờ thủ công · tự tạm dừng tắt';
  static const readingAwayTitle = 'Tạm dừng — bạn đã rời góc đọc';
  static const readingAwayHint = 'Tự tiếp tục khi bạn quay lại';
  static const readingBrightness = 'Độ sáng';
  static const readingOpenSession = 'Mở phiên đọc';
  static const readingLightOn = 'Đèn đang bật';
  static const readingLightOff = 'Đèn đang tắt';
  static const readingGoalReached = 'Đã đạt mục tiêu hôm nay';
  static const readingTodayLabel = 'phút\nhôm nay';
  static const readingToday = 'Hôm nay';
  static const readingYesterday = 'Hôm qua';
  static const readingNoAway = 'Tạm dừng · không rời góc đọc';
  static const readingReflectionLabel = 'Cảm nghĩ sau phiên đọc (tuỳ chọn)';
  static const readingReflectionHint = 'Điều gì đọng lại sau phiên này?';
  static const readingCheckinTitle = 'Lưu phiên là check-in hôm nay';
  static const readingHistoryFilter = 'Lọc lịch sử phiên';
  static const readingHistoryAll = 'Tất cả phiên';
  static const readingHistoryRead = 'Phiên đọc';
  static const readingHistoryListen = 'Phiên nghe';
  static const readingHistoryRunning = 'đang chạy';
  static String readingHeldPages(int from, int to) => 'Trang $from → $to';
  static String readingFromPage(int from) => 'Từ trang $from';
  static String readingHours(int hours, int minutes) =>
      '$hours giờ $minutes phút';
  static String readingHomePage(int current, int limit) =>
      '$current/$limit trang';
  static String readingRemaining(int minutes) =>
      'Còn $minutes phút đạt mục tiêu';
  static String readingCheckinStreak(int minutes, int goal, int streak) =>
      'Hôm nay $minutes/$goal phút · streak lên $streak ngày';
  static const nfcAdminWriting = 'Đang ghi';
  static const nfcAdminWritingTag =
      'Đang ghi thẻ. Giữ thẻ yên đến khi điện thoại rung.';
  static const nfcTimeoutHint =
      'Giữ thẻ yên sau điện thoại đến khi máy rung, rồi thử lại.';
}
