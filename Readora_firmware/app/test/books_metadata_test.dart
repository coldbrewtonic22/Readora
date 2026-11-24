import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/features/books/data/books_repository.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/book_visuals.dart';
import 'package:readora/features/entries/data/entries_repository.dart';

void main() {
  testWidgets('Fallback cover wraps at word boundaries and shows the author', (
    tester,
  ) async {
    const title = 'Aristotle và Dante';
    const book = BookDraft(title: title, authors: ['Benjamin Alire Sáenz']);
    const longWord = BookDraft(title: 'Supercalifragilisticexpialidocious');
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            BookCover(book, width: 120, height: 180),
            BookCover(book, width: 40, height: 60),
            BookCover(longWord, width: 72, height: 108),
          ],
        ),
      ),
    );
    final titleWidget = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.data?.replaceAll('\n', ' ') == title,
      ),
    );
    expect(titleWidget.data!.split('\n').length, lessThanOrEqualTo(4));
    expect(titleWidget.overflow, isNot(TextOverflow.ellipsis));
    expect(find.text('Benjamin Alire Sáenz'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('S'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('adding or editing a book preserves explicit reading dates', () async {
    final repo = PreviewBooksRepository();
    addTearDown(repo.dispose);
    final start = DateTime(2025, 3, 1);
    final end = DateTime(2025, 3, 9);
    final id = await repo.create(
      BookDraft(
        title: 'Book',
        readingDates: (status: BookStatus.finished, start: start, end: end),
      ),
      status: BookStatus.finished,
    );
    expect((await repo.getById(id))?.finishedAt, end);
    await repo.updateMetadata(id, const BookDraft(title: 'Edited title'));
    expect((await repo.getById(id))?.startedAt, start);
    await repo.updateMetadata(
      id,
      BookDraft(
        title: 'Edited status',
        readingDates: (status: BookStatus.reading, start: start, end: null),
      ),
    );
    expect((await repo.getById(id))?.finishedAt, isNull);
    expect((await repo.getById(id))?.startedAt, start);
  });
  test('reading dates survive a reversal and cannot be out of order', () async {
    final repo = PreviewBooksRepository();
    addTearDown(repo.dispose);
    final id = await repo.create(
      const BookDraft(title: 'Book', pageCount: 250),
    );
    final begin = DateTime(2026, 1, 2);
    final end = DateTime(2026, 1, 5);
    await repo.updatePage(id, 80);
    await repo.updateReadingStatus(id, BookStatus.finished, begin, end);
    expect((await repo.getById(id))?.finishedAt, end);
    await expectLater(
      repo.updateReadingStatus(
        id,
        BookStatus.finished,
        begin,
        DateTime(2026, 1),
      ),
      throwsException,
    );
    await expectLater(repo.finish(id, DateTime(2026, 1)), throwsException);
    await repo.updateReadingStatus(id, BookStatus.want, begin, null);
    final reversed = (await repo.getById(id))!;
    expect(reversed.status, BookStatus.want);
    expect(reversed.currentPage, 80);
    expect(reversed.startedAt, begin);
    expect(reversed.finishedAt, isNull);
    await repo.delete(id);
    expect(await repo.getById(id), isNull);
  });

  test('note labels trim whitespace, normalize Unicode and deduplicate', () {
    expect(normalizedEntryTags(['  Đọc lại ', 'đọc lại', '', 'Ghi chú']), [
      'Đọc lại',
      'Ghi chú',
    ]);
    expect(
      () => normalizedEntryTags([List.filled(41, 'a').join()]),
      throwsException,
    );
  });
  test('metadata edits preserve progress, rating and completion', () async {
    final repo = PreviewBooksRepository();
    addTearDown(repo.dispose);
    final id = await repo.create(
      const BookDraft(title: 'Sách', pageCount: 200),
    );
    await repo.updatePage(id, 123);
    await repo.finish(id, DateTime(2026, 11, 1), rating: 5);
    await repo.updateMetadata(
      id,
      const BookDraft(title: 'Sách đã sửa', pageCount: 300),
    );
    final book = await repo.getById(id);
    expect(book!.title, 'Sách đã sửa');
    expect(book.currentPage, 123);
    expect(book.rating, 5);
    expect(book.status, BookStatus.finished);
    expect(book.finishedAt, DateTime(2026, 11, 1));
    await expectLater(
      repo.updateMetadata(id, const BookDraft(title: 'Sách', pageCount: 100)),
      throwsException,
    );
    await expectLater(repo.updatePage(id, -1), throwsException);
    expect((await repo.getById(id))!.currentPage, 123);
  });
  test(
    'metadata edits reject a duplicate ISBN while retaining the original',
    () async {
      final repo = PreviewBooksRepository();
      addTearDown(repo.dispose);
      final id = await repo.create(
        const BookDraft(title: 'Một', isbn13: '9781627790369'),
      );
      final other = await repo.create(const BookDraft(title: 'Hai'));
      await expectLater(
        repo.updateMetadata(
          other,
          const BookDraft(title: 'Hai sửa', isbn13: '9781627790369'),
        ),
        throwsException,
      );
      expect((await repo.getById(other))!.title, 'Hai');
      expect((await repo.getById(id))!.title, 'Một');
    },
  );
}
