import '../../books/domain/book.dart';

enum CommunityVisibility { public, followers }

enum CommunityPostKind { book, quote, reflection }

class CommunityContent {
  const CommunityContent({
    required this.kind,
    required this.title,
    required this.authors,
    required this.text,
    this.book,
  });

  factory CommunityContent.book(Book book) => CommunityContent(
    kind: CommunityPostKind.book,
    title: book.title,
    authors: book.authors,
    text: '',
    book: book,
  );

  final CommunityPostKind kind;
  final String title;
  final List<String> authors;
  final String text;
  final Book? book;
}

class CommunityProfile {
  const CommunityProfile(this.uid, this.handle, this.name, this.bio);

  final String uid;
  final String handle;
  final String name;
  final String bio;
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.content,
    required this.visibility,
    this.bookKey,
    this.bookDraft,
  });

  final String id;
  final String authorId;
  final String authorName;
  final CommunityContent content;
  final CommunityVisibility visibility;
  final String? bookKey;

  String? get sharedLibraryId => bookKey == null ? null : 'shared_$bookKey';
  final BookDraft? bookDraft;
}
