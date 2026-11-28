#include <assert.h>
#include <stdint.h>

#include "../src/presence_filter.h"
#include "../src/radar_report.h"
#include "../src/reading_state.h"
#include "../src/setup_button.h"

int main() {
  using readora::ButtonAction;
  readora::SetupButton button;
  assert(button.update(true, 10) == ButtonAction::none);
  assert(button.update(false, 20) == ButtonAction::none);
  assert(button.update(false, 70) == ButtonAction::none);
  assert(button.update(true, 100) == ButtonAction::none);
  assert(button.update(true, 150) == ButtonAction::none);
  assert(button.update(false, 300) == ButtonAction::none);
  assert(button.update(false, 350) == ButtonAction::toggleLight);
  assert(button.update(true, 500) == ButtonAction::none);
  assert(button.update(true, 550) == ButtonAction::none);
  assert(button.update(true, 5499) == ButtonAction::none);
  assert(button.update(true, 5500) == ButtonAction::openWifiSetup);
  assert(button.update(true, 6500) == ButtonAction::none);
  assert(button.update(false, 6510) == ButtonAction::none);
  assert(button.update(false, 6560) == ButtonAction::none);
  assert(button.update(true, 7000) == ButtonAction::none);
  assert(button.update(true, 7050) == ButtonAction::none);
  assert(button.update(false, 12000) == ButtonAction::none);
  assert(button.update(false, 12050) == ButtonAction::openWifiSetup);

  readora::SetupButton wrappingButton;
  const uint32_t start = UINT32_MAX - 104;
  assert(wrappingButton.update(true, start) == ButtonAction::none);
  assert(wrappingButton.update(true, start + 50) == ButtonAction::none);
  assert(wrappingButton.update(true, start + 5000) == ButtonAction::openWifiSetup);
  // Normal report from the Hi-Link LD2410C serial protocol, Table 12 example.
  const uint8_t report[] = {0xf4, 0xf3, 0xf2, 0xf1, 0x0d, 0x00, 0x02, 0xaa,
                            0x02, 0x51, 0x00, 0x00, 0x00, 0x00, 0x3b, 0x00, 0x00,
                            0x55, 0x00, 0xf8, 0xf7, 0xf6, 0xf5};
  readora::RadarReport radar;
  radar.receive(0xf4, 1);  // A repeated header start should resynchronize.
  for (size_t i = 0; i + 1 < sizeof(report); ++i) radar.receive(report[i], 1);
  radar.receive(0xff, 1);  // Reject a malformed footer.
  assert(!radar.hasReport());
  assert(!radar.isFresh(1));
  for (auto byte : report) radar.receive(byte, 10);
  assert(radar.hasReport());
  assert(radar.isFresh(10));
  assert(radar.distanceCm(10) == -1);  // Valid report with unavailable distance.
  for (size_t i = 0; i < sizeof(report); ++i) {
    radar.receive(i == 15 ? 85 : report[i], 20);
  }
  assert(radar.distanceCm(1019) == 85);
  assert(!radar.isFresh(1020));
  assert(radar.hasReport());
  assert(radar.distanceCm(1020) == -1);
  for (auto byte : report) radar.receive(byte, 2000);
  assert(radar.isFresh(2000));

  readora::PresenceFilter filter(1000, 120000);
  assert(!filter.update(false, 0));
  assert(!filter.update(true, 10));
  assert(!filter.update(true, 1009));
  assert(filter.update(true, 1010));
  assert(filter.present());
  assert(!filter.update(false, 2000));
  assert(!filter.update(false, 121999));
  assert(filter.update(false, 122000));
  assert(!filter.present());

  assert(!filter.update(true, 123000));
  assert(filter.update(true, 124000));
  assert(!filter.update(false, 125000));
  // Lost or reconnected hardware should start a new OUT debounce window.
  filter.resetInput();
  assert(!filter.update(false, 245000));
  assert(filter.present());
  assert(filter.update(false, 365000));

  readora::ReadingStateMachine machine;
  machine.onSession(readora::SessionCommand::running);
  assert(machine.state() == readora::ReadingState::reading);
  machine.onSession(readora::SessionCommand::paused);
  assert(machine.state() == readora::ReadingState::reading);
  machine.onSession(readora::SessionCommand::ended);
  assert(machine.state() == readora::ReadingState::idle);
  machine.onPresence(true);
  assert(machine.state() == readora::ReadingState::present);
  machine.onSession(readora::SessionCommand::running);
  assert(machine.state() == readora::ReadingState::reading);
  machine.onPresence(false);
  assert(machine.state() == readora::ReadingState::away);
  machine.onSession(readora::SessionCommand::paused);
  assert(machine.state() == readora::ReadingState::away);
  machine.onPresence(true);
  assert(machine.state() == readora::ReadingState::reading);
  machine.onSession(readora::SessionCommand::ended);
  assert(machine.state() == readora::ReadingState::present);
}

