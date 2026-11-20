# Readora firmware

Initial ESP32 proof of concept for the reading corner in `../docs/spec/04-iot.md`.

## Hardware

- LD2410C OUT → GPIO27, GND shared, VCC → 5V.
- WS2812B data → GPIO13 through 330 Ω; power from external 5V supply with shared GND.
- Button → GPIO14 and GND (`INPUT_PULLUP`).

## Build and test

Open this folder with the PlatformIO extension in VS Code, then build the `esp32dev` environment. Upload to an ESP32 DevKit V1 and open the serial monitor at 115200 baud. Presence is accepted after 1 second; absence after 120 seconds. For a bench check, send `r` to begin a reading session, `p` to pause, and `e` to end.

The host-only logic test can run with:

```sh
g++ -std=c++17 -Isrc test/native_logic_test.cpp src/presence_filter.cpp src/reading_state.cpp -o native_logic_test
./native_logic_test
```

This first slice covers presence debounce, reading states, and LED behavior. MQTT TLS, device settings persistence, ambient light, and the WiFi setup portal are the next firmware slices. Serial commands are temporary bench controls and will be replaced by MQTT `session` messages.

## Cài Wi-Fi tại thiết bị

Mở Serial Monitor ở 115200 khi ESP32 khởi động. Nếu thiết bị mở `Readora-Setup-xxxx`, lấy mật khẩu WPA2 và địa chỉ portal từ Serial. Trên điện thoại, kết nối vào mạng setup rồi nhập SSID và mật khẩu Wi-Fi 2.4 GHz. Đèn xanh nhấp nháy trong lúc portal mở. Giữ nút khoảng 5 giây để xóa cấu hình Wi-Fi và mở lại portal. BH1750 là tùy chọn, dùng 3,3 V với SDA GPIO21 và SCL GPIO22. Ngưỡng đèn chào mặc định 50 lux.
