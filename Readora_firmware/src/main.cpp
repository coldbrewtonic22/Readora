#include <Arduino.h>
#include <FastLED.h>

#if __has_include("secrets.h")
#include "secrets.h"
#else
#include "secrets.example.h"
#endif
#define READORA_MQTT_CONFIGURED 1
#include <ArduinoJson.h>
#include <Preferences.h>
#include <mqtt_client.h>
#include <freertos/queue.h>
#include <atomic>
#include <WiFi.h>
#include <esp_system.h>
#include <time.h>

#include "config.h"
#include "ambient.h"
#include "wifi_setup.h"
#include "presence_filter.h"
#include "radar_report.h"
#include "reading_state.h"
#include "setup_button.h"

namespace {
CRGB leds[readora::kLedCount];
readora::PresenceFilter presence(readora::kPresenceEnterMs,
                                readora::kDefaultAwayMs);
readora::ReadingStateMachine reading;
readora::RadarReport radar;
bool presence_available = true;
bool light_enabled = true;
readora::SetupButton setup_button;
uint32_t last_lux_publish = 0;
bool pending_lux_update = false;
uint16_t lux_threshold = 50;
uint8_t last_brightness = 0;

uint32_t last_frame_ms = 0;
uint8_t reading_brightness = readora::kReadingBrightness;
bool welcome_enabled = true;

#if READORA_MQTT_CONFIGURED
struct MqttMessage {
  char topic[80];
  uint8_t data[1536];
  unsigned int size;
};
QueueHandle_t mqtt_inbox = nullptr;
esp_mqtt_client_handle_t mqtt = nullptr;
std::atomic<bool> mqtt_connected{false};
std::atomic<bool> mqtt_needs_announce{false};
String lwt_topic;
uint32_t mqtt_outage_since = 0;
bool mqtt_outage = false;
Preferences preferences;
enum class LightMode { automatic, off, reading, welcome };
constexpr uint32_t kLightTestMs = 3000;
constexpr uint32_t kClockRetryMs = 60000;
uint32_t last_clock_sync_ms = 0;
bool light_test_active = false;
uint32_t light_test_started = 0;
uint8_t light_test_brightness = readora::kReadingBrightness;
LightMode light_mode = LightMode::automatic;
uint32_t presence_epoch = 0;
uint32_t last_presence_ms = 0;
constexpr uint32_t kPresenceHeartbeatMs = 30000;

String topic(const char* suffix) {
  return String("readora/v1/") + DEVICE_ID + "/" + suffix;
}

void publishJson(const char* suffix, const JsonDocument& body, bool retained) {
  if (!mqtt_connected.load()) return;
  char payload[256];
  const size_t size = serializeJson(body, payload, sizeof(payload));
  if (size > 0 && size < sizeof(payload)) {
    esp_mqtt_client_enqueue(mqtt, topic(suffix).c_str(), payload, size,
                            retained ? 1 : 0, retained, true);
  }
}

void publishPresence() {
  if (!mqtt_connected.load()) return;
  last_presence_ms = millis();
  JsonDocument document;
  JsonObject payload = document.to<JsonObject>();
  const time_t sampled_at = time(nullptr);
  if (sampled_at >= 1700000000) payload["sampleAt"] = static_cast<uint32_t>(sampled_at);
  if (presence_available) {
    payload["present"] = presence.present();
    payload["since"] = presence_epoch;
    const int distance = radar.distanceCm(millis());
    if (presence.present() && distance >= 0) payload["distanceCm"] = distance;
  }
  if (readora::ambientLux() >= 0) payload["lux"] = readora::ambientLux();
  publishJson("presence", document, true);
}

const char* modeName() {
  if (light_test_active) return "test";
  switch (light_mode) {
    case LightMode::off: return "off";
    case LightMode::reading: return "reading";
    case LightMode::welcome: return "welcome";
    default: return "auto";
  }
}

void publishLight() {
  JsonDocument payload;
  payload["mode"] = modeName();
  payload["brightness"] = light_test_active ? light_test_brightness
      : light_enabled && light_mode != LightMode::off ? reading_brightness : 0;
  publishJson("light/state", payload, true);
}

bool startLightTest(uint8_t brightness) {
  if (readora::wifiSetupOpen()) return false;
  light_test_active = true;
  light_test_started = millis();
  light_test_brightness = brightness;
  publishLight();
  return true;
}

void onMessage(char* path, byte* bytes, unsigned int size) {
  JsonDocument data;
  if (deserializeJson(data, bytes, size)) return;
  const String received(path);
  if (received == topic("session")) {
    const String state = data["state"] | "";
    const auto previous = reading.state();
    if (state == "running") reading.onSession(readora::SessionCommand::running);
    else if (state == "paused") reading.onSession(readora::SessionCommand::paused);
    else if (state == "ended") reading.onSession(readora::SessionCommand::ended);
    if (previous != reading.state()) light_mode = LightMode::automatic;
    publishLight();
  } else if (received == topic("light/set") || received == topic("admin/test")) {
    const String mode = received == topic("admin/test") ? "test" : data["mode"] | "";
    const int requested = data["brightness"] | static_cast<int>(reading_brightness);
    if (mode == "test") {
      startLightTest(static_cast<uint8_t>(constrain(requested, 1, 255)));
      return;
    }
    if (mode == "off") light_mode = LightMode::off;
    else if (mode == "reading") light_mode = LightMode::reading;
    else if (mode == "welcome") light_mode = LightMode::welcome;
    else if (mode == "auto") light_mode = LightMode::automatic;
    else return;
    light_test_active = false;
    reading_brightness = static_cast<uint8_t>(constrain(requested, 0, 255));
    light_enabled = true;
    publishLight();
  } else if (received == topic("config/set")) {
    const int away = constrain(data["awayTimeoutSec"] | 120, 60, 600);
    reading_brightness = static_cast<uint8_t>(constrain(data["readingBrightness"] | 180, 0, 255));
    welcome_enabled = data["welcomeEnabled"] | welcome_enabled;
    lux_threshold = static_cast<uint16_t>(constrain(data["luxThreshold"] | static_cast<int>(lux_threshold), 0, 10000));
    // QoS 1 and retained delivery can replay unchanged settings.
    if (preferences.getUShort("lux_limit", 50) != lux_threshold) {
      preferences.putUShort("lux_limit", lux_threshold);
    }
    presence.setAwayMs(static_cast<uint32_t>(away) * 1000);
    if (preferences.getUInt("away_sec", 120) != static_cast<uint32_t>(away)) {
      preferences.putUInt("away_sec", away);
    }
    if (preferences.getUChar("brightness", readora::kReadingBrightness) != reading_brightness) {
      preferences.putUChar("brightness", reading_brightness);
    }
    if (preferences.getBool("welcome", true) != welcome_enabled) {
      preferences.putBool("welcome", welcome_enabled);
    }
    publishLight();
  }
}

void onMqttEvent(void*, esp_event_base_t, int32_t kind, void* payload) {
  const auto event = static_cast<esp_mqtt_event_handle_t>(payload);
  if (kind == MQTT_EVENT_CONNECTED) {
    mqtt_connected.store(true);
    mqtt_needs_announce.store(true);
    for (const auto suffix : {"session", "light/set", "config/set", "admin/test"}) {
      esp_mqtt_client_subscribe(event->client, topic(suffix).c_str(), 1);
    }
  } else if (kind == MQTT_EVENT_ERROR && event->error_handle != nullptr) {
    const auto& error = *event->error_handle;
    Serial.printf("mqtt_error: type=%d tls=%d stack=%d cert_flags=%d socket=%d connack=%d\n",
                  static_cast<int>(error.error_type), error.esp_tls_last_esp_err,
                  error.esp_tls_stack_err, error.esp_tls_cert_verify_flags,
                  error.esp_transport_sock_errno,
                  static_cast<int>(error.connect_return_code));
  } else if (kind == MQTT_EVENT_DISCONNECTED) {
    mqtt_connected.store(false);
  } else if (kind == MQTT_EVENT_DATA && event->topic_len > 0 &&
             event->topic_len < 80 && event->data_len >= 0 &&
             event->data_len <= 1536 &&
             event->current_data_offset == 0 &&
             event->data_len == event->total_data_len) {
    MqttMessage message{};
    memcpy(message.topic, event->topic, event->topic_len);
    message.size = static_cast<unsigned int>(event->data_len);
    memcpy(message.data, event->data, message.size);
    xQueueSend(mqtt_inbox, &message, 0);
  }
}

void setupMqtt() {
  preferences.begin("readora", false);
  presence.setAwayMs(preferences.getUInt("away_sec", 120) * 1000);
  reading_brightness = preferences.getUChar("brightness", readora::kReadingBrightness);
  welcome_enabled = preferences.getBool("welcome", true);
  lux_threshold = preferences.getUShort("lux_limit", 50);
}

void serviceMqtt(uint32_t now) {
  if (MQTT_HOST[0] == '\0') return;
  const bool wifi_ready = WiFi.status() == WL_CONNECTED;
  const bool time_ready = time(nullptr) >= 1700000000;
  if (!wifi_ready) {
    last_clock_sync_ms = 0;
  } else if (!time_ready &&
             (last_clock_sync_ms == 0 || now - last_clock_sync_ms >= kClockRetryMs)) {
    // Start DNS and SNTP only after the station has an IP address.
    configTime(0, 0, "time.google.com", "time1.google.com", "time2.google.com");
    last_clock_sync_ms = now;
  }
  if (!mqtt && wifi_ready && time_ready) {
    // Verify the broker certificate. Missing provisioning leaves the board offline.
    if (MQTT_ROOT_CA[0] == '\0' || MQTT_USER[0] == '\0' || MQTT_PASS[0] == '\0') return;
    if (!mqtt_inbox) mqtt_inbox = xQueueCreate(5, sizeof(MqttMessage));
    if (!mqtt_inbox) return;
    lwt_topic = topic("status");
    esp_mqtt_client_config_t config{};
    config.host = MQTT_HOST;
    config.port = MQTT_PORT;
    config.transport = MQTT_TRANSPORT_OVER_SSL;
    config.protocol_ver = MQTT_PROTOCOL_V_3_1_1;
    config.cert_pem = MQTT_ROOT_CA;
    config.client_id = DEVICE_ID;
    config.username = MQTT_USER;
    config.password = MQTT_PASS;
    config.lwt_topic = lwt_topic.c_str();
    config.lwt_msg = "{\"online\":false}";
    config.lwt_qos = 1;
    config.lwt_retain = 1;
    config.keepalive = 30;
    config.buffer_size = 2048;
    config.network_timeout_ms = 3000;
    mqtt = esp_mqtt_client_init(&config);
    if (mqtt) {
      if (esp_mqtt_client_register_event(mqtt, MQTT_EVENT_ANY, onMqttEvent, nullptr) != ESP_OK ||
          esp_mqtt_client_start(mqtt) != ESP_OK) {
        esp_mqtt_client_destroy(mqtt);
        mqtt = nullptr;
      }
    }
  }

  if (!mqtt_connected.load()) {
    if (!mqtt_outage) mqtt_outage_since = now;
    mqtt_outage = true;
    return;
  }
  mqtt_outage = false;
  if (mqtt_needs_announce.exchange(false)) {
    JsonDocument status;
    status["online"] = true;
    status["fw"] = READORA_FIRMWARE_VERSION;
    status["rssi"] = WiFi.RSSI();
    status["ip"] = WiFi.localIP().toString();
    publishJson("status", status, true);
    if (presence_epoch == 0) presence_epoch = static_cast<uint32_t>(time(nullptr));
    publishPresence();
    publishLight();
  } else if (millis() - last_presence_ms >= kPresenceHeartbeatMs) {
    publishPresence();
  }
  MqttMessage message{};
  while (xQueueReceive(mqtt_inbox, &message, 0) == pdTRUE) {
    onMessage(message.topic, message.data, message.size);
  }
}
#endif

void renderSolidLight(CRGB color, uint8_t brightness, uint32_t now_ms) {
  last_brightness = brightness;
  FastLED.setBrightness(brightness);
  fill_solid(leds, readora::kLedCount, color);
  FastLED.show();
  last_frame_ms = now_ms;
}

void renderLight(uint32_t now_ms) {
  if (readora::wifiSetupOpen()) {
    const uint8_t brightness = (now_ms / 250) % 2 == 0 ? 24 : 0;
    renderSolidLight(CRGB::Blue, brightness, now_ms);
    return;
  }
  CRGB color = CRGB::Black;
  uint8_t brightness = 0;
  if (light_enabled) {
    switch (reading.state()) {
      case readora::ReadingState::idle:
        break;
      case readora::ReadingState::present:
        // Slow warm pulse while waiting for an NFC bookmark.
        brightness = !welcome_enabled || !readora::welcomeIsDark(lux_threshold)
            ? 0 : scale8(readora::kWelcomeBrightness,
                            beatsin8(12, 110, 255));
        color = CRGB(255, 190, 105);
        break;
      case readora::ReadingState::reading:
        brightness = reading_brightness;
        color = CRGB(255, 205, 130);
        break;
      case readora::ReadingState::away:
        brightness = scale8(readora::kAwayBrightness,
                            beatsin8(20, 80, 255));
        color = CRGB(255, 125, 20);
        break;
    }
  }
#if READORA_MQTT_CONFIGURED
  if (light_enabled && light_mode != LightMode::automatic) {
    brightness = light_mode == LightMode::off ? 0 : reading_brightness;
    color = CRGB(255, 205, 130);
  }
#endif

#if READORA_MQTT_CONFIGURED
  if (mqtt_outage && !reading.sessionActive() &&
      now_ms - mqtt_outage_since < 60000) {
    color = CRGB::Blue;
    brightness = (now_ms / 500) % 2 == 0 ? 24 : 0;
  }
  if (mqtt_outage && now_ms - mqtt_outage_since >= 60000) {
    const uint32_t pulse = (now_ms - mqtt_outage_since - 60000) % 5000;
    if (pulse < 150 || (pulse >= 300 && pulse < 450)) {
      color = CRGB::Red;
      brightness = 80;
    }
  }
  if (light_test_active) {
    last_brightness = light_test_brightness;
    FastLED.setBrightness(light_test_brightness);
    fill_rainbow(leds, readora::kLedCount, static_cast<uint8_t>(now_ms / 8), 7);
    FastLED.show();
    last_frame_ms = now_ms;
    return;
  }
#endif
  renderSolidLight(color, brightness, now_ms);
}

void handleDebugCommand(char command) {
  if (command == 's') {
    const uint32_t now = millis();
    Serial.printf("hardware: radar_out=%d presence=%d presence_available=%d "
                  "radar_uart=%d distance_cm=%d lux=%d button_down=%d "
                  "led_brightness=%u wifi_setup=%d\n",
                  digitalRead(readora::kPresencePin), presence.present(), presence_available,
                  radar.isFresh(now), radar.distanceCm(now), readora::ambientLux(),
                  digitalRead(readora::kButtonPin) == LOW,
                  static_cast<unsigned int>(last_brightness), readora::wifiSetupOpen());
#if READORA_MQTT_CONFIGURED
    Serial.printf("network: wifi_connected=%d time_ready=%d mqtt_started=%d mqtt_connected=%d\n",
                  WiFi.status() == WL_CONNECTED, time(nullptr) >= 1700000000,
                  mqtt != nullptr, mqtt_connected.load());
#endif
  }
#if READORA_MQTT_CONFIGURED
  if (command == 't' && startLightTest(readora::kWelcomeBrightness)) {
    Serial.println("led_test=rainbow duration_ms=3000");
  }
#endif
  if (command == 'r') reading.onSession(readora::SessionCommand::running);
  if (command == 'p') reading.onSession(readora::SessionCommand::paused);
  if (command == 'e') reading.onSession(readora::SessionCommand::ended);
  if (command == 'r' || command == 'p' || command == 'e') {
    Serial.printf("session_active=%d state=%d\n", reading.sessionActive(),
                  static_cast<int>(reading.state()));
  }
}
}  // namespace

void setup() {
  Serial.begin(115200);
  const auto reset_reason = esp_reset_reason();
  Serial.printf("boot: reset_reason=%d brownout=%d\n",
                static_cast<int>(reset_reason), reset_reason == ESP_RST_BROWNOUT);
  Serial2.begin(readora::kRadarBaud, SERIAL_8N1, readora::kRadarRxPin, readora::kRadarTxPin);
  pinMode(readora::kPresencePin, INPUT_PULLDOWN);
  pinMode(readora::kButtonPin, INPUT_PULLUP);
  FastLED.addLeds<WS2812B, readora::kLedPin, GRB>(leds, readora::kLedCount);
  FastLED.setMaxPowerInVoltsAndMilliamps(5, 1500);
  FastLED.clear(true);
  readora::beginAmbient();
  readora::beginWifi(DEVICE_ID, WIFI_SSID, WIFI_PASS);
#if READORA_MQTT_CONFIGURED
  setupMqtt();
#endif
  Serial.printf("Readora firmware %s ready. Commands: s=status, t=LED test, r=read, p=pause, e=end.\n",
                READORA_FIRMWARE_VERSION);
}

void loop() {
  const uint32_t now_ms = millis();
  while (Serial2.available()) radar.receive(static_cast<uint8_t>(Serial2.read()), now_ms);
  // Preserve OUT-only wiring. A missing UART stream after a valid report is a sensor loss.
  const bool radar_available = !radar.hasReport() || radar.isFresh(now_ms);
  const bool availability_changed = radar_available != presence_available;
  if (availability_changed) {
    presence_available = radar_available;
    presence.resetInput();
  }
  const bool presence_changed = presence_available &&
      presence.update(digitalRead(readora::kPresencePin) == HIGH, now_ms);
  if (presence_changed) {
    const auto previous = reading.state();
    reading.onPresence(presence.present());
#if READORA_MQTT_CONFIGURED
    if (previous != reading.state()) light_mode = LightMode::automatic;
    presence_epoch = time(nullptr) >= 1700000000 ? static_cast<uint32_t>(time(nullptr)) : 0;
    publishLight();
#endif
    Serial.printf("presence=%d state=%d\n", presence.present(),
                  static_cast<int>(reading.state()));
  }
#if READORA_MQTT_CONFIGURED
  if (presence_changed || availability_changed) publishPresence();
#endif

  const auto button_action = setup_button.update(
      digitalRead(readora::kButtonPin) == LOW, now_ms);
  if (button_action == readora::ButtonAction::openWifiSetup) {
    Serial.println("button=hold opening Wi-Fi setup");
    if (readora::openWifiSetup()) {
#if READORA_MQTT_CONFIGURED
      if (light_test_active) {
        light_test_active = false;
        publishLight();
      }
#endif
      renderLight(millis());
    }
  } else if (button_action == readora::ButtonAction::toggleLight && !readora::wifiSetupOpen()) {
    light_enabled = !light_enabled;
    Serial.printf("button=short light_enabled=%d\n", light_enabled);
#if READORA_MQTT_CONFIGURED
    JsonDocument event;
    event["type"] = "button";
    event["action"] = "short";
    publishJson("event", event, false);
    publishLight();
#endif
  }
  readora::serviceWifi();
  const bool measured = readora::sampleAmbient(millis(), last_brightness == 0);
#if READORA_MQTT_CONFIGURED
  pending_lux_update |= measured;
  if (pending_lux_update && mqtt_connected.load() &&
      (readora::ambientLux() < 0 || now_ms - last_lux_publish >= 5000)) {
    last_lux_publish = now_ms;
    pending_lux_update = false;
    publishPresence();
  }
  if (light_test_active && static_cast<uint32_t>(now_ms - light_test_started) >= kLightTestMs) {
    light_test_active = false;
    publishLight();
  }
  serviceMqtt(now_ms);
#endif
  while (Serial.available()) handleDebugCommand(static_cast<char>(Serial.read()));
  const uint32_t frame_time = millis();
  if (frame_time - last_frame_ms >= 33) renderLight(frame_time);
}

