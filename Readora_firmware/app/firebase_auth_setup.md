# Firebase Auth for Readora

The debug preview works without Firebase. Choose **Mở bản thử điều hướng** on the sign-in screen.

## Local Firebase development

In a new VS Code terminal, start the Firebase Auth and Firestore emulators in the sibling `firebase/` directory. Use the demo project and a local Java runtime.

```powershell
cd ..\firebase
firebase emulators:start --only auth,firestore --project demo-readora
```

From `app/`, launch an Android emulator build:

```powershell
flutter run --dart-define-from-file=env/emulator.example.json
```

The app uses `10.0.2.2` on Android Emulator. For a USB device use `adb reverse tcp:9099 tcp:9099` and `adb reverse tcp:8080 tcp:8080`, then set `READORA_EMULATOR_HOST=127.0.0.1` in a local copy of the example. Auth Emulator reset links are shown in its output or emulator UI. Native Google Sign-In requires a real Firebase project.

## Team Firebase project

Use the [release spec](../../docs/spec/12-release.md) for the target Firebase project, Rules and indexes, Google OAuth, and certificate verification. Generate the local Firebase release configuration from the Android SDK export after registering the team certificate. Flutter enables Google Sign-In when a Firebase project and Web OAuth ID are present.
