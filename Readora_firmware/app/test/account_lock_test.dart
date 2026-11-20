import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:just_audio/just_audio.dart';
import 'package:readora/app/app.dart';
import 'package:readora/app/router.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/data/user_repository.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/auth/application/auth_actions.dart';
import 'package:readora/features/auth/application/preview_session.dart';
import 'package:readora/features/audio/application/audio_controller.dart';
import 'package:readora/features/audio/domain/audio_book_data.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/sessions/domain/reading_session.dart';

final giaBao = AppUser(
  uid: 'gia-bao',
  displayName: 'Gia Bảo',
  email: 'giabao@example.com',
  role: UserRole.user,
  status: UserStatus.locked,
  statusReason: 'Spam đơn bookmark',
  lastActiveAt: DateTime.now().subtract(const Duration(days: 12)),
  stats: UserStats(totalBooks: 3, totalReadingSec: 7200),
  settings: UserSettings(),
);
final minhKhang = AppUser(
  uid: 'minh-khang',
  displayName: 'Minh Khang',
  email: 'minhkhang@example.com',
  role: UserRole.user,
  status: UserStatus.active,
  lastActiveAt: DateTime.now().subtract(const Duration(days: 1)),
  stats: UserStats(totalBooks: 14, totalReadingSec: 147600),
  settings: UserSettings(),
);

class DemoUsers implements UserRepository {
  DemoUsers(this.user);
  final AppUser user;
  (String, String, UserStatus?, String?)? change;

  @override
  Future<void> administer(
    String actor,
    String uid, {
    UserRole? role,
    UserStatus? status,
    String? reason,
  }) async {
    change = (actor, uid, status, reason);
  }

  @override
  Stream<AppUser?> watch(String uid) => Stream.value(user);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const phase = String.fromEnvironment('AUTH_CAPTURE');
Future<void> capture(WidgetTester tester, GlobalKey key, String file) async {
  if (phase.isEmpty) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('build/account-lock-review/$phase/$file.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    if (phase.isEmpty) return;
    final fonts =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final font in fonts) {
      final loader = FontLoader(font['family'] as String);
      for (final entry in font['fonts'] as List) {
        loader.addFont(rootBundle.load(entry['asset'] as String));
      }
      await loader.load();
    }
  });
  for (final scenario in ['C06', 'A03', 'A03-lock']) {
    testWidgets('$scenario matches its account state', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
      tester.view.viewPadding = const FakeViewPadding(top: 28, bottom: 16);
      addTearDown(tester.view.reset);
      final lockedScreen = scenario == 'C06';
      final target = scenario == 'A03-lock' ? minhKhang : giaBao;
      final repository = DemoUsers(target);
      final scope = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue(
            lockedScreen ? target.uid : 'admin',
          ),
          currentUserProvider.overrideWith(
            (_) => Stream.value(lockedScreen ? target : null),
          ),
          appAccessProvider.overrideWithValue(
            lockedScreen ? AppAccess.locked : AppAccess.admin,
          ),
          isAdminProvider.overrideWithValue(!lockedScreen),
          userRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(scope.dispose);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: UncontrolledProviderScope(
            container: scope,
            child: const App(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (lockedScreen) {
        expect(find.text(giaBao.statusReason!), findsOneWidget);
        expect(find.text(giaBao.email), findsOneWidget);
      } else {
        scope.read(routerProvider).go('/admin/users/${target.uid}');
        await tester.pumpAndSettle();
        expect(find.text(target.displayName), findsOneWidget);
        if (scenario == 'A03-lock') {
          await tester.tap(find.text(AppStrings.adminUserLock));
          await tester.pumpAndSettle();
          expect(
            find.text(AppStrings.adminUserLockWarning(target.displayName)),
            findsOneWidget,
          );
        } else {
          expect(find.text(AppStrings.adminUserUnlock), findsOneWidget);
        }
      }
      await capture(tester, key, scenario);
      if (scenario == 'A03-lock') {
        final submit = find
            .widgetWithText(FilledButton, AppStrings.adminUserLock)
            .last;
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        expect(tester.widget<FilledButton>(submit).onPressed, isNull);
        await tester.enterText(find.byType(TextField), 'Spam đơn bookmark');
        await tester.pumpAndSettle();
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(repository.change, (
          'admin',
          minhKhang.uid,
          UserStatus.locked,
          'Spam đơn bookmark',
        ));
      }
      if (scenario == 'A03') {
        await tester.tap(find.text(AppStrings.adminUserUnlock));
        await tester.pumpAndSettle();
        expect(repository.change, (
          'admin',
          giaBao.uid,
          UserStatus.active,
          null,
        ));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  for (final action in [
    'lock',
    'sign out',
    'switch account',
    'lock while starting',
  ]) {
    testWidgets('account $action releases the original audio player', (
      tester,
    ) async {
      final players = <_LifecyclePlayer>[];
      final sessions = _PendingSessions();
      final scope = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWith((ref) => ref.watch(_demoUidProvider)),
          currentUserProvider.overrideWith((ref) {
            final access = ref.watch(appAccessProvider);
            return Stream.value(access == AppAccess.locked ? giaBao : null);
          }),
          audioPlayerFactoryProvider.overrideWithValue(() {
            final player = _LifecyclePlayer();
            players.add(player);
            return player;
          }),
          sessionsRepositoryProvider.overrideWithValue(sessions),
        ],
      );
      addTearDown(scope.dispose);
      final preview = scope.read(previewSessionProvider.notifier);
      preview.select(PreviewSession.reader);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: scope, child: const App()),
      );
      await tester.pumpAndSettle();
      final controller = scope.read(audioControllerProvider);
      await controller.open(_audioBook);
      final player = players.single;
      player.isPlaying = action != 'lock while starting';
      final pending = action == 'lock while starting'
          ? controller.toggle()
          : null;

      switch (action) {
        case 'lock':
        case 'lock while starting':
          preview.select(PreviewSession.locked);
        case 'sign out':
          await scope.read(authActionsProvider).signOut();
        case 'switch account':
          scope.read(_demoUidProvider.notifier).switchAccount();
      }
      await tester.pumpAndSettle();
      if (pending != null) {
        sessions.start.complete(
          ReadingSession(
            id: 'session-a',
            bookId: _audioBook.id,
            bookTitle: _audioBook.title,
            startedAt: DateTime(2026, 11, 19),
            localDate: '2026-11-19',
            trigger: SessionTrigger.player,
            kind: SessionKind.listen,
            pauses: const [],
          ),
        );
        await pending;
      }
      expect(player.released, isTrue);
      expect(player.isPlaying, isFalse);
      expect(player.playCalls, 0);
      expect(controller.book, isNull);
      await controller.toggle();
      if (action.startsWith('lock')) {
        expect(find.text(giaBao.statusReason!), findsOneWidget);
        await tester.tap(find.text(AppStrings.signOut));
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.lockedTitle), findsNothing);
      }
      if (action == 'switch account') {
        final newController = scope.read(audioControllerProvider);
        expect(newController, isNot(same(controller)));
        expect(newController.book, isNull);
        expect(players, hasLength(2));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }
}

final _demoUidProvider = NotifierProvider<_DemoUid, String>(_DemoUid.new);

class _DemoUid extends Notifier<String> {
  @override
  String build() => 'account-a';
  void switchAccount() => state = 'account-b';
}

const _audioBook = Book(
  'audio-a',
  BookDraft(
    title: 'Đêm trắng',
    authors: ['Fyodor Dostoevsky'],
    format: BookFormat.audio,
    audio: AudioBookData(
      source: 'librivox',
      tracks: [
        AudioTrack(title: 'First Night', url: 'https://example.test/first.mp3'),
      ],
    ),
  ),
  BookStatus.reading,
);

class _PendingSessions implements SessionsRepository {
  final start = Completer<ReadingSession>();

  @override
  Future<ReadingSession> startListen({
    required Book book,
    required int track,
    required int positionSec,
  }) => start.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LifecyclePlayer implements AudioPlayer {
  @override
  Stream<bool> get playingStream => const Stream.empty();
  bool released = false;
  bool isPlaying = false;
  int playCalls = 0;
  @override
  bool get playing => isPlaying;

  @override
  Stream<PositionDiscontinuity> get positionDiscontinuityStream =>
      const Stream.empty();

  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();

  @override
  List<AudioSource> audioSources = [];

  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    this.audioSources = audioSources;
    return null;
  }

  @override
  int get currentIndex => 0;

  @override
  Duration get position => Duration.zero;

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> play() async {
    playCalls++;
    isPlaying = true;
  }

  @override
  Future<void> dispose() async {
    released = true;
    isPlaying = false;
    audioSources = [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
