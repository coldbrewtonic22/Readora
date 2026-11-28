# 12 — Triển khai IoT và ký release Android

## Trạng thái bàn giao

| Hạng mục | Đã xác minh cục bộ | Chờ lượt nghiệm thu |
| --- | --- | --- |
| Đồng bộ U26 và kết thúc phiên đọc | Hàng đợi theo tài khoản, bản tin retained QoS 1, đối chiếu phiên đang chạy ở Firestore | Kiểm tra độ trễ và trạng thái đèn trên ESP32 đã provision |
| Gateway và broker | HTTPS qua TLS trên loopback, Mosquitto TLS với ACL cho hai client mô phỏng bo | Host HTTPS, broker đích, CA và chứng chỉ, tài khoản riêng từng bo |
| Firebase và Google | Rules tải qua Emulator, kiểm quyền và kiểm tra file SDK lệch project/SHA-1 | Xác nhận bản Rules trên cloud, xác nhận Email/Password và thử Google trên APK release |
| APK | APK debug và ARM64 QA được ký để kiểm tra đóng gói | Bản nhóm dùng cấu hình đích và khóa release của nhóm |

## 1. Đưa gateway và broker lên môi trường đích

1. Chọn broker MQTT TLS hỗ trợ ACL theo từng thiết bị và giữ được retained khi khởi động lại. Mẫu cục bộ đã thử với [Mosquitto và ACL](../../Readora_firmware/mqtt_gateway/README.md).
2. Cấp tài khoản `readora-gateway` cho relay. Mỗi bo dùng username đúng `DEVICE_ID` và mật khẩu riêng. Chỉ cấp quyền trên topic trong block của bo. Chuẩn bị CA đúng broker và điền cấu hình từng bo vào `Readora_firmware/include/secrets.h`.
3. Chạy gateway trên loopback, cấu hình reverse proxy HTTPS và cài chứng chỉ mà Android tin cậy. Đặt `READORA_FIREBASE_PROJECT_ID` và `READORA_FIREBASE_API_KEY` cùng project của APK. Khởi động gateway mới trước khi đưa APK mới vào sử dụng.
4. Thử với hai người dùng và hai bo. Người dùng chỉ điều khiển bo đã liên kết. Admin xem trạng thái và gửi lệnh thử đèn. Rút điện một bo, sửa U26 hoặc lưu kết thúc phiên, rồi bật lại và quan sát lệnh áp dụng. Tạo phiên mới trước khi gửi lại lệnh kết thúc cũ để xác nhận phiên mới vẫn chạy.
5. Khi cả app và gateway không kết nối được, hàng đợi trên app tiếp tục ở lần mở app sau theo đúng tài khoản. Broker giữ các lệnh đã nhận và phát lại cho bo khi subscribe. ACK trong lượt thử xác nhận broker đã nhận, còn kiểm tra đèn và NVS cần bo thật.

Tài liệu HiveMQ hiện ghi Serverless Free dừng ngày 31/12/2026 và không tạo được cụm Serverless mới. Đích broker sẽ được xác nhận trước ngày thử. [Thông báo của HiveMQ](https://docs.hivemq.com/hivemq-cloud/authn-authz.html)

## 2. Chuẩn bị Firebase và khóa ký của nhóm

1. Xác nhận Firebase Project ID và quyền trên project. App Android trong Firebase phải khớp `com.readora.app`.
2. Dùng khóa release đã chọn của nhóm, lấy SHA-1 và SHA-256 của chứng chỉ rồi thêm ở Project settings của Firebase. Nếu dùng Play App Signing, đăng ký thêm SHA của chứng chỉ Play tương ứng với bản cài phân phối qua Play.
3. Bật Email/Password và Google trong Firebase Authentication. Tải lại `google-services.json` của đúng Android app sau khi cập nhật SHA và Google. File mới cần có Android OAuth client khớp SHA-1 và Web OAuth client dùng cho `serverClientId`. [Firebase Google Sign-In](https://firebase.google.com/docs/auth/android/google-signin)
4. Dùng `app/android/key.properties.example` làm mẫu cho `app/android/key.properties` trên máy ký hoặc đặt bốn biến `READORA_KEYSTORE`, `READORA_KEYSTORE_PASSWORD`, `READORA_KEY_ALIAS`, `READORA_KEY_PASSWORD` qua môi trường. Chứng chỉ có thể đối chiếu bằng lệnh `keytool -list -v -keystore <file> -alias <alias>`. Trên máy ký hiện tại, lệnh tạo khóa dùng `%LOCALAPPDATA%\ReadoraSigning\readora-release.p12` và alias `readora-release`. Khi nhập thông tin chứng chỉ, dùng `VN` cho mã quốc gia. Lưu mật khẩu khóa ký trong trình quản lý mật khẩu của nhóm.

### Trạng thái Firebase của Readora

- Firebase Project ID là `readora-cf9a0`, xác nhận từ file SDK trên máy. Android app `Readora Android` có package `com.readora.app` và Firebase App ID `1:314913682823:android:058138c94ccfba0f69cf22`.
- Khóa ký `.p12` đã có trên máy. Ảnh Firebase Console xác nhận app đã lưu cả hai dấu vân tay chứng chỉ.
  - SHA-1 `EB:FE:6E:B7:2C:81:45:37:29:B4:C5:EA:F7:3E:44:CA:A1:7D:15:8E`
  - SHA-256 `B0:41:06:C1:DE:3A:75:41:D1:95:A0:86:72:45:2C:1F:51:E8:5C:E2:98:A9:D9:71:64:FD:31:84:24:96:C4:50`
- File `Readora_firmware/app/env/google-services.release.json` hiện có và khớp Project ID, package và App ID. Đã kiểm tra file mới có một Android OAuth client khớp SHA-1 ở trên và một Web OAuth client. Cần thử đăng nhập Google trên APK đã ký để nghiệm thu.
- Người dùng xác nhận đã tạo Cloud Firestore `(default)` và chạy xong bước triển khai Rules và indexes vào `readora-cf9a0`. Đã dùng Firebase CLI đối chiếu đủ 12/12 composite indexes trên cloud với file của dự án. Xác nhận bản Rules đang publish trong Firebase Console và kiểm thử quyền với tài khoản thật khi nghiệm thu.

Từ thư mục `Readora_firmware/firebase`, chạy các lệnh sau trong PowerShell. Đăng nhập bằng tài khoản có quyền trên project. Kiểm tra `readora-cf9a0` xuất hiện trong `projects:list` trước khi triển khai.

```powershell
$firebase = Join-Path $env:LOCALAPPDATA 'ReadoraTools\bin\firebase.exe'
& $firebase login
& $firebase projects:list
& $firebase deploy --only firestore --project readora-cf9a0
```

`firebase.json` trỏ đến `firestore.rules` và `firestore.indexes.json`. Sau khi CLI báo `Deploy complete!`, kiểm tra Rules đã được xuất bản và các composite index đã chuyển sang trạng thái sẵn sàng trong Firebase Console. [Firebase CLI](https://firebase.google.com/docs/cli#deploy_specific_firebase_services)

### Cấp tài khoản Admin đầu tiên

1. Trong Firebase Console của `readora-cf9a0`, mở **Authentication → Users → Add user**. Tạo tài khoản Email/Password với email riêng của người phụ trách và mật khẩu tạm tạo cục bộ. Xác nhận email và lưu **UID** của tài khoản vừa tạo.
2. Tại C05 trên app kết nối đúng Firebase, yêu cầu đặt lại mật khẩu. Người sở hữu email mở liên kết Firebase và tự đặt mật khẩu Admin. Đăng nhập C03 một lần để Readora khởi tạo đầy đủ hồ sơ `users/{uid}`, sau đó đăng xuất.
3. Người có quyền quản lý project mở **Firestore → Data → users → đúng UID**. Kiểm tra email của hồ sơ và `status = active`, rồi đổi trường `role` thành chuỗi `admin`. Người phụ trách dùng C03 → **Đăng nhập quản trị** → C07 và xác nhận thấy A01. Mật khẩu đăng nhập lưu theo tài khoản Firebase Auth. Mật khẩu ký APK dùng riêng khi tạo bản build.
4. Để cấp thêm hoặc bàn giao, người nhận quyền phải có hồ sơ Readora. Admin hiện tại vào **A02 → A03 → Cấp quyền Admin**, dùng tài khoản mới xác nhận vào A01, rồi thu quyền tài khoản cũ nếu cần. A03 tiếp tục có khoá/mở khoá. Thu quyền giữ tài khoản đọc và dữ liệu theo UID.

Ngày 20/11/2026, tài khoản Email/Password được tạo cho email người phụ trách đã xác nhận. Đã đối chiếu đúng UID từ Firebase Auth với hồ sơ `users/{uid}` trên `readora-cf9a0` và xác nhận `role = admin`, `status = active`. Firebase đã tiếp nhận yêu cầu gửi liên kết đặt mật khẩu. Người phụ trách tự đặt mật khẩu trong hộp thư của mình. Bản thử cục bộ dùng Firebase Emulator project `demo-readora`. [Quản lý người dùng Firebase Auth](https://firebase.google.com/docs/auth/flutter/manage-users)

## 3. Tạo bản release từ VS Code

Chạy từ `Readora_firmware/app`. Thay giá trị mẫu bằng thông tin đã xác nhận ở hai mục trên.

```powershell
powershell -NoProfile -File tool/configure-firebase-release.ps1 `
  -GoogleServicesFile 'env/google-services.release.json' `
  -ProjectId 'YOUR_TEAM_PROJECT_ID' `
  -GatewayUrl 'https://YOUR_GATEWAY_HOST' `
  -SigningSha1 'YOUR_TEAM_CERT_SHA1'

powershell -NoProfile -File tool/build-android-release.ps1 `
  -UseExistingReleaseKey `
  -FirebaseConfig 'env/firebase.release.json'
```

Script tạo `env/firebase.release.json` từ file SDK và kiểm tra project, package, Web client và SHA-1 đã đăng ký. Script build kiểm tra chữ ký APK bằng `apksigner` và so SHA-1 của APK trước khi xuất `build/readora-release.apk`. File cấu hình thực nằm trong `env/` riêng của máy.

### APK kiểm thử Firebase

Build ngày 20/11/2026 đã tạo `Readora_firmware/app/build/Readora-Firebase-Test.apk` cho Android ARM64. `apksigner verify` xác nhận chữ ký hợp lệ và SHA-1 trùng với Firebase. Còn chờ thử đăng nhập Google, Email/Password và quyền Firestore trên thiết bị Android.

APK kiểm thử dùng Firebase thật `readora-cf9a0` và khóa ký của nhóm để thử Email/Password, Google và quyền Firestore. Cấu hình `env/firebase.test.json` để URL gateway trống. Bản release đầy đủ vẫn yêu cầu gateway HTTPS.

Từ `Readora_firmware/app`, tạo file cấu hình một lần nếu chưa có, sau đó chạy lệnh build. Nhập mật khẩu trực tiếp khi PowerShell hỏi. Lệnh build truyền mật khẩu qua môi trường của lần chạy và kiểm SHA-1 của APK trước khi xuất file.

```powershell
powershell -NoProfile -File tool/configure-firebase-release.ps1 -GoogleServicesFile env/google-services.release.json -ProjectId readora-cf9a0 -SigningSha1 EBFE6EB72C81453729B4C5EAF73E44CAA17D158E -FirebaseOnly -OutputPath env/firebase.test.json
powershell -NoProfile -File tool/build-android-release.ps1 -UseExistingReleaseKey -FirebaseConfig env/firebase.test.json -FirebaseOnly -PromptForSigningPassword -OutputApk build/Readora-Firebase-Test.apk
```

## 4. Rules, index và nghiệm thu release

Đăng nhập Firebase CLI và kiểm đúng project. Chạy từ `Readora_firmware/firebase` sau khi duyệt chênh lệch Rules/index của project đích.

```powershell
firebase login
firebase projects:list
firebase deploy --only firestore:rules,firestore:indexes --project YOUR_TEAM_PROJECT_ID
```

Kiểm tra index đã sẵn sàng trước lượt thử. Đối soát dữ liệu hồ sơ trên project đích trước khi dùng công cụ backfill. Khi cài bản ký của nhóm, thử Google lần đầu và lần tiếp theo, đăng nhập email, tạo dữ liệu của chính tài khoản, kiểm quyền Admin và chạy U26 qua gateway TLS. [Firebase CLI](https://firebase.google.com/docs/cli)

## 5. Kết quả lượt hiện tại

- 85 test Flutter và phân tích tĩnh đã qua. Có ca đóng/mở hàng đợi, lưu cấu hình mới nhất và gửi bù lệnh kết thúc.
- Gateway qua 7 test logic và 1 test HTTPS với Mosquitto TLS. Hai client mô phỏng đã phân biệt được quyền đọc/ghi topic, cấu hình retained và lệnh kết thúc retained. Lệnh kết thúc cũ bị bỏ qua khi có phiên mới.
- Auth và Firestore Emulator xác nhận truy vấn phiên đọc theo tài khoản, từ chối quyền của Admin đối với dữ liệu người khác và giữ kết quả kiểm tra T15.
- Công cụ chuẩn bị release đã thử nhập SDK giả, sai project, SHA-1 chưa đăng ký và build bằng khóa nhóm thiếu cấu hình. Rule/index đích, Google thật, gateway đích và ESP32 thật được để ở lượt bạn cung cấp môi trường.

## 6. Kiểm thử đăng nhập và cấp quyền Admin · 20/11/2026

- Flutter analyze sạch, 88 test Flutter đạt. Widget test xác nhận nút bị khoá khi đang kiểm tra, User bị từ chối, C05 về C07 và User mở thẳng route quản trị bị chuyển về U01.
- Android Medium_Phone và Firebase Emulator xác nhận sai mật khẩu, User vào U01 từ C03, User bị từ chối ở C07 và vẫn đăng xuất khi mở lại, Admin vào A01, A03 cấp/thu quyền, Admin bị khoá đi C06 kèm lý do. Thu quyền khi đang ở A01 chuyển về U01. Khoá trong lúc sử dụng chuyển về C06.
- Firestore Emulator từ chối User tự nâng quyền hoặc liệt kê hồ sơ, Admin tự khoá và Admin đọc sổ tay của người khác. Các ca dùng Auth UID và Firestore Rules hiện có.
- APK debug Android x86_64 dùng host Firebase Emulator của laptop. Hai tài khoản mẫu chỉ dùng trên project `demo-readora`. APK C07 cho Android ARM64 đã build trên cấu hình Firebase thật và ký bằng khoá nhóm. SHA-1 trùng chứng chỉ đăng ký trên Firebase. Đã kiểm tra APK chứa route C07 và chuỗi lỗi từ chối quyền. Còn nghiệm thu đăng nhập thật trên thiết bị bằng mật khẩu do người phụ trách tự đặt. [APK C07 Firebase](../../Readora_firmware/app/build/admin-auth-review/Readora-Admin-Firebase.apk) · [APK debug C07](../../Readora_firmware/app/build/admin-auth-review/Readora-Admin-Emulator.apk)

### Chạy lại bản Readora trên máy ảo

| Phiên Android | APK | Firebase | Tài khoản |
| --- | --- | --- | --- |
| Medium_Phone:5562 | Readora-Admin-Emulator.apk (debug x86_64) | Firebase Emulator trên laptop, project demo-readora. Auth cổng 9099, Firestore cổng 8080 | Admin mẫu admin-c07@example.test và User mẫu reader-c07@example.test |
| Medium_Phone:5564 | Readora-Admin-Firebase.apk (đã ký, ARM64) | Firebase thật readora-cf9a0 | Tài khoản thật đã tạo trong Authentication của project |

Đã xác nhận phiên 5562 mở C03 và hai tài khoản mẫu đều hoạt động đúng vai trò. Trên bản cục bộ, cấp quyền A03 và đặt lại mật khẩu chỉ áp dụng cho tài khoản trên Firebase Emulator. Nếu cần thử liên kết đặt lại mật khẩu cục bộ, xem đầu ra của Auth Emulator khi gửi yêu cầu cho email mẫu.

APK bản thật đã được mở đến C07 trên 5564. Máy ảo này hỗ trợ ARM64 nhưng tự chọn x86_64 khi cài mặc định, dẫn tới lỗi thiếu libflutter.so. Từ Readora_firmware/app, chỉ định ABI ARM64 khi cài lại trên đúng phiên 5564. Điện thoại Android ARM64 cài APK trực tiếp.

~~~powershell
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
& $adb -s emulator-5564 install -r --abi arm64-v8a 'build/admin-auth-review/Readora-Admin-Firebase.apk'
& $adb -s emulator-5564 shell am start -n com.readora.app/.MainActivity
~~~

### Đặt lại mật khẩu và phân quyền khi dùng Firebase thật

- Trong Readora, User và Admin dùng chung luồng Quên mật khẩu C05 cho tài khoản Email/Password. Kiểm tra email chính xác và APK đang trỏ project readora-cf9a0. Người nhận tự đặt mật khẩu mới qua liên kết Firebase.
- Gửi lại thủ công trên Firebase Console bằng **Authentication → Users → tìm đúng email → ⋮ → Reset password → xác nhận gửi**. Có thể kiểm tra cả hộp thư rác. Firebase Auth không hiển thị mật khẩu gốc. [Danh sách tài khoản Readora](https://console.firebase.google.com/project/readora-cf9a0/authentication/users)
- Admin trong app và người có quyền quản lý Firebase Console dùng hai hệ quyền khác nhau. Admin hoạt động trong app có thể cấp/thu quyền hoặc khoá/mở tài khoản khác qua A03. Firebase Console dùng quyền quản lý project để khởi tạo Admin đầu tiên. Cả hai cách cấp quyền Admin trong Readora đều cập nhật trường role của cùng hồ sơ users/{uid}.
- Còn nghiệm thu đăng nhập thật vào A01 bằng mật khẩu người phụ trách tự đặt. Việc mở đến C07 trên 5564 đã được xác nhận.

## APK Android thử đăng ký và sách nói · 20/11/2026

- `app/build/firebase-audio-review/Readora-Android-Firebase.apk` dùng cấu hình Firebase thật `readora-cf9a0`, gồm các bản sửa tra ISBN và sách nói hiện tại. APK ARM64 đã được ký bằng khóa nhóm, SHA-1 trùng cấu hình Firebase. Bản này dùng cho đăng ký tài khoản trên điện thoại.
- APK đã cài và mở trên Pixel_10_2. Firebase Auth nhận yêu cầu đăng nhập kiểm tra và trả lỗi thông tin đăng nhập như mong đợi. Màn Tạo tài khoản mở được. Đã tạo một tài khoản đọc thử và xác nhận đăng nhập Email/Password qua Firebase Auth. Còn cần thử đăng ký trong app trên điện thoại thật và xác nhận hồ sơ Firestore được tạo.
- `app/build/demo-audio-review/Readora-Demo-Audio-R2.apk` ký QA, chọn **Mở bản thử điều hướng → Vào chế độ đọc** để thử LibriVox và file MP3. Chức năng tạo tài khoản cần APK Firebase. Kết quả thử nghe ở [spec sách nói](08-audiobook.md).

## Google Books API key

Tạo key cho Books API của dự án. Để chạy dev, sao chép `app/env/dev.example.json` thành `app/env/dev.json`, điền `GOOGLE_BOOKS_API_KEY` rồi chạy từ thư mục `app`.

~~~powershell
flutter run --dart-define-from-file=env/dev.json
~~~

Khi build APK Firebase của nhóm, đặt cùng trường trong file cấu hình cục bộ truyền cho `-FirebaseConfig`. Bản ký dùng `READORA_RELEASE_SHA1` để gửi thông tin chứng chỉ khi gọi Google Books. Lưu key thật trong file cục bộ được Git bỏ qua. Tên cấu hình cũ `READORA_GOOGLE_BOOKS_KEY` vẫn được đọc nếu trường mới để trống. [Cấu hình Books API](https://developers.google.com/books/docs/v1/using#APIKey)

## APK Android Firebase · 22/11/2026

Tệp build cục bộ `app/build/reader-review-20261122/Readora-Android-Firebase-20261122.apk` chạy trên Android ARM64 và dùng Firebase `readora-cf9a0`. Chữ ký APK khớp SHA-1 của khóa nhóm. Bản này chứa các sửa đổi C07, LOOKUP, T14, BookCover, OCR và U28. Flutter analyze báo 0 issues và 100 test Flutter đã qua. Bản build này dùng cấu hình Google Books chưa có API key. [Chi tiết bản sửa](01-features.md#rà-apk-android--22112026)

- Bản đóng lại `app/build/reader-review-20261122/readora version 2.0.apk` dùng Firebase `readora-cf9a0` và có Google Books API key từ cấu hình cục bộ. Đã xác minh APK ARM64 và chữ ký khóa nhóm. Google Books trả HTTP 200 và có kết quả khi tìm theo tên Fantastic Mr Fox và tra ISBN `9780140328721` bằng cấu hình của bản build.

## APK QA điều hướng và sách nói · 24/11/2026

`app/build/Readora-Audio-QA-20261124.apk` là bản ARM64 dùng cấu hình demo và chữ ký QA. Đã xác minh biểu tượng thông báo, Play/Pause và chuyển chương có mặt trong bảng tài nguyên của APK release. Flutter analyze báo 0 issues và 104 test đạt. Cần thử thao tác phát nền và thông báo trên Android thật. [Chi tiết sách nói](08-audiobook.md#ổn-định-trình-phát-android--24112026)

## APK Firebase · Kiểm thử phạm vi Huy và LibriVox · 25/11/2026

`app/build/Readora-20261125-LibriVox.apk` là bản ARM64 dùng Firebase `readora-cf9a0` và chữ ký nhóm. Đã xác minh tương thích cài đè bản 25/11 trước đó, tài nguyên media và danh sách gợi ý gồm bảy sách LibriVox với 288 chương.

Flutter analyze báo 0 issues, 105 test qua. Firebase Emulator xác minh seed hai lần vẫn có 22 sách, 142 mục sổ tay và streak 12/21. Google Books trả kết quả cho ISBN `9780140328721`. Kiểm thử thao tác trên Android thật còn cần thực hiện.

## APK Firebase · Khôi phục bookmark NFC · 26/11/2026

`app/build/Readora-20261126-NFC.apk` là bản ARM64 dùng Firebase `readora-cf9a0`. Đã xác minh chữ ký nhóm, khả năng cài đè bản 25/11 và hành động **Khôi phục bookmark** trong mã đã đóng gói. Flutter 106 test đạt và Firebase Emulator xác minh quyền khôi phục của chủ thẻ. Đã triển khai và đối chiếu Firestore Rules mới đang phục vụ dự án vào 13:39 ngày 26/11/2026 (UTC+7). Chỉ triển khai Firestore Rules. APK này đã có luồng khôi phục và dùng được với Rules mới. [Spec NFC](05-nfc.md#kiểm-thử-thẻ-vật-lý--26112026)

APK sau khi sửa thông báo lỗi là `app/build/Readora-20261126-NFC-Fix.apk`, đóng từ commit `09b342e` trên GitHub `main`. Đã xác minh gói `com.readora.app` cho Android ARM64, cùng chữ ký với APK NFC trước và có đủ hai thông báo khôi phục dành cho lỗi quyền và lỗi kết nối. Trên máy thật, cài đè rồi thử khôi phục thẻ đã thu hồi và gán lại sách theo spec NFC.

## Môi trường IoT dùng chung cho nhiều mạng · 28/11/2026

Chuyển từ bản demo trên laptop sang một máy do nhóm quản lý và chạy thường xuyên. Điện thoại phải truy cập được URL gateway HTTPS ổn định. ESP32 phải truy cập được địa chỉ MQTT TLS từ từng Wi-Fi, với chứng chỉ khớp địa chỉ broker và CA trong firmware. Giữ cùng project Firebase của ứng dụng để dùng tiếp mã thiết bị và liên kết đã lưu.

1. Khởi động Mosquitto và gateway Python trên máy dùng chung. Xuất bản gateway qua HTTPS và broker qua MQTT TLS. Chạy hai dịch vụ theo cơ chế tự khởi động của máy chủ.
2. Cấp tài khoản gateway và tài khoản, ACL riêng cho từng bo. Chuyển các bo hiện có sang broker dùng chung. Provision bo mới ở A11, nạp firmware và cài Wi-Fi tại nơi dùng bo.
3. Giữ nguyên URL gateway nếu muốn dùng lại APK hiện tại. Nếu URL thay đổi, cập nhật `READORA_IOT_GATEWAY_URL` trong cấu hình build và ký APK bằng khóa nhóm.
4. Nghiệm thu hai bo ở hai mạng khác nhau. Tắt laptop cá nhân, kiểm tra cả hai bo vẫn trực tuyến, từng chủ chỉ điều khiển được bo của mình, lệnh thử đèn đến đúng bo, và từng bo tự kết nối lại sau khi bật nguồn.

Lượt hiện tại đã kiểm tra một bo trong cấu hình demo. Máy dùng chung và ca hai mạng là mục nghiệm thu tiếp theo.
