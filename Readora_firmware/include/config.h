#pragma once

#include <stdint.h>

namespace readora {
constexpr uint8_t kPresencePin = 27;
constexpr uint8_t kRadarRxPin = 16;
constexpr uint8_t kRadarTxPin = 17;
constexpr uint32_t kRadarBaud = 256000;
constexpr uint8_t kAmbientSdaPin = 21;
constexpr uint8_t kAmbientSclPin = 22;
constexpr uint8_t kLedPin = 13;
constexpr uint8_t kButtonPin = 14;
constexpr uint8_t kLedCount = 16;
constexpr uint32_t kPresenceEnterMs = 1000;
constexpr uint32_t kDefaultAwayMs = 120000;
constexpr uint32_t kMinAwayMs = 60000;
constexpr uint32_t kMaxAwayMs = 600000;
constexpr uint8_t kReadingBrightness = 180;
constexpr uint8_t kWelcomeBrightness = 76;
constexpr uint8_t kAwayBrightness = 26;
}  // namespace readora

