#include "reading_state.h"

namespace readora {

void ReadingStateMachine::onPresence(bool present) {
  present_ = present;
  state_ = session_active_ ? (present ? ReadingState::reading : ReadingState::away)
                           : (present ? ReadingState::present : ReadingState::idle);
}

void ReadingStateMachine::onSession(SessionCommand command) {
  if (command == SessionCommand::running) session_active_ = true;
  if (command == SessionCommand::ended) session_active_ = false;
  // A manually paused session keeps its reading light, per 04-iot.md.
  onPresence(present_);
}

}  // namespace readora

