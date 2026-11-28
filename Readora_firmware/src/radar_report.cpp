#include "radar_report.h"

#include <string.h>

namespace readora {
namespace {
constexpr uint8_t kHeader[] = {0xf4, 0xf3, 0xf2, 0xf1};
constexpr uint8_t kFooter[] = {0xf8, 0xf7, 0xf6, 0xf5};
constexpr size_t kPayloadOffset = sizeof(kHeader) + 2;
constexpr size_t kBasicPayloadSize = 13;
constexpr uint32_t kReportTimeoutMs = 1000;
}  // namespace

void RadarReport::receive(uint8_t byte, uint32_t now_ms) {
  if (used_ < sizeof(kHeader)) {
    if (byte == kHeader[used_]) {
      ++used_;
    } else {
      used_ = byte == kHeader[0] ? 1 : 0;
    }
    return;
  }

  frame_[used_++] = byte;
  if (used_ == kPayloadOffset) {
    payload_size_ = frame_[sizeof(kHeader)] |
                    (static_cast<size_t>(frame_[sizeof(kHeader) + 1]) << 8);
    if (payload_size_ < kBasicPayloadSize ||
        payload_size_ > sizeof(frame_) - kPayloadOffset - sizeof(kFooter)) {
      used_ = 0;
    }
  }
  if (used_ < kPayloadOffset + payload_size_ + sizeof(kFooter)) return;

  // Both normal and engineering reports start with the same target fields.
  const uint8_t* payload = frame_ + kPayloadOffset;
  if (((payload[0] == 0x02 && payload_size_ == kBasicPayloadSize) ||
       (payload[0] == 0x01 && payload_size_ > kBasicPayloadSize)) &&
      payload[1] == 0xaa && payload[2] <= 3 &&
      payload[payload_size_ - 2] == 0x55 && payload[payload_size_ - 1] == 0 &&
      memcmp(payload + payload_size_, kFooter, sizeof(kFooter)) == 0) {
    received_report_ = true;
    last_report_ms_ = now_ms;
    const int distance = payload[9] | (static_cast<int>(payload[10]) << 8);
    distance_cm_ = payload[2] != 0 && distance > 0 ? distance : -1;
  }
  used_ = 0;
}

bool RadarReport::isFresh(uint32_t now_ms) const {
  return received_report_ && now_ms - last_report_ms_ < kReportTimeoutMs;
}

int RadarReport::distanceCm(uint32_t now_ms) const {
  return isFresh(now_ms) ? distance_cm_ : -1;
}
}  // namespace readora
