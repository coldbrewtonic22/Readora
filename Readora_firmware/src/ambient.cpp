#include "ambient.h"
#include "config.h"

#include <Arduino.h>
#include <Wire.h>

namespace readora {
namespace {
constexpr uint32_t kSampleMs = 300;
constexpr uint32_t kConversionMs = 190;
constexpr uint32_t kRetryMs = 2000;
uint8_t sensor = 0;
int lux = -1;
int unlitLux = -1;
uint32_t lastAttempt = 0;
bool measuring = false;
bool unlitMeasurement = false;

bool triggerMeasurement(uint8_t address) {
  Wire.beginTransmission(address);
  Wire.write(0x20);  // One-time high-resolution mode (180 ms maximum).
  return Wire.endTransmission() == 0;
}

void startMeasurement(bool lampsOff) {
  if (sensor != 0 && !triggerMeasurement(sensor)) sensor = 0;
  if (sensor == 0) {
    if (triggerMeasurement(0x23)) sensor = 0x23;
    else if (triggerMeasurement(0x5c)) sensor = 0x5c;
  }
  measuring = sensor != 0;
  unlitMeasurement = lampsOff;
  lastAttempt = millis();
}
}  // namespace

void beginAmbient() {
  Wire.begin(kAmbientSdaPin, kAmbientSclPin);
  startMeasurement(true);
}

bool sampleAmbient(uint32_t now, bool lampsOff) {
  const int previous = lux;
  if (measuring) {
    unlitMeasurement &= lampsOff;
    if (now - lastAttempt < kConversionMs) return false;
    measuring = false;
    if (Wire.requestFrom(sensor, static_cast<uint8_t>(2)) == 2) {
      const uint16_t high = Wire.read();
      const uint16_t low = Wire.read();
      const uint16_t raw = (high << 8) | low;
      lux = (static_cast<uint32_t>(raw) * 10 + 6) / 12;
      // Keep the welcome threshold independent of light from the ring.
      if (unlitMeasurement) unlitLux = lux;
    } else {
      sensor = 0;
    }
  } else if (now - lastAttempt >= (sensor == 0 ? kRetryMs : kSampleMs)) {
    const uint8_t previousSensor = sensor;
    startMeasurement(lampsOff);
    if (sensor != previousSensor) lux = unlitLux = -1;
  }
  if (sensor == 0) lux = unlitLux = -1;
  return lux != previous;
}

int ambientLux() { return lux; }
bool welcomeIsDark(uint16_t threshold) {
  return unlitLux < 0 || unlitLux < threshold;
}
}  // namespace readora
