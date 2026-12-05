import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/social/data/community_repository.dart';
import 'package:readora/features/social/domain/community.dart';
import 'package:readora/features/social/presentation/community_screens.dart';
import 'package:readora/features/social/presentation/story_screen.dart';

class _CommunityRepository extends Fake implements CommunityRepository {
  @override
  String get uid => 'reader';

  final profile = StreamController<CommunityProfile?>.broadcast();
  final searches = <String>[];
  final posts = <(CommunityContent, CommunityVisibility, String)>[];

  @override
  Stream<CommunityProfile?> watchProfile(String _) => profile.stream;

  @override
  Stream<List<CommunityPost>> watchPosts({
    String? authorId,
    bool followers = false,
  }) => Stream.value([]);

  @override
  Future<List<CommunityProfile>> findProfiles(String query) async {
    searches.add(query);
    return [const CommunityProfile('other', 'loctt', 'Tiến Lộc', '')];
  }

  @override
  Future<String> publish(
    CommunityContent content,
    CommunityVisibility visibility,
    String text,
  ) async {
    posts.add((content, visibility, text));
    return 'post';
  }
}

const _authorId = 'author-uid';
const _book = Book('book', BookDraft(title: 'Đêm trắng'), BookStatus.reading);
final _oldPost = CommunityPost(
  id: 'first',
  authorId: _authorId,
  authorName: 'Tiến Lộc',
  content: CommunityContent.book(_book),
  visibility: CommunityVisibility.public,
  bookKey: 'qa-book',
  bookDraft: _book.draft,
);

class _RenameRepository extends _CommunityRepository {
  _RenameRepository(this.viewer);

  final String viewer;
  var save = Completer<String>();
  var saveCalls = 0;

  @override
  Future<String> saveBook(String postId) {
    expect(postId, _oldPost.id);
    saveCalls++;
    return save.future;
  }

  @override
  String get uid => viewer;

  CommunityProfile current = const CommunityProfile(
    _authorId,
    'loctt',
    'Tiến Lộc',
    '',
  );

  @override
  Stream<CommunityProfile?> watchProfile(String userId) async* {
    if (userId != _authorId) return;
    yield current;
    yield* profile.stream;
  }

  @override
  Stream<List<CommunityPost>> watchPosts({
    String? authorId,
    bool followers = false,
  }) => Stream.value(followers ? [] : [_oldPost]);

  @override
  Stream<CommunityPost?> watchPost(String id) => switch (id) {
    'first' => Stream.value(_oldPost),
    'denied' => Stream.error(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    ),
    _ => Stream.value(null),
  };

  @override
  Stream<bool> watchFollow(String userId) => Stream.value(false);

  @override
  Stream<bool> watchLike(String id) => Stream.value(false);

  @override
  Stream<List<({String author, String text})>> watchComments(String id) =>
      Stream.value([]);
}

void main() {
  testWidgets(
    'adding a shared book keeps the post open and prevents repeat taps',
    (tester) async {
      final repository = _RenameRepository('other-user');
      addTearDown(repository.profile.close);
      final library = StreamController<List<Book>>();
      addTearDown(library.close);
      final router = GoRouter(
        initialLocation: '/post',
        routes: [
          GoRoute(
            path: '/post',
            builder: (_, _) => const CommunityPostScreen(id: 'first'),
          ),
          GoRoute(
            path: '/books/:id',
            builder: (_, _) => const Text('Library route'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            communityRepositoryProvider.overrideWithValue(repository),
            booksStreamProvider.overrideWith((ref) => library.stream),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final add = find.text(AppStrings.communityAddBook);
      await tester.tap(add);
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 1);
      expect(find.text(AppStrings.communityBookSaving), findsOneWidget);
      repository.save.completeError(const FormatException());
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.communityError), findsOneWidget);
      repository.save = Completer<String>();
      await tester.tap(add);
      repository.save.complete('shared_qa-book');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/post');
      expect(find.text(AppStrings.communityBookSaved), findsOneWidget);
      expect(find.text(AppStrings.communityBookInLibrary), findsOneWidget);
      expect(find.text(AppStrings.communityPostTitle), findsOneWidget);
      expect(repository.saveCalls, 2);
    },
  );

  testWidgets(
    'the current author identity is shared across feed, profile and post',
    (tester) async {
      final owner = _RenameRepository(_authorId);
      addTearDown(owner.profile.close);
      final viewer = _RenameRepository('other-user');
      addTearDown(viewer.profile.close);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const CommunityScreen()),
          GoRoute(
            path: '/community/u/:uid',
            builder: (_, state) =>
                CommunityProfileScreen(uid: state.pathParameters['uid']!),
          ),
          GoRoute(
            path: '/community/p/:id',
            builder: (_, state) =>
                CommunityPostScreen(id: state.pathParameters['id']!),
          ),
        ],
      );
      addTearDown(router.dispose);
      Future<void> open(_RenameRepository repository) => tester.pumpWidget(
        ProviderScope(
          key: ValueKey(repository.uid),
          overrides: [
            communityRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await open(owner);
      await tester.pumpAndSettle();
      expect(find.text('TL'), findsOneWidget);
      owner.current = const CommunityProfile(
        _authorId,
        'loctt',
        'Zahabard',
        '',
      );
      owner.profile.add(owner.current);
      await tester.pumpAndSettle();
      expect(find.text('Tiến Lộc'), findsNothing);
      expect(find.text('Z'), findsOneWidget);
      await tester.tap(find.text('Zahabard'));
      await tester.pumpAndSettle();
      expect(router.state.pathParameters['uid'], _authorId);
      expect(find.text('Tiến Lộc'), findsNothing);
      expect(find.text('Zahabard'), findsNWidgets(2));
      viewer.current = owner.current;
      router.go('/community/p/first');
      await open(viewer);
      await tester.pumpAndSettle();
      expect(find.text('Zahabard'), findsOneWidget);
      expect(find.text('Z'), findsOneWidget);
      router.go('/community/p/missing');
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.communityRemoved), findsOneWidget);
      router.go('/community/p/denied');
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.communityDenied), findsOneWidget);
    },
  );

  testWidgets('book story switches modes and requires text for text export', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          entriesStreamProvider.overrideWith((ref) => Stream.value([])),
        ],
        child: MaterialApp(
          home: StoryScreen(content: CommunityContent.book(_book)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void expectExportButtons({required bool enabled}) {
      for (final label in [AppStrings.storyInstagram, AppStrings.storySave]) {
        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, label),
        );
        expect(button.onPressed != null, enabled);
      }
    }

    expectExportButtons(enabled: true);
    await tester.tap(find.text(AppStrings.storyText));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.storyNoExcerpt), findsOneWidget);
    expectExportButtons(enabled: false);
    await tester.tap(find.text(AppStrings.storyAddExcerpt));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cảm nghĩ về cuốn sách.');
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.v2Confirm));
    await tester.pumpAndSettle();
    expect(find.text('Cảm nghĩ về cuốn sách.'), findsOneWidget);
    expectExportButtons(enabled: true);
    await tester.tap(find.text(AppStrings.storyCover));
    await tester.pumpAndSettle();
    expect(find.text('Cảm nghĩ về cuốn sách.'), findsNothing);
    await tester.tap(find.text(AppStrings.storyText));
    await tester.pumpAndSettle();
    expect(find.text('Cảm nghĩ về cuốn sách.'), findsOneWidget);
  });

  testWidgets('book story previews a saved excerpt from that book', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Entry quote(String bookId, String text) => Entry(
      id: bookId,
      draft: EntryDraft(type: EntryType.quote, bookId: bookId, content: text),
      bookTitle: _book.draft.title,
      bookAuthors: const [],
      bookFormat: _book.draft.format.name,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      favorite: false,
      tags: const [],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          entriesStreamProvider.overrideWith(
            (ref) => Stream.value([
              quote('other-book', 'Trích đoạn của sách khác.'),
              quote(_book.id, 'Trích đoạn đã lưu.'),
            ]),
          ),
        ],
        child: MaterialApp(
          home: StoryScreen(content: CommunityContent.book(_book)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.storyText));
    await tester.pumpAndSettle();
    expect(find.text('Trích đoạn đã lưu.'), findsOneWidget);
    expect(find.text('Trích đoạn của sách khác.'), findsNothing);
    expect(find.text(AppStrings.storyChooseExcerpt), findsOneWidget);
  });

  testWidgets('publishing a book waits only for the repository write', (
    tester,
  ) async {
    final repository = _CommunityRepository();
    addTearDown(repository.profile.close);
    final book = Book(
      'ebook',
      const BookDraft(title: 'Thiết bị nhúng', format: BookFormat.ebook),
      BookStatus.want,
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              CommunityShareScreen(content: CommunityContent.book(book)),
        ),
        GoRoute(
          path: '/community/p/:id',
          builder: (_, state) =>
              Scaffold(body: Text(state.pathParameters['id']!)),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [communityRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.communityPost),
    );
    await tester.pumpAndSettle();
    expect(repository.posts, isEmpty);
    await tester.tap(find.text(AppStrings.communityChooseAudience));
    await tester.pumpAndSettle();
    expect(repository.posts, isEmpty);
    await tester.tap(find.text(AppStrings.communityPostPublic));
    await tester.pumpAndSettle();

    expect(repository.posts.single.$1.book, same(book));
    expect(repository.posts.single.$2, CommunityVisibility.public);
    expect(repository.posts.single.$3, isEmpty);
    expect(find.text('post'), findsOneWidget);
  });

  testWidgets('typing a display name starts search without submitting', (
    tester,
  ) async {
    final repository = _CommunityRepository();
    addTearDown(repository.profile.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [communityRepositoryProvider.overrideWithValue(repository)],
        child: const MaterialApp(home: CommunityScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tiến Lộc');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(repository.searches, ['Tiến Lộc']);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Tiến Lộc'),
      ),
      findsOneWidget,
    );
    expect(find.text('@loctt'), findsOneWidget);
    expect(find.text(AppStrings.communityEmpty), findsNothing);
  });
}
