#pragma once

#include <stdint.h>

namespace readora {
enum class ButtonAction { none, toggleLight, openWifiSetup };

class SetupButton {
 public:
  ButtonAction update(bool down, uint32_t now) {
    if (down != rawDown_) {
      rawDown_ = down;
      changedAt_ = now;
    }
    if (rawDown_ != stableDown_ && now - changedAt_ >= kDebounceMs) {
      stableDown_ = rawDown_;
      if (stableDown_) {
        pressedAt_ = changedAt_;
        holdSent_ = false;
      } else if (!holdSent_) {
        return changedAt_ - pressedAt_ >= kHoldMs ? ButtonAction::openWifiSetup
                                               : ButtonAction::toggleLight;
      }
    }
    if (stableDown_ && rawDown_ && !holdSent_ && now - pressedAt_ >= kHoldMs) {
      holdSent_ = true;
      return ButtonAction::openWifiSetup;
    }
    return ButtonAction::none;
  }

 private:
  static constexpr uint32_t kDebounceMs = 50;
  static constexpr uint32_t kHoldMs = 5000;
  uint32_t changedAt_ = 0;
  uint32_t pressedAt_ = 0;
  bool rawDown_ = false;
  bool stableDown_ = false;
  bool holdSent_ = false;
};
}  // namespace readora
