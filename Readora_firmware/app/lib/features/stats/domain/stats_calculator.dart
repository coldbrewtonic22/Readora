import '../../books/domain/book.dart';

Iterable<Book> finishedBooksInYear(Iterable<Book> books, int year) =>
    books.where(
      (book) =>
          book.status == BookStatus.finished &&
          book.finishedAt?.toLocal().year == year,
    );

Map<String, int> genreDistribution(List<Book> books, int year) {
  final counts = <String, int>{};
  for (final book in finishedBooksInYear(books, year)) {
    for (final genre in book.draft.genreIds.toSet()) {
      counts.update(genre, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  return counts;
}

Map<int, int> ratingDistribution(List<Book> books, int year) {
  final counts = {for (var rating = 1; rating <= 5; rating++) rating: 0};
  for (final book in finishedBooksInYear(books, year)) {
    final rating = book.rating;
    if (rating != null && counts.containsKey(rating)) {
      counts.update(rating, (count) => count + 1);
    }
  }
  return counts;
}
