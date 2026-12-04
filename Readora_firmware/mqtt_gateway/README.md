# Readora IoT gateway

Android gọi HTTPS và gửi Firebase ID token. Gateway dùng token của chính tài khoản để xác minh quyền ở Firebase, sau đó chuyển lệnh qua MQTT TLS. Chủ sở hữu gửi cấu hình và trạng thái đọc đến bo của mình. Admin xem trạng thái và dùng lệnh thử riêng.

## Chuẩn bị máy chủ đích

1. Cài Python 3 và thư viện bằng `python -m pip install -r requirements.txt`. Tiến trình dùng `READORA_FIREBASE_PROJECT_ID`, `READORA_FIREBASE_API_KEY`, `READORA_MQTT_HOST`, `READORA_MQTT_PORT` (mặc định 8883), `READORA_MQTT_GATEWAY_USER` và `READORA_MQTT_GATEWAY_PASSWORD`. Khi broker dùng CA riêng, đặt `READORA_MQTT_CA` tới file CA PEM. Lưu thông tin đăng nhập trong cơ chế secrets của máy chủ.
2. Nếu dùng Mosquitto tự quản, điền đường dẫn chứng chỉ trong [cấu hình broker](mosquitto.conf.example). Dùng [ACL mẫu](mosquitto.acl.example) và cấp mỗi bo một username đúng `DEVICE_ID` với mật khẩu riêng. Cấp username riêng cho gateway. Kiểm tra cấu hình trước khi khởi động. Mất quyền hoặc thay bo cần thu hồi mật khẩu cũ tại broker.
3. Chạy `python gateway.py` bằng tài khoản dịch vụ. Gateway nghe trên `127.0.0.1:8753` theo mặc định. Đặt `READORA_GATEWAY_PORT` nếu phải thay cổng. Dùng bộ quản lý tiến trình của máy chủ để chạy vĩnh viễn và khởi động lại khi lỗi.
4. Trỏ [cấu hình reverse proxy](nginx.conf.example) tới cổng đó và chứng chỉ HTTPS được Android tin cậy. Giữ header `Authorization`, `Cache-Control: no-store` và giới hạn tốc độ. Điền URL HTTPS vào cấu hình release. Bo dùng `include/secrets.h` riêng với host broker, tài khoản và CA PEM.
5. Kiểm tra hai bo với hai người dùng. Mỗi bo nhận retained QoS 1 ở topic của mình, chủ thiết bị chỉ điều khiển bo đã liên kết và Admin chỉ thử đèn. Trong lúc ngắt điện bo, đổi cấu hình hoặc kết thúc phiên, sau đó bật lại để kiểm tra. Dùng chứng chỉ và mật khẩu thật chỉ ở bước nghiệm thu đã chỉ định.

## Kiểm thử cục bộ

- `py -3 -B -m unittest discover -s mqtt_gateway -v` chạy từ `Readora_firmware`.
- Đặt `READORA_TEST_MOSQUITTO_BIN` tới broker Mosquitto Windows và có `openssl` trên PATH để chạy thêm ca HTTPS, TLS, ACL và bản tin retained trên loopback. Ca này dùng hai client mô phỏng bo, chứng chỉ và mật khẩu sinh riêng trong thư mục tạm.
- `firebase/test_readora_emulators.py` dùng Auth/Firestore Emulator để xác nhận quyền chủ thiết bị, Admin, tài khoản bị khóa và phiên đang đọc. Cấu hình Firestore đích và bo thật được nghiệm thu theo spec.

## Nhật ký góc học v2

Đặt `READORA_FAMILY_DB` tới tệp SQLite trên ổ lưu bền chỉ tài khoản dịch vụ đọc được. Gateway tự tạo bảng và lưu lượt theo mã lần gán. Sao lưu tệp SQLite bằng cơ chế hỗ trợ WAL. Firmware gửi hiện diện có `sampleAt` mỗi 30 giây và khi đổi trạng thái. Gateway bỏ bản retained và mẫu trùng khi ghi lịch sử. Các yêu cầu báo cáo xác nhận quyền hiện hành tại Firestore trước khi đọc SQLite. Cập nhật cấu hình reverse proxy để chuyển tiếp cả hai đường dẫn gia đình.
