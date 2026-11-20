enum TagSource { self, stock, order }

enum TagStatus { active, revoked }

class BookmarkTag {
  const BookmarkTag({
    required this.id,
    required this.source,
    required this.status,
    this.ownerUid,
    this.bookId,
    this.bookTitle,
    this.label,
    this.orderId,
    this.tagUid,
    this.createdAt,
    this.claimedAt,
  });

  final String id;
  final String? ownerUid, bookId, bookTitle, label, orderId, tagUid;
  final TagSource source;
  final TagStatus status;
  final DateTime? createdAt, claimedAt;

  DateTime? get acquiredAt =>
      source == TagSource.stock ? claimedAt ?? createdAt : createdAt;
}
