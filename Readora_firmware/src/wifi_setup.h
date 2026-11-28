#pragma once

namespace readora {
void beginWifi(const char* deviceId, const char* legacySsid, const char* legacyPassword);
void serviceWifi();
bool openWifiSetup();
bool wifiSetupOpen();
}  // namespace readora
