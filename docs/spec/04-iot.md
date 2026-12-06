# 04 — IoT: Góc đọc thông minh (Lộc)

## 1. Vai trò trong hệ thống

ESP32 là **thiết bị ngữ cảnh**: biết có người trong góc đọc hay không và điều khiển ánh sáng. Nó **không** biết sách, không nói chuyện với Firebase. App là bộ não: nhận trạng thái qua MQTT, quyết định tạm dừng/tiếp tục phiên đọc, gửi lệnh đèn.

| Ai làm gì | ESP32 | App |
|---|---|---|
| Phát hiện người | ✅ LD2410C + chống nhiễu | |
| Bật đèn chào khi có người | ✅ tự quyết, không cần app | |
| Đèn chế độ đọc | thực hiện | ✅ ra lệnh khi phiên bắt đầu |
| Tạm dừng / tiếp tục phiên | | ✅ dựa vào `presence` |
| Lưu lịch sử | | ✅ Firestore |
| Sách nói | ❌ không liên quan | Phiên nghe (`kind = listen`) **không** publish MQTT, **không** tự tạm dừng theo `presence` (phương án D đã bỏ ngày 18/11/2026) |

## 2. Linh kiện

| Linh kiện | SL | Ghi chú | Giá tham khảo |
|---|---|---|---|
| ESP32 DevKit V1 (WROOM-32) | 1 | | 90–120k |
| LD2410C (radar 24 GHz) | 1 | phát hiện người đứng yên/ngồi yên | 70–90k |
| Vòng LED WS2812B 16 bóng (hoặc 12) | 1 | 5V | 40–60k |
| BH1750 (cảm biến ánh sáng I2C) | 1 | P2 — có thể bỏ | ~40k |
| Nút nhấn 6×6 | 1 | | ~2k |
| Điện trở 330 Ω | 1 | nối tiếp chân data LED | |
| Tụ 1000 µF 10V | 1 | ổn định nguồn LED | |
| Nguồn 5V 2A (adapter USB) + dây | 1 | | |
| Thẻ NTAG213 (sticker/thẻ) | 10 | bookmark | 5–10k/cái |
| Hộp đựng (in 3D / hộp nhựa) | 1 | dán QR `deviceId` | |
| *(dự phòng)* PIR HC-SR501 | 1 | thay LD2410C nếu hỏng | ~20k |

## 3. Sơ đồ nối dây

| Linh kiện | Chân linh kiện | ESP32 |
|---|---|---|
| LD2410C | VCC | 5V (VIN) |
| | GND | GND |
| | TX | GPIO16 (RX2) |
| | RX | GPIO17 (TX2) |
| | OUT | GPIO27 (input) |
| WS2812B | 5V | 5V nguồn ngoài (chung GND với ESP32) |
| | GND | GND |
| | DIN | GPIO13 qua điện trở 330 Ω |
| BH1750 | VCC / GND | 3V3 / GND |
| | SDA / SCL | GPIO21 / GPIO22 |
| Nút nhấn | 1 chân | GPIO14 (`INPUT_PULLUP`) |
| | chân còn lại | GND |

- Tụ 1000 µF song song nguồn 5V của vòng LED.
- Giới hạn công suất LED trong code: `FastLED.setMaxPowerInVoltsAndMilliamps(5, 1500)`.
- LD2410C dùng chân `OUT` (mức cao = có người) làm tín hiệu chính; UART dùng để đọc khoảng cách và chỉnh độ nhạy (tuỳ chọn).

## 4. MQTT

### 4.1 Broker

- Broker đích dùng **MQTT TLS 8883**, persistence và ACL. Relay dùng tài khoản riêng, mỗi bo dùng username theo `DEVICE_ID`. Xem [spec triển khai](12-release.md).
- ESP32 dùng ESP-MQTT và CA tin cậy broker trong cấu hình firmware.
- **Demo trên lớp:** cho ESP32 và điện thoại cùng phát/bắt **hotspot điện thoại** (WiFi trường hay chặn cổng 8883).
- Công cụ debug: **MQTTX** trên laptop — subscribe `readora/v1/#` để xem mọi bản tin.

### 4.2 Topic

Tiền tố: `readora/v1/{deviceId}/`

| Topic | Chiều | Retained | QoS | Payload |
|---|---|---|---|---|
| `status` | ESP32 → | ✅ | 1 | `{"online":true,"fw":"1.0.0","rssi":-58,"ip":"192.168.1.23"}` · LWT: `{"online":false}` |
| `presence` | ESP32 → | ✅ | 1 | `{"present":true,"since":1762870000,"distanceCm":85,"lux":42}` |
| `light/state` | ESP32 → | ✅ | 1 | `{"mode":"reading","brightness":180}` |
| `light/set` | → ESP32 | ❌ | 1 | `{"mode":"reading","brightness":180}` — `mode`: `off`·`welcome`·`reading`·`auto`·`test` |
| `session` | → ESP32 | ✅ | 1 | `{"state":"running","sessionId":"abc","bookTitle":"Anh em nhà Karamazov"}` — `state`: `running`·`paused`·`ended` |
| `config/set` | → ESP32 | ✅ | 1 | `{"awayTimeoutSec":120,"luxThreshold":50,"readingBrightness":180,"welcomeEnabled":true}` |
| `event` | ESP32 → | ❌ | 0 | `{"type":"button","action":"short"}` |

- `since` = Unix epoch giây (ESP32 lấy giờ qua NTP `pool.ntp.org`, múi giờ +7 chỉ dùng khi hiển thị).
- `presence` chỉ được publish khi **trạng thái đã ổn định** (xem §5.2), không publish liên tục.
- Keep-alive 30 giây → mất điện thì broker phát LWT trong ≤ 45 giây.

### 4.3 Hành vi phía app (`MqttService`)

- Kết nối khi: user đã đăng nhập **và** có ít nhất một thiết bị liên kết, **và** (app ở foreground **hoặc** có phiên đọc đang chạy).
- Subscribe `status`, `presence`, `light/state` của `settings.defaultDeviceId` (hoặc thiết bị đầu tiên).
- Phát `Stream<DeviceState>`: `{online, present, presentSince, lightMode, brightness, lux}`.
- Khi phiên đọc đổi trạng thái → publish `session` (retained). Khi phiên kết thúc → gửi `ended` kèm `sessionId`, lưu hàng đợi theo tài khoản nếu đường truyền gián đoạn.
- Khi user đổi cài đặt trong U26 → cập nhật `devices.settings` bằng giao dịch, rồi gửi lại cấu hình mới nhất từ Firestore qua `config/set` retained QoS 1.
- **Đơn vị hiển thị:** độ sáng lưu và gửi dạng 0–255, UI (U10, U26) luôn hiện **%** qua `brightnessToPercent` / `percentToBrightness` (180 ↔ 71%). `awayTimeoutSec` hiện bằng phút (1–10) và **chỉ** lưu ở `devices.settings` (U28 chỉ có lối tắt sang U26); app không tự đếm thời gian vắng mà tin `presence` từ firmware. Ví dụ đầy đủ: [10-sample-data.md §4](10-sample-data.md#4-trạng-thái-đang-diễn-ra-lúc-2015-ngày-11112026).
- Mất kết nối → tự kết nối lại theo backoff 2s, 4s, 8s… tối đa 30s; UI hiện "Đang kết nối lại…".
- Admin (A10): subscribe `readora/v1/+/status` để hiện online/offline mọi thiết bị.

## 5. Firmware

### 5.1 Cấu trúc dự án PlatformIO

```
firmware/
├── platformio.ini          # board = esp32dev, framework = arduino, lib_deps...
├── include/
│   ├── config.h            # chân GPIO, hằng mặc định
│   └── secrets.h           # WIFI/MQTT/DEVICE_ID — KHÔNG commit (có secrets.example.h)
└── src/
    ├── main.cpp            # setup/loop, gọi các module
    ├── presence.cpp/.h     # đọc LD2410C, chống nhiễu, sự kiện present/away
    ├── light.cpp/.h        # FastLED: các chế độ và hiệu ứng
    ├── ambient.cpp/.h      # BH1750 (tuỳ chọn)
    ├── mqtt_link.cpp/.h    # WiFi + MQTT TLS, publish/subscribe, reconnect
    ├── state_machine.cpp/.h
    └── settings.cpp/.h     # lưu cấu hình vào NVS (Preferences)
```

`lib_deps`: `knolleary/PubSubClient`, `bblanchon/ArduinoJson`, `fastled/FastLED`, `tzapu/WiFiManager`, `ncmreynolds/ld2410`, `claws/BH1750`. Đặt `MQTT_MAX_PACKET_SIZE` ≥ 512.

### 5.2 Chống nhiễu hiện diện

- **Vào:** `OUT` mức cao liên tục ≥ 1 giây → `present = true`.
- **Ra:** `OUT` mức thấp liên tục ≥ `awayTimeoutSec` (mặc định 120 giây, cấu hình 60–600) → `present = false`.
- Mỗi lần trạng thái thay đổi mới publish `presence`.

### 5.3 Máy trạng thái

```
BOOT → CONNECTING → IDLE ⇄ PRESENT → READING ⇄ AWAY
```

| Từ | Sự kiện | Sang |
|---|---|---|
| BOOT | khởi động xong | CONNECTING |
| CONNECTING | WiFi + MQTT kết nối được | IDLE |
| *(mọi trạng thái)* | mất WiFi/MQTT | CONNECTING (giữ nguyên đèn đang đọc nếu đang READING) |
| IDLE | `present = true` | PRESENT |
| PRESENT | `present = false` | IDLE |
| PRESENT hoặc IDLE | nhận `session.state = running` | READING |
| READING | `present = false` | AWAY |
| AWAY | `present = true` | READING |
| READING / AWAY | nhận `session.state = ended` | PRESENT (nếu có người) / IDLE |
| READING | nhận `session.state = paused` (tạm dừng thủ công) | READING (đèn giữ nguyên) |

| Trạng thái | Đèn | Ghi chú |
|---|---|---|
| CONNECTING | xanh dương nhấp nháy | WiFiManager tạo AP `Readora-Setup-xxxx` nếu chưa có WiFi |
| IDLE | tắt | |
| PRESENT | `welcome`: trắng ấm 30%, "thở" chậm — chỉ khi `lux < luxThreshold` hoặc không có BH1750 | mời chạm bookmark |
| READING | `reading`: trắng ấm, độ sáng `readingBrightness` | |
| AWAY | hổ phách 10%, nhấp nháy chậm | app đã tự tạm dừng |
| Lỗi MQTT kéo dài > 60s | đỏ nhấp nháy 2 lần mỗi 5s | |
| `test` | cầu vồng 3 giây rồi về chế độ trước | lệnh từ admin/user |

- Lệnh `light/set` với `mode` cụ thể **ghi đè tạm thời** đến khi trạng thái thay đổi; `mode = auto` trả về theo máy trạng thái.
- Nút nhấn ngắn bật/tắt đèn và gửi `event` ở chế độ thường. Giữ nút 5 giây mở portal trực tiếp. Đèn xanh dương nháy nhanh trong lúc phát mạng cài đặt, ưu tiên hơn đèn phiên đọc và lệnh thử.
- Cấu hình nhận qua `config/set` lưu vào NVS, khởi động lại vẫn giữ.

### 5.4 Định danh thiết bị

- Admin đăng ký thiết bị ở A11 → app sinh `deviceId` (`rd-xxxxxxxxxxxx`), tạo `devices/{deviceId}`, hiển thị:
  - **Mã QR** `readora://device/{deviceId}` để in dán lên hộp.
  - Đoạn `secrets.h` mẫu điền sẵn `DEVICE_ID` để nạp firmware.
- User quét QR ở U25 → liên kết (`ownerUid = uid`).

Khi nạp bo thật, sao chép nguyên mã thiết bị từ A11 vào `DEVICE_ID`. Dùng cùng mã cho tài khoản MQTT của bo và phần `<deviceId>` trong ACL. Nếu broker nhận trạng thái online nhưng A11 hiện Ngoại tuyến, đối chiếu chính xác các mã này, nhất là ký tự dễ nhầm như `1` và `l`.

## 6. Không có phần cứng thì sao?

- `FakeMqttService` (bật trong màn debug, chỉ ở bản dev): nút giả lập "Có người / Vắng / Offline".
- Khi bản thử cho phép mô phỏng, **Thiết bị của tôi → Góc đọc thử** mở thiết bị cục bộ riêng, dùng `FakeMqttService` để thử chế độ đèn và độ sáng. Thiết bị đăng ký trên Firebase dùng gateway thật dù có tên giống mục mô phỏng.
- Chi tiết thiết bị thật phân biệt đang kết nối, lỗi gateway và bo ngoại tuyến. Màn hình có nút **Thử lại** và chỉ bật điều khiển khi gateway xác nhận bo trực tuyến.
- Phiên đọc vẫn chạy đầy đủ với tạm dừng thủ công.
- Firmware có thể test độc lập bằng MQTTX.

## 7. Kế hoạch POC (Sprint 0)

1. ESP32 kết nối HiveMQ TLS, publish `status` + LWT → thấy trên MQTTX.
2. LD2410C: đo độ nhạy tại góc đọc thật, chọn `awayTimeoutSec` hợp lý; ghi lại tỉ lệ báo sai.
3. Vòng LED: 5 chế độ đèn.
4. Gửi `light/set` từ MQTTX → đèn đổi.
5. (Sprint 1) App Flutter subscribe `presence`, hiện lên màn hình debug.

## Phạm vi kiểm thử các build Flutter — 19/11/2026

Bản đối chiếu U01/U10–U12 bao gồm trạng thái đọc đang chạy, tạm dừng và offline ở U10. Các ảnh thể hiện trạng thái phía app. Kết nối ESP32, cập nhật qua MQTT, hiện diện và vòng LED cần kiểm tra trên góc đọc thật trước nghiệm thu.

## Rà U25–U26 trên Flutter · 19/11/2026

U25 dùng trạng thái MQTT để hiện Trực tuyến/Ngoại tuyến, hiện diện và thiết bị mặc định. U26 rà lệnh đèn và độ sáng (180 hiển thị 71%). Vùng nhập U28 dẫn về thiết bị mặc định để dùng chung cấu hình awayTimeoutSec. Widget test xác nhận điều hướng và lệnh Thử với thiết bị mô phỏng. Quét QR thực tế, đăng ký MQTT và hiệu ứng đèn ESP32 cần kiểm tra tích hợp.

## Đồng bộ góc đọc khi khoá hoặc đổi tài khoản · 19/11/2026

App ngắt dịch vụ MQTT của tài khoản cũ. Đồng bộ phiên và xử lý presence chỉ chạy khi tài khoản hiện tại còn quyền sử dụng thiết bị. Kiểm tra mất quyền khi đang kết nối ESP32 thật nằm trong lượt tích hợp.

## Firmware Wi-Fi, độ sáng và trạng thái quản trị · 20/11/2026

- Khi thiếu cấu hình hoặc kết nối lúc khởi động không thành công, ESP32 mở `Readora-Setup-xxxx`. Serial 115200 hiện SSID, mật khẩu WPA2 và URL cài đặt. Khi đặt `READORA_SETUP_AP_PASSWORD` trong `include/secrets.h`, portal dùng mật khẩu cố định trên bo đó. Cấu hình mặc định tạo một mật khẩu mới mỗi lần mở portal. Portal chỉ chấp nhận từ mạng cài đặt; nhập SSID và mật khẩu, thiết bị đóng AP sau khi kết nối. Có thể mở URL từ Serial nếu điện thoại không hiện portal. Portal tải lại trạng thái mỗi 2 giây. Firmware tính hạn chờ 20 giây sau khi xử lý yêu cầu và ghi địa chỉ IP vào Serial khi kết nối thành công.
- Từ firmware 1.0.4, giữ nút nối GPIO14 đủ 5 giây để mở mạng cài đặt ngay trong phiên chạy. Đèn xanh dương sáng 250 ms, tắt 250 ms đến khi portal đóng. Giữ nút liên tục chỉ mở một lần. Wi-Fi mới tồn tại qua lần khởi động lại. Serial 115200 ghi trạng thái `wifi_setup`, lý do mất kết nối và cờ `brownout`.
- Từ firmware 1.0.5, ESP32 bắt đầu đồng bộ giờ sau khi đã có IP và thử lại mỗi 60 giây nếu giờ chưa hợp lệ. MQTT TLS chỉ khởi động khi bo đã có giờ và vẫn xác minh chứng chỉ broker. Lệnh `s` qua Serial 115200 in `wifi_connected`, `time_ready`, `mqtt_started` và `mqtt_connected`. Dòng `mqtt_error` ghi mã TLS, socket hoặc CONNACK để khoanh vùng lỗi kết nối.
- BH1750 dùng I²C SDA 21/SCL 22, thử địa chỉ 0x23 và 0x5C. Đo lúc vòng LED tắt. Đèn chào ở chế độ tự động chỉ sáng dưới ngưỡng, mặc định 50 lux. Thiếu cảm biến vẫn dùng đèn chào. Thay đổi lux được gửi hạn chế tần suất khi có MQTT.
- A01/A10/A11 chỉ theo dõi `+/status`. Lệnh thử đèn tạo cầu vồng 3 giây rồi trả đèn về chế độ trước. Kiểm tra cấp quyền MQTT, LWT, Wi-Fi cài lại, lux và đèn trên ESP32 thật vẫn thuộc lượt tích hợp.

## Gateway theo tài khoản và firmware QoS 1 · 20/11/2026

Firmware ESP32 dùng ESP-MQTT qua TLS. Bản tin status, presence và light/state giữ lại với QoS 1. LWT offline dùng QoS 1, sự kiện bấm nút dùng QoS 0. Khi broker mất quá một phút, đèn chớp đỏ hai lần mỗi 5 giây. Ghi đè đèn trở về tự động khi trạng thái đọc đổi, lệnh thử chạy 3 giây và trả lại chế độ đèn trước đó.

App phân quyền qua gateway HTTPS, có thể trỏ tới broker hiện tại nếu broker hỗ trợ ACL theo topic và tài khoản thiết bị. Dùng topic riêng admin/test để lệnh của Admin không cấp quyền sửa độ sáng, cấu hình hoặc phiên của người dùng khác. Gateway xác minh hồ sơ và quyền sở hữu bằng Firebase trước mỗi yêu cầu, trả Admin online và firmware, chỉ trả telemetry góc đọc cho chủ sở hữu. A10/A11 ưu tiên trường fw của bản tin status. A11 hiển thị mã thiết bị để provision tài khoản MQTT tương ứng.

[Thiết lập gateway và ACL](../../Readora_firmware/mqtt_gateway/README.md) · [ESP-MQTT QoS](https://docs.espressif.com/projects/esp-idf/en/v4.4.3/esp32/api-reference/protocols/mqtt.html) · [Firebase ID token trong Firestore REST](https://firebase.google.com/docs/firestore/use-rest-api)

## Rà tích hợp reconnect và hiện diện · 20/11/2026

Gateway chỉ trả trường `present` khi đã có bản tin hiện diện hợp lệ. LWT offline bỏ trạng thái hiện diện cũ. App giữ phiên thủ công trong lúc chưa có dữ liệu, hiển thị trạng thái đang nhận và gửi lại trạng thái phiên khi thiết bị online. Android chọn id mặc định sau khi đọc danh sách thiết bị với timeout ngắn, rồi tiếp tục đọc thủ công nếu danh sách chưa sẵn sàng.

Lượt rà này xác định hai ca cần gửi bù là cấu hình U26 khi ESP32 offline và lệnh kết thúc phiên khi đường truyền gián đoạn. Phần triển khai và xác minh cục bộ được ghi ở mục kế tiếp. Nghiệm thu QoS 1, đổi Wi-Fi, cảm biến và đèn cần broker đích cùng ESP32 thật.

## Gửi bù cấu hình và kết thúc phiên · 20/11/2026

Gateway giữ cấu hình hiện hành theo Firestore và gửi retained QoS 1 kể cả khi ESP32 offline. Khi mất kết nối cả gateway, Android giữ lệnh trong tệp riêng theo UID và thử lại. Gateway đọc phiên active bằng quyền của chủ thiết bị. Lệnh kết thúc đến trễ trên cùng bo được bỏ qua nếu Firestore đã có phiên đọc đang chạy. Firmware 1.0.2 tránh ghi lại cài đặt NVS nếu giá trị đã lưu giống nhau.

Mosquitto TLS và gateway HTTPS đã được kiểm thử trên loopback bằng hai client mô phỏng. Địa chỉ đích, chứng chỉ và kiểm thử trên ESP32 thật để ở [lượt nghiệm thu](12-release.md).

## Nghiệm thu định danh và MQTT TLS · 28/11/2026

Lượt kiểm thử trên ESP32 thật xác định bản ghi A11 và mã MQTT của bo lệch một ký tự. Sau khi đồng bộ mã ở firmware và ACL broker, app Admin hiển thị Trực tuyến. Bản 1.0.5 được build, nạp qua COM3 và xác minh dữ liệu ghi. Sau khi khởi động lại, Serial ghi `wifi_connected=1 time_ready=1 mqtt_started=1 mqtt_connected=1`. Các bài kiểm thử logic firmware trên máy phải qua trước khi nạp.

## Báo cáo cảm biến trong firmware 1.0.6

- Sau khi LD2410C đã gửi khung UART hợp lệ, quá một giây không có khung mới sẽ được báo là chưa có trạng thái hiện diện. Khi chỉ đấu OUT, firmware dùng điện trở kéo xuống và ngưỡng vắng đã cấu hình.
- BH1750 tiếp tục cập nhật số lux khi vòng LED sáng. Quyết định bật đèn chào dùng số đo khi vòng tắt. Khi mất cảm biến, bo báo lux không khả dụng và thử lại cả hai địa chỉ I²C.
- Bản 1.0.6 đã build thành công bằng PlatformIO và qua kiểm thử logic firmware trên máy. Kết quả trên bo thật nêu ở trên thuộc bản 1.0.5.

## Giới hạn của cấu hình demo trên laptop · 28/11/2026

Mosquitto, gateway Python và ngrok đang chạy trên laptop dùng để demo. ESP32 và laptop cùng vào hotspot. Điện thoại gọi gateway qua HTTPS và chỉ cần Internet. Nếu laptop tắt hoặc một dịch vụ dừng, app mất trạng thái góc đọc, điều khiển đèn và tự tạm dừng theo cảm biến. Thư viện, sổ tay và phiên đọc thủ công vẫn dùng được theo trạng thái kết nối Firebase của app.

| Tình huống | Công việc cần làm |
| --- | --- |
| Bật lại bo ở cùng Wi-Fi | ESP32 dùng thông tin Wi-Fi đã lưu. Nếu laptop đã khởi động lại, chạy lại Mosquitto, gateway và ngrok trước khi kiểm tra **Trực tuyến**. |
| Đổi Wi-Fi hoặc hotspot | Cài mạng mới qua `Readora-Setup-xxxx`. Trong bản demo, laptop và ESP32 cần cùng tới được mạng của broker. Nếu IP broker đổi, cập nhật địa chỉ lắng nghe, danh tính trong chứng chỉ TLS và cấu hình firmware, rồi nạp lại bo cần dùng địa chỉ mới. |
| Thêm một bo | Đăng ký ở A11 để lấy mã và QR riêng. Cấp tài khoản MQTT và ACL khớp mã đó, nạp firmware, cài Wi-Fi cho bo rồi liên kết ở U25. Đăng ký trong app tạo bản ghi thiết bị, còn cấp quyền MQTT và nạp bo là các bước vận hành riêng. |
| Thêm góc đọc ở nhà thành viên khác | Broker của bản demo dùng IP riêng của hotspot. Mạng ngrok hiện tại chỉ đưa app đến gateway HTTPS. Để một APK thấy các bo ở hai nhà, các bo cần cùng trỏ tới một broker MQTT TLS mà hai mạng truy cập được. |

Mỗi gateway hiện kết nối một broker và mỗi APK có một URL gateway. Nếu hai thành viên dựng hai broker cục bộ tách riêng, mỗi lượt demo kiểm tra hệ thống ở một gateway. Đưa broker và gateway lên máy dùng chung là bước triển khai tiếp theo để góc đọc tiếp tục chạy khi laptop cá nhân tắt. [Quy trình chuyển sang máy dùng chung](12-release.md#môi-trường-iot-dùng-chung-cho-nhiều-mạng--28112026).
