#pragma once

#include <stdint.h>

namespace readora {
void beginWifi(const char* deviceId, const char* legacySsid, const char* legacyPassword);
void serviceWifi(uint32_t now);
void resetWifi();
bool wifiSetupOpen();
}  // namespace readora