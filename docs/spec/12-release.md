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