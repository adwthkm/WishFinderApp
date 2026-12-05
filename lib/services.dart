import 'audio_service.dart';
import 'daily_service.dart';
import 'device_service.dart';
import 'game_rewards.dart';
import 'mailbox_service.dart';

/// Starts the background services. They follow login / logout by themselves.
void startServices() {
  mailbox.ensureStarted();
  daily.ensureStarted();
  gameRewards.ensureStarted();
  devices.ensureStarted();
  audio.ensureStarted();
}
