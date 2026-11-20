#include <assert.h>
#include <stdint.h>

#include "../src/presence_filter.h"
#include "../src/reading_state.h"

int main() {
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

  readora::ReadingStateMachine machine;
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

