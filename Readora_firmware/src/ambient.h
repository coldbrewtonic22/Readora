#pragma once

#include <stdint.h>

namespace readora {
void beginAmbient();
bool sampleAmbient(uint32_t now, bool lampsOff);
int ambientLux();
bool welcomeIsDark(uint16_t threshold);
}  // namespace readora