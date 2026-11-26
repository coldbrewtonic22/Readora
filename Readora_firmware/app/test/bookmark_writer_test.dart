import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readora/app/theme/app_theme.dart';
import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/services/nfc_service.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/nfc/application/tag_router.dart';
import 'package:readora/features/nfc/domain/bookmark_tag.dart';
import 'package:readora/features/nfc/presentation/owned_bookmarks_screen.dart';
import 'package:readora/features/nfc/presentation/write_bookmark_screen.dart';
import 'package:readora/features/nfc/application/bookmark_writer.dart';
import 'package:readora/features/nfc/data/bookmark_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryPreferences implements SharedPreferencesAsync {
  final values = <String, String>{};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WriterHardware extends NfcService {
  final identifiers = <String>[];
  final events = StreamController<void>.broadcast();
  Completer<String?>? scan;

  @override
  Stream<void> get writing => events.stream;

  @override
  Future<String?> writeReadoraTag(String tagId) async {
    identifiers.add(tagId);
    return scan == null ? '04112233445566' : await scan!.future;
  }
}

class _Registration implements BookmarkRepository {
  bool fail = true;
  final registrations = <String>[];

  @override
  Future<String?> registerWritten({
    required String id,
    required String uid,
    required String label,
    required String tagUid,
    String? bookId,
  }) async {
    registrations.add(id);
    if (fail) throw Exception('Network unavailable');
    return 'Sapiens';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Restoration implements BookmarkRepository {
  final tags = StreamController<List<BookmarkTag>>.broadcast();
  final restoredBy = <(String, String)>[];
  FirebaseException? failure;

  static const revoked = BookmarkTag(
    id: 'abcdef012345',
    source: TagSource.self,
    status: TagStatus.revoked,
    label: 'Bookmark 1',
  );

  @override
  Future<void> restore(String tagId, String uid) async {
    restoredBy.add((tagId, uid));
    final error = failure;
    if (error != null) throw error;
    tags.add([
      BookmarkTag(
        id: tagId,
        source: revoked.source,
        status: TagStatus.active,
        label: revoked.label,
        ownerUid: uid,
      ),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final (code, message) in [
    ('permission-denied', AppStrings.nfcRestorePermissionDenied),
    ('unavailable', AppStrings.nfcRestoreNetwork),
  ]) {
    test('U20 reports Firestore restoration error $code', () async {
      final error = FirebaseException(plugin: 'cloud_firestore', code: code);
      final repository = _Restoration()..failure = error;
      addTearDown(repository.tags.close);
      final actions = BookmarkActions(repository, 'owner');

      await expectLater(
        actions.restore(_Restoration.revoked.id),
        throwsA(
          isA<AppException>()
              .having((failure) => failure.message, 'message', message)
              .having((failure) => failure.code, 'code', code)
              .having((failure) => failure.cause, 'cause', error),
        ),
      );
    });
  }
  testWidgets('U20 restores the existing bookmark as unassigned', (
    tester,
  ) async {
    final repository = _Restoration();
    addTearDown(repository.tags.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ownedBookmarksProvider.overrideWith((_) => repository.tags.stream),
          bookmarkActionsProvider.overrideWithValue(
            BookmarkActions(repository, 'owner'),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OwnedBookmarksScreen(),
        ),
      ),
    );
    repository.tags.add([_Restoration.revoked]);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcRevokedShort), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.nfcManage('Bookmark 1')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcRevoke), findsNothing);
    await tester.tap(find.text(AppStrings.nfcRestore));
    await tester.pumpAndSettle();
    expect(repository.restoredBy, [('abcdef012345', 'owner')]);
    expect(find.text(AppStrings.nfcRevokedShort), findsNothing);
    expect(find.text(AppStrings.nfcUnboundShort), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.nfcManage('Bookmark 1')));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcChangeBook), findsOneWidget);
  });

  test('verified NFC draft survives a failed registration without rewriting the tag', () async {
    final preferences = _MemoryPreferences();
    final nfc = _WriterHardware();
    final repository = _Registration();
    BookmarkWriter writer(String uid) => BookmarkWriter(
      uid: uid,
      currentUid: () => uid,
      preferences: preferences,
      nfc: nfc,
      repository: repository,
    );

    final original = writer('owner');
    final draft = await original.prepare(
      label: 'Bookmark thử',
      bookId: 'paper-book',
    );
    expect(draft.id, matches(r'^[a-z0-9]{12}$'));
    await expectLater(original.complete(draft), throwsException);

    final restarted = writer('owner');
    final pending = await restarted.loadPending();
    expect(pending?.id, draft.id);
    expect(pending?.tagUid, '04112233445566');
    expect(await writer('other').loadPending(), isNull);

    repository.fail = false;
    expect(await restarted.complete(pending!), 'Sapiens');
    expect(nfc.identifiers, [draft.id]);
    expect(repository.registrations, [draft.id, draft.id]);
    expect(await restarted.loadPending(), isNull);
  });
  testWidgets('U21 shows the Figma art and success after a verified scan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final nfc = _WriterHardware()..scan = Completer<String?>();
    addTearDown(() {
      unawaited(nfc.events.close());
    });
    final repository = _Registration()..fail = false;
    final writer = BookmarkWriter(
      uid: 'owner',
      currentUid: () => 'owner',
      preferences: _MemoryPreferences(),
      nfc: nfc,
      repository: repository,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseEnabledProvider.overrideWithValue(true),
          nfcServiceProvider.overrideWithValue(nfc),
          bookmarkWriterProvider.overrideWithValue(writer),
          booksStreamProvider.overrideWith((_) => Stream.value([])),
          ownedBookmarksProvider.overrideWith((_) => Stream.value([])),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const WriteBookmarkScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.nfcNext));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcTapBlank), findsOneWidget);
    final waves = find.byType(SvgPicture);
    expect(waves, findsNWidgets(2));
    expect(tester.getSize(waves.at(0)), const Size(36, 36));
    expect(tester.getSize(waves.at(1)), const Size(60, 60));

    nfc.events.add(null);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcWriting), findsOneWidget);
    final phone = find.byType(SvgPicture);
    expect(tester.getSize(phone), const Size(112, 200));

    nfc.scan!.complete('04112233445566');
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.nfcWritten('Sapiens')), findsOneWidget);
  });
}
