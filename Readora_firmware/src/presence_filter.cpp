#include "presence_filter.h"

namespace readora {

PresenceFilter::PresenceFilter(uint32_t enter_ms, uint32_t away_ms)
    : enter_ms_(enter_ms), away_ms_(away_ms) {}

void PresenceFilter::setAwayMs(uint32_t away_ms) { away_ms_ = away_ms; }

bool PresenceFilter::update(bool raw_present, uint32_t now_ms) {
  if (!initialized_ || raw_present != raw_present_) {
    raw_present_ = raw_present;
    raw_since_ms_ = now_ms;
    initialized_ = true;
  }

  if (raw_present_ == present_) return false;
  const uint32_t threshold_ms = raw_present_ ? enter_ms_ : away_ms_;
  if (static_cast<uint32_t>(now_ms - raw_since_ms_) < threshold_ms) return false;

  present_ = raw_present_;
  return true;
}

}  // namespace readora

