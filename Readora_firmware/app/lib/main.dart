import 'package:just_audio_background/just_audio_background.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/theme/tokens.dart';
import 'core/firebase/firebase_setup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.readora.app.playback',
    androidNotificationChannelName: 'Readora',
    androidNotificationIcon: 'mipmap/ic_launcher',
    notificationColor: AppTokens.lamp,
    rewindInterval: const Duration(seconds: 10),
    fastForwardInterval: const Duration(seconds: 30),
    androidNotificationOngoing: true,
  );
  bool configured = false;
  try {
    configured = await FirebaseSetup.initialize();
  } on Exception catch (error) {
    debugPrint('Readora Firebase initialization failed: ${error.runtimeType}');
  } on StateError catch (error) {
    debugPrint('Readora Firebase configuration: ${error.message}');
  }
  runApp(
    ProviderScope(
      overrides: [firebaseEnabledProvider.overrideWithValue(configured)],
      child: const App(),
    ),
  );
}
