import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final firebaseEnabledProvider = Provider<bool>((_) => false);

abstract final class FirebaseSetup {
  static const emulator = bool.fromEnvironment('READORA_FIREBASE_EMULATOR');
  static const _host = String.fromEnvironment(
    'READORA_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );
  static Uri demoSeedUri(String action) =>
      Uri(scheme: 'http', host: _host, port: 8762, path: '/demo/$action');

  static const _apiKey = String.fromEnvironment('READORA_FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('READORA_FIREBASE_APP_ID');
  static const _project = String.fromEnvironment('READORA_FIREBASE_PROJECT_ID');
  static const _sender = String.fromEnvironment('READORA_FIREBASE_SENDER_ID');
  static const googleClientId = String.fromEnvironment(
    'READORA_GOOGLE_CLIENT_ID',
  );
  static const requested =
      emulator ||
      _project != '' ||
      _appId != '' ||
      _apiKey != '' ||
      _sender != '';

  static Future<bool> initialize() async {
    if (!requested) return false;
    if (emulator && kReleaseMode) {
      throw StateError('Emulator requires a debug build.');
    }
    if (!emulator &&
        [_apiKey, _appId, _project, _sender].any((value) => value.isEmpty)) {
      throw StateError('Firebase configuration is incomplete.');
    }
    await Firebase.initializeApp(
      options: emulator
          ? const FirebaseOptions(
              apiKey: 'demo-readora-api-key',
              appId: '1:123456789:android:1234567890abcdef',
              messagingSenderId: '123456789',
              projectId: 'demo-readora',
            )
          : const FirebaseOptions(
              apiKey: _apiKey,
              appId: _appId,
              messagingSenderId: _sender,
              projectId: _project,
            ),
    );
    if (emulator) {
      await FirebaseAuth.instance.useAuthEmulator(
        _host,
        9099,
        automaticHostMapping: false,
      );

      FirebaseFirestore.instance.useFirestoreEmulator(
        _host,
        8080,
        automaticHostMapping: false,
      );
    }
    return true;
  }
}
