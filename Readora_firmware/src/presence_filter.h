#pragma once

#include <stdint.h>

namespace readora {

// Converts the LD2410C OUT level into stable presence transitions.
class PresenceFilter {
 public:
  PresenceFilter(uint32_t enter_ms, uint32_t away_ms);

  // Returns true only when the stable presence state changes.
  bool update(bool raw_present, uint32_t now_ms);
  bool present() const { return present_; }
  void resetInput() { initialized_ = false; }
  void setAwayMs(uint32_t away_ms);

 private:
  uint32_t enter_ms_;
  uint32_t away_ms_;
  uint32_t raw_since_ms_ = 0;
  bool raw_present_ = false;
  bool present_ = false;
  bool initialized_ = false;
};

}  // namespace readora

