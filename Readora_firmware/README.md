# Readora firmware

Initial ESP32 proof of concept for the reading corner in `../docs/spec/04-iot.md`.

## Hardware

- LD2410C OUT → GPIO27, TX → GPIO16 (RX2), RX → GPIO17 (TX2), VCC → 5V, GND shared. UART receives distance reports at 256000 baud; OUT drives presence.
- BH1750 SDA → GPIO21, SCL → GPIO22, VCC → 3.3V, GND shared.
- WS2812B data → GPIO13 through 330 Ω; power from external 5V supply with shared GND.
- Button → GPIO14 and GND (`INPUT_PULLUP`).

## Build and test

Open this folder with the PlatformIO extension in VS Code, then build the `esp32dev` environment. Upload to an ESP32 DevKit V1 and open the serial monitor at 115200 baud. Presence is accepted after 1 second; absence after 120 seconds by default. Send `s` for sensor and GPIO status, `t` for a three-second LED test, `r` to begin a reading session, `p` to pause, and `e` to end. A lux or distance value of `-1` means the reading is unavailable.

- After the first valid radar UART report, a one-second interruption makes presence unavailable until UART resumes. For OUT-only wiring, a pull-down keeps a disconnected input low and the configured absence delay applies.
- BH1750 readings update while the LED is on and include light from the ring. The welcome threshold uses measurements taken with the ring off. The app clears the previous lux value when I²C reads fail, and the firmware retries both `0x23` and `0x5C` after a disconnect.

The host-only logic test can run with:

```sh
g++ -std=c++17 -Isrc test/native_logic_test.cpp src/presence_filter.cpp src/radar_report.cpp src/reading_state.cpp -o native_logic_test
./native_logic_test
```


## Cài Wi-Fi tại thiết bị

Mở Serial Monitor ở 115200 khi ESP32 khởi động. Nếu thiết bị mở `Readora-Setup-xxxx`, lấy mật khẩu WPA2 và địa chỉ portal từ Serial. Trên điện thoại, kết nối vào mạng setup rồi nhập SSID và mật khẩu Wi-Fi 2.4 GHz. Giữ nút ngoài nối GPIO14 đủ 5 giây để mở portal. Vòng LED nháy xanh dương nhanh trong lúc portal mở, kể cả khi đang đọc. Gõ `s` trong Serial Monitor để xem trạng thái `wifi_setup`. BH1750 là tùy chọn, dùng 3,3 V với SDA GPIO21 và SCL GPIO22. Ngưỡng đèn chào mặc định 50 lux.
