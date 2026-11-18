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

- **HiveMQ Cloud Serverless (Free)**, cổng **8883 (TLS)**. Tạo một tài khoản thiết bị (`readora-device`) và một tài khoản app (`readora-app`).
- ESP32 dùng `WiFiClientSecure` với chứng chỉ CA gốc (ISRG Root X1) nhúng trong firmware.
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
| `config/set` | → ESP32 | ❌ | 1 | `{"awayTimeoutSec":120,"luxThreshold":50,"readingBrightness":180,"welcomeEnabled":true}` |
| `event` | ESP32 → | ❌ | 0 | `{"type":"button","action":"short"}` |

- `since` = Unix epoch giây (ESP32 lấy giờ qua NTP `pool.ntp.org`, múi giờ +7 chỉ dùng khi hiển thị).
- `presence` chỉ được publish khi **trạng thái đã ổn định** (xem §5.2), không publish liên tục.
- Keep-alive 30 giây → mất điện thì broker phát LWT trong ≤ 45 giây.

### 4.3 Hành vi phía app (`MqttService`)

- Kết nối khi: user đã đăng nhập **và** có ít nhất một thiết bị liên kết, **và** (app ở foreground **hoặc** có phiên đọc đang chạy).
- Subscribe `status`, `presence`, `light/state` của `settings.defaultDeviceId` (hoặc thiết bị đầu tiên).
- Phát `Stream<DeviceState>`: `{online, present, presentSince, lightMode, brightness, lux}`.
- Khi phiên đọc đổi trạng thái → publish `session` (retained). Khi phiên kết thúc → publish `{"state":"ended"}`.
- Khi user đổi cài đặt trong U26 → ghi Firestore `devices.settings` **và** publish `config/set`.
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
- Nút nhấn: nhấn ngắn → bật/tắt đèn (publish `event`); giữ 5 giây → xoá WiFi, khởi động lại vào portal.
- Cấu hình nhận qua `config/set` lưu vào NVS, khởi động lại vẫn giữ.

### 5.4 Định danh thiết bị

- Admin đăng ký thiết bị ở A11 → app sinh `deviceId` (`rd-xxxxxxxxxxxx`), tạo `devices/{deviceId}`, hiển thị:
  - **Mã QR** `readora://device/{deviceId}` để in dán lên hộp.
  - Đoạn `secrets.h` mẫu điền sẵn `DEVICE_ID` để nạp firmware.
- User quét QR ở U25 → liên kết (`ownerUid = uid`).

## 6. Không có phần cứng thì sao?

- `FakeMqttService` (bật trong màn debug, chỉ ở bản dev): nút giả lập "Có người / Vắng / Offline".
- Phiên đọc vẫn chạy đầy đủ với tạm dừng thủ công.
- Firmware có thể test độc lập bằng MQTTX.

## 7. Kế hoạch POC (Sprint 0)

1. ESP32 kết nối HiveMQ TLS, publish `status` + LWT → thấy trên MQTTX.
2. LD2410C: đo độ nhạy tại góc đọc thật, chọn `awayTimeoutSec` hợp lý; ghi lại tỉ lệ báo sai.
3. Vòng LED: 5 chế độ đèn.
4. Gửi `light/set` từ MQTTX → đèn đổi.
5. (Sprint 1) App Flutter subscribe `presence`, hiện lên màn hình debug.
