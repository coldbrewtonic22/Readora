#include "ambient.h"

#include <Arduino.h>
#include <Wire.h>

namespace readora {
namespace {
constexpr uint32_t kSampleMs = 300;
constexpr uint32_t kRetryMs = 5000;
uint8_t sensor = 0;
int lux = -1;
uint32_t lastSample = 0;

bool configure(uint8_t address) {
  Wire.beginTransmission(address);
  Wire.write(0x10);  // Continuous high-resolution mode.
  return Wire.endTransmission() == 0;
}
}  // namespace

void beginAmbient() {
  Wire.begin(21, 22);
  if (configure(0x23)) sensor = 0x23;
  else if (configure(0x5c)) sensor = 0x5c;
  lastSample = millis();
}

bool sampleAmbient(uint32_t now, bool lampsOff) {
  if (!lampsOff) return false;
  const uint32_t interval = sensor == 0 ? kRetryMs : kSampleMs;
  if (static_cast<uint32_t>(now - lastSample) < interval) return false;
  lastSample = now;
  const int previous = lux;
  if (sensor == 0) {
    beginAmbient();
    return false;
  }
  if (Wire.requestFrom(sensor, static_cast<uint8_t>(2)) != 2) {
    lux = -1;
    sensor = 0;
    return previous >= 0;
  }
  const uint16_t high = Wire.read();
  const uint16_t low = Wire.read();
  const uint16_t raw = (high << 8) | low;
  lux = (static_cast<uint32_t>(raw) * 10 + 6) / 12;
  return previous < 0 || abs(previous - lux) >= 5;
}

int ambientLux() { return lux; }
bool welcomeIsDark(uint16_t threshold) { return lux < 0 || lux < threshold; }
}  // namespace readora