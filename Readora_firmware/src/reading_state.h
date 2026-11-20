#pragma once

namespace readora {

enum class ReadingState { idle, present, reading, away };
enum class SessionCommand { running, paused, ended };

class ReadingStateMachine {
 public:
  void onPresence(bool present);
  void onSession(SessionCommand command);
  ReadingState state() const { return state_; }
  bool sessionActive() const { return session_active_; }

 private:
  ReadingState state_ = ReadingState::idle;
  bool present_ = false;
  bool session_active_ = false;
};

}  // namespace readora

