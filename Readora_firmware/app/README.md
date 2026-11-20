# Readora Android

This Android foundation uses Flutter, Riverpod, GoRouter and the Readora light and dark color tokens. Debug mode offers a local preview for reader, admin and locked accounts. The preview never authenticates an account or writes Firestore data.

## Develop on Windows

Open this folder in VS Code with the Flutter extension. The launch profile **Readora Android (bản thử)** runs the preview on a selected Android device. The project uses Android application ID `com.readora.app`, minimum API 26 and Java 17.

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter devices
flutter run --dart-define-from-file=env/dev.example.json
```

See [Firebase setup](firebase_auth_setup.md) for local authentication, Firestore rules and connecting the team project. Library, reading, and device integration are subsequent milestones. Read the requirements and module contracts in `../../docs/` before implementing them.

## APK và seed trên Windows

Bản QA ARM64 dùng khóa QA cục bộ qua `powershell -File tool/build-android-release.ps1`. Khi có project đích, chuẩn bị file SDK của Firebase và khóa ký theo [spec release](../../docs/spec/12-release.md). Công cụ nhập SDK kiểm tra OAuth của đúng project và SHA-1 Android. Công cụ build so lại SHA-1 của APK đã ký trước khi xuất bản nhóm.


Để dùng nút tạo dữ liệu ở U28, chạy Firebase Emulator project demo-readora theo cấu hình ../firebase. Tạo một tài khoản email/mật khẩu demo riêng và đăng nhập để app tạo hồ sơ. Chạy py -3 ../firebase/demo_seed_server.py --uid <UID-demo> trên máy chạy emulator. Android Emulator dùng 10.0.2.2. Với máy Android qua USB, chuyển tiếp cổng 9099, 8080 và 8762 qua adb reverse rồi build debug với host 127.0.0.1. U28 mở menu sau bảy lần chạm phiên bản, sau đó xác nhận hai lần. Helper chỉ lắng nghe loopback và dùng đúng UID của emulator.
