import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/core/services/nfc_service.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/presentation/onboarding_screen.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/nfc/application/tag_router.dart';

class _TestNfcService extends NfcService {
  final tags = StreamController<String>();
  @override
  Stream<String> launchTagIds() => tags.stream;
}

class _TestOnboarding extends OnboardingController {
  int completions = 0;

  @override
  bool? build() => false;

  @override
  Future<void> complete() async {
    completions++;
    state = true;
  }
}

void main() {
  Future<void> openApp(
    WidgetTester tester, {
    _TestNfcService? nfc,
    TagRoute? nfcResult,
    ReadingDevice? linkedDevice,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (nfcResult is Bound)
            booksStreamProvider.overrideWith(
              (_) => Stream.value([nfcResult.book]),
            ),
          if (linkedDevice != null)
            devicesProvider(false)
                .overrideWith((_) => Stream.value([linkedDevice])),
          if (nfc != null) nfcServiceProvider.overrideWithValue(nfc),
          if (nfcResult != null)
            tagRouteProvider('abcdef012345').overrideWith((_) => nfcResult),
        ],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    final preview = find.text(AppStrings.openDemo);
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
  }

  testWidgets('Reader tabs and reading entry can be opened', (tester) async {
    await openApp(tester);
    await tester.tap(find.text(AppStrings.continueAsReader));
    await tester.pumpAndSettle();
    expect(find.byTooltip(AppStrings.profileTitle), findsOneWidget);
    expect(find.text(AppStrings.homeStartLibrary), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, AppStrings.homeAddBook));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.homeAddBook), findsWidgets);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(AppStrings.read));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.readDescription), findsOneWidget);

    await tester.tap(find.text(AppStrings.openLibrary));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có cuốn nào ở đây'), findsOneWidget);
  });

  testWidgets('Reader can replay all introductions and return to Home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openApp(tester);
    await tester.tap(find.text(AppStrings.continueAsReader));
    await tester.pumpAndSettle();
    final replay = find.byTooltip(AppStrings.onboardingReplay);
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboardingLibrary), findsOneWidget);
    await tester.tap(find.text(AppStrings.ocrNext));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboardingNfc), findsOneWidget);
    await tester.tap(find.text(AppStrings.ocrNext));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboardingStats), findsOneWidget);
    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.onboardingClose),
    );
    await tester.pumpAndSettle();
    expect(replay, findsOneWidget);
    await tester.tap(replay);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.onboardingLibrary), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.library));
    await tester.pumpAndSettle();
    expect(find.text('Đang đọc 0'), findsOneWidget);
  });

  testWidgets('Sign-in replay preserves the form and first-run preference', (
    tester,
  ) async {
    final onboarding = _TestOnboarding();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingProvider.overrideWith(() => onboarding)],
        child: const App(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'reader@example.test',
    );
    await tester.tap(find.text(AppStrings.onboardingReplay));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.onboardingClose));
    await tester.pumpAndSettle();
    expect(find.text('reader@example.test'), findsOneWidget);
    expect(onboarding.completions, 0);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(App)),
    );
    container.read(routerProvider).go('/onboarding');
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.onboardingSkip));
    await tester.pumpAndSettle();
    expect(onboarding.completions, 1);
    expect(find.text(AppStrings.onboardingReplay), findsOneWidget);
  });

  testWidgets('Admin can switch to reading mode and return to admin', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openApp(tester);
    await tester.tap(find.text(AppStrings.continueAsAdmin));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.adminOverview), findsWidgets);

    final continueAsReader = find.text(AppStrings.continueAsReader);
    await tester.ensureVisible(continueAsReader);
    await tester.tap(continueAsReader);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(AppStrings.administration));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.adminOverview), findsWidgets);
  });

  testWidgets('Manual entry saves a book in the selected library tab', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await openApp(tester);
    await tester.tap(find.text(AppStrings.continueAsReader));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.library));
    await tester.pumpAndSettle();
    expect(find.text('Đang đọc 0'), findsOneWidget);

    await tester.tap(find.byTooltip('Thêm sách'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nhập tay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu sách'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập tên sách'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Một cuốn sách');
    await tester.tap(find.text('Lưu sách'));
    await tester.pumpAndSettle();
    expect(find.text('Muốn đọc 1'), findsOneWidget);
    expect(find.text('Một cuốn sách'), findsWidgets);
  });

  testWidgets(
    'External posts wait for sign-in and replace the current linked post',
    (tester) async {
      const channel = MethodChannel('readora/community');
      const codec = StandardMethodCodec();
      const cold = '01234567890123456789';
      const warm = 'abcdefghijklmnopqrstuvwxyz';
      const next = 'ABCDEFGHIJ0123456789';
      String? pending = cold;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'takePost');
        final result = pending;
        pending = null;
        return result;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await openApp(tester);
      final router = ProviderScope.containerOf(tester.element(find.byType(App)))
          .read(routerProvider);
      expect(router.state.matchedLocation, '/preview');
      await tester.tap(find.text(AppStrings.continueAsReader));
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/community/p/$cold');

      Future<void> send(String id) async {
        pending = id;
        await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(const MethodCall('postAvailable')),
          (_) {},
        );
        await tester.pumpAndSettle();
      }

      await send(warm);
      expect(router.state.matchedLocation, '/community/p/$cold');
      await send(next);
      expect(router.state.matchedLocation, '/community/p/$next');
      await send(next);
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/home');
    },
  );

  testWidgets(
    'NFC intent survives sign-in and foreground tags update the route',
    (tester) async {
      final nfc = _TestNfcService();
      addTearDown(() {
        unawaited(nfc.tags.close());
      });
      await openApp(tester, nfc: nfc);
      nfc.tags.add('test123');
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.nfcDemoTitle), findsNothing);

      await tester.tap(find.text(AppStrings.continueAsReader));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.nfcDemoResult('test123')), findsOneWidget);

      nfc.tags.add('invalid');
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.nfcDemoResult('test123')), findsOneWidget);

      nfc.tags.add('abcdef012345');
      await tester.pumpAndSettle();
      expect(
        find.text(AppStrings.nfcDemoResult('abcdef012345')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'A foreground bookmark opens its book with a linked reading corner',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final nfc = _TestNfcService();
      addTearDown(() {
        unawaited(nfc.tags.close());
      });
      await openApp(
        tester,
        nfc: nfc,
        linkedDevice: const ReadingDevice(
          'rd-abcdefghijkl',
          'Góc đọc thử',
          'reader',
          DevicesRepository.defaults,
          null,
        ),
        nfcResult: const Bound(
          Book(
            'paper-book',
            BookDraft(title: 'Anh em nhà Karamazov', pageCount: 980),
            BookStatus.reading,
            currentPage: 298,
          ),
          'Bookmark xanh',
        ),
      );
      await tester.tap(find.text(AppStrings.continueAsReader));
      await tester.pumpAndSettle();
      nfc.tags.add('abcdef012345');
      await tester.pumpAndSettle();
      expect(
        find.text(AppStrings.nfcReceivedWithLabel('Bookmark xanh')),
        findsOneWidget,
      );
      expect(find.text(AppStrings.nfcPage(298, 980)), findsOneWidget);
      expect(find.byTooltip(AppStrings.profileTitle), findsOneWidget);
      await tester.tap(find.text(AppStrings.nfcOpenBook));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.bookUpdatePage), findsOneWidget);
    },
  );

  testWidgets('Locked preview preserves the reason until sign out', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text(AppStrings.previewLocked));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.demoLockReason), findsOneWidget);

    await tester.tap(find.text(AppStrings.signOut));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.appName), findsOneWidget);
  });
}
