#include "wifi_setup.h"

#include <Arduino.h>
#include <DNSServer.h>
#include <Preferences.h>
#include <WebServer.h>
#include <WiFi.h>
#include <esp_system.h>
#include <esp_wifi.h>

namespace readora {
namespace {
constexpr uint32_t kConnectLimitMs = 20000;
DNSServer dns;
WebServer portal(80);
Preferences wifiSettings;
bool open = false;
bool trying = false;
bool failed = false;
uint32_t started = 0;
uint32_t connectedAt = 0;
String accessPoint;
String formToken;

const char kPageStart[] PROGMEM =
    "<!doctype html><html lang='vi'><meta charset='utf-8'>"
    "<meta name='viewport' content='width=device-width,initial-scale=1'>"
    "<title>Readora · Cài Wi-Fi</title>"
    "<style>body{background:#f3f4ef;color:#1c2321;font:16px system-ui;margin:32px auto;padding:0 16px;max-width:420px}"
    "input,button{display:block;width:100%;box-sizing:border-box;margin:8px 0 16px;padding:12px}"
    "button{background:#2a5c4f;color:white;border:0;border-radius:20px}</style>"
    "<h1>Cài Wi-Fi cho Readora</h1>";

bool fromSetupNetwork() {
  if (portal.client().localIP() == WiFi.softAPIP()) return true;
  portal.send(403, "text/plain; charset=utf-8", "Mở trang từ mạng cài đặt Readora.");
  return false;
}

void showPortal() {
  if (!fromSetupNetwork()) return;
  String page(FPSTR(kPageStart));
  if (connectedAt != 0) {
    page += F("<p>Đã kết nối Wi-Fi. Góc đọc sẽ đóng mạng cài đặt.</p>");
  } else if (trying) {
    page += F("<p>Đang thử kết nối. Chờ vài giây rồi mở lại trang này.</p>"
              "<p><a href='/'>Kiểm tra kết nối</a></p>");
  } else {
    if (failed) page += F("<p>Chưa kết nối được. Kiểm tra tên mạng và mật khẩu.</p>");
    page += F("<form method='post' action='/save'><input type='hidden' name='token' value='");
    page += formToken;
    page += F("'><label>Tên mạng<input name='ssid' maxlength='32' required></label>"
              "<label>Mật khẩu<input name='pass' type='password' maxlength='63' autocomplete='new-password'></label>"
              "<button>Kết nối</button></form>");
  }
  portal.sendHeader("Cache-Control", "no-store");
  portal.send(200, "text/html; charset=utf-8", page);
}

void receiveCredentials() {
  if (!fromSetupNetwork()) return;
  if (portal.arg("token") != formToken) {
    portal.send(403, "text/plain; charset=utf-8", "Yêu cầu cài đặt không hợp lệ.");
    return;
  }
  if (trying || connectedAt != 0) {
    showPortal();
    return;
  }
  const String ssid = portal.arg("ssid");
  const String password = portal.arg("pass");
  if (ssid.isEmpty() || ssid.length() > 32 || password.length() > 63 ||
      (!password.isEmpty() && password.length() < 8)) {
    failed = true;
    showPortal();
    return;
  }
  WiFi.disconnect(false, false);
  WiFi.setAutoReconnect(true);
  WiFi.begin(ssid.c_str(), password.c_str());
  trying = true;
  failed = false;
  started = millis();
  showPortal();
}

void startPortal() {
  if (open) return;
  WiFi.mode(WIFI_AP_STA);
  char setupPassword[13];
  char token[17];
  snprintf(setupPassword, sizeof(setupPassword), "%08lx%04lx",
           static_cast<unsigned long>(esp_random()),
           static_cast<unsigned long>(esp_random() & 0xffff));
  snprintf(token, sizeof(token), "%08lx%08lx", static_cast<unsigned long>(esp_random()),
           static_cast<unsigned long>(esp_random()));
  if (!WiFi.softAP(accessPoint.c_str(), setupPassword, 1, false, 1)) return;
  formToken = token;
  open = true;
  dns.start(53, "*", WiFi.softAPIP());
  portal.begin();
  Serial.printf("Wi-Fi setup: %s / WPA2: %s / http://%s\n",
                accessPoint.c_str(), setupPassword, WiFi.softAPIP().toString().c_str());
}
}  // namespace

void beginWifi(const char* deviceId, const char* legacySsid, const char* legacyPassword) {
  const String id(deviceId);
  accessPoint = "Readora-Setup-" + id.substring(id.length() > 4 ? id.length() - 4 : 0);
  wifiSettings.begin("readora_wifi", false);
  portal.on("/", HTTP_GET, showPortal);
  portal.on("/save", HTTP_POST, receiveCredentials);
  portal.onNotFound(showPortal);
  WiFi.persistent(true);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  wifi_config_t saved{};
  const bool hasCredentials = esp_wifi_get_config(WIFI_IF_STA, &saved) == ESP_OK && saved.sta.ssid[0] != 0;
  if (wifiSettings.getBool("setup", false)) {
    startPortal();
  } else if (hasCredentials) {
    trying = true;
    started = millis();
    WiFi.begin();
  } else if (legacySsid[0] != '\0') {
    trying = true;
    started = millis();
    WiFi.begin(legacySsid, legacyPassword);
  } else {
    startPortal();
  }
}

void serviceWifi(uint32_t now) {
  if (open) {
    dns.processNextRequest();
    portal.handleClient();
  }
  if (trying) {
    if (WiFi.status() == WL_CONNECTED) {
      trying = false;
      if (open) {
        wifiSettings.putBool("setup", false);
        connectedAt = now;
      }
    } else if (static_cast<uint32_t>(now - started) >= kConnectLimitMs) {
      trying = false;
      failed = true;
      WiFi.disconnect(false, false);
      startPortal();
    }
  }
  if (open && connectedAt != 0 && static_cast<uint32_t>(now - connectedAt) >= 3000) {
    dns.stop();
    portal.stop();
    WiFi.softAPdisconnect(true);
    WiFi.mode(WIFI_STA);
    open = false;
    connectedAt = 0;
  }
}

void resetWifi() {
  wifiSettings.putBool("setup", true);
  WiFi.disconnect(true, true);
  ESP.restart();
}

bool wifiSetupOpen() { return open; }
}  // namespace readora