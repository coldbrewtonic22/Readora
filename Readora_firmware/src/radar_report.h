#pragma once

#include <stddef.h>
#include <stdint.h>

namespace readora {

class RadarReport {
 public:
  void receive(uint8_t byte, uint32_t now_ms);
  bool hasReport() const { return received_report_; }
  bool isFresh(uint32_t now_ms) const;
  int distanceCm(uint32_t now_ms) const;

 private:
  uint8_t frame_[48]{};
  size_t used_ = 0;
  size_t payload_size_ = 0;
  uint32_t last_report_ms_ = 0;
  bool received_report_ = false;
  int distance_cm_ = -1;
};

}  // namespace readora
