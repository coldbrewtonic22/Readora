import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/social/data/community_repository.dart';
import 'package:readora/features/social/domain/community.dart';
import 'package:readora/features/social/presentation/community_screens.dart';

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

void main() {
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
