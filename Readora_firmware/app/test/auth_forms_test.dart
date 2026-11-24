import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/app/theme/app_theme.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_actions.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/auth/presentation/auth_screens.dart';

class _TestAuthActions extends AuthActions {
  _TestAuthActions(super.ref);
  String? resetFor, adminEmail;
  Future<void>? adminResponse;

  @override
  Future<void> signInAsAdmin(String email, String password) async {
    adminEmail = email;
    await adminResponse;
  }

  bool attemptedRegistration = false;

  @override
  Future<void> resetPassword(String email) async {
    resetFor = email;
  }

  @override
  Future<void> register(String name, String email, String password) async {
    attemptedRegistration = true;
  }
}

void main() {
  testWidgets('Splash shows the Readora mark during account loading', (
    tester,
  ) async {
    final profile = StreamController<AppUser?>();
    final frame = GlobalKey();
    const capture = bool.fromEnvironment('CAPTURE_TOTAL_AUDIT');
    if (capture) {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
      tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        for (final (family, file) in [
          ('Be Vietnam Pro', 'BeVietnamPro-Regular.ttf'),
          ('Literata', 'Literata.ttf'),
        ]) {
          final loader = FontLoader(family)
            ..addFont(rootBundle.load('assets/fonts/$file'));
          await loader.load();
        }
      });
    }
    await tester.runAsync(() async {
      final ring = await const SvgAssetLoader('assets/figma/splash-ring.svg')
          .loadBytes(null);
      expect(ring.lengthInBytes, greaterThan(0));
    });
    addTearDown(profile.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appAccessProvider.overrideWithValue(AppAccess.loading),
          currentUserProvider.overrideWith((_) => profile.stream),
        ],
        child: RepaintBoundary(
          key: frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: const AuthLoadingScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(AppStrings.appName), findsOneWidget);
    expect(find.text(AppStrings.tagline), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    if (capture) {
      await tester.runAsync(() async {
        final boundary =
            frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('build/total-qa/after/C01.png')
            .writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
    }
  });

  late _TestAuthActions actions;
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authActionsProvider.overrideWith(
            (ref) => actions = _TestAuthActions(ref),
          ),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Registration rejects mismatched passwords before contacting auth',
    (tester) async {
      await open(tester);
      final link = find.text(AppStrings.createAccount);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      for (final entry in [
        'Lan Chi',
        'lan@example.com',
        'Reading123',
        'Reading234',
      ].indexed) {
        final field = fields.at(entry.$1);
        await tester.ensureVisible(field);
        await tester.enterText(field, entry.$2);
      }
      final submit = find.widgetWithText(
        FilledButton,
        AppStrings.createAccount,
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.passwordMismatch), findsOneWidget);
      expect(actions.attemptedRegistration, isFalse);
    },
  );

  testWidgets('Admin login rejects a reader and keeps the form open', (
    tester,
  ) async {
    await open(tester);
    final entry = find.text(AppStrings.adminSignIn);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.createAccount), findsNothing);
    expect(find.text(AppStrings.signInGoogle), findsNothing);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, '  reader@example.test  ');
    await tester.enterText(fields.last, 'Reader123');
    final check = Completer<void>();
    actions.adminResponse = check.future;
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.signIn));
    await tester.pump();
    expect(actions.adminEmail, 'reader@example.test');
    final busyButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, AppStrings.adminSignInChecking),
    );
    expect(busyButton.onPressed, isNull);

    check.completeError(const AppException(AppStrings.adminAccessRequired));
    await tester.pumpAndSettle();
    expect(find.text('Tài khoản chưa được cấp quyền quản trị'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, AppStrings.signIn),
      findsOneWidget,
    );
  });

  testWidgets('Password reset from admin login returns to the admin form', (
    tester,
  ) async {
    await open(tester);
    final entry = find.text(AppStrings.adminSignIn);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final forgot = find.text(AppStrings.forgotPassword);
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'admin@example.test');
    await tester.tap(find.text(AppStrings.sendLink));
    await tester.pumpAndSettle();
    expect(actions.resetFor, 'admin@example.test');
    await tester.tap(find.text(AppStrings.backToSignIn));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.adminSignIn), findsOneWidget);
    expect(find.text(AppStrings.createAccount), findsNothing);
  });

  testWidgets('Reader cannot open an Admin route directly', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appAccessProvider.overrideWithValue(AppAccess.reader)],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    final router = container.read(routerProvider);
    router.go('/admin/users');
    await tester.pumpAndSettle();
    expect(router.state.matchedLocation, '/home');
  });

  testWidgets('Password reset shows a neutral confirmation and can resend', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text(AppStrings.forgotPassword));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField),
      '  absent@example.com  ',
    );
    await tester.tap(find.text(AppStrings.sendLink));
    await tester.pumpAndSettle();
    expect(actions.resetFor, 'absent@example.com');
    expect(
      find.text(AppStrings.resetSent('absent@example.com')),
      findsOneWidget,
    );
    await tester.tap(find.text(AppStrings.resendLink));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
