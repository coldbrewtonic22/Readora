enum TagOrderStatus { pending, processing, shipped, completed, cancelled }

class TagOrderItem {
  const TagOrderItem({
    this.bookId,
    this.bookTitle,
    this.tagId,
    this.isImplicit = false,
  });
  final bool isImplicit;
  final String? bookId, bookTitle, tagId;
  bool get isBlank => bookId == null && bookTitle == null;
}

class TagOrderEvent {
  const TagOrderEvent(this.status, this.at, this.reason, {this.by});
  final TagOrderStatus status;
  final DateTime? at;
  final String? reason, by;
}

class TagOrder {
  const TagOrder({
    required this.id,
    required this.code,
    required this.status,
    required this.items,
    required this.extraBlank,
    required this.history,
    required this.contactName,
    required this.contactPhone,
    required this.address,
    this.uid = '',
    this.userName = '',
    this.note,
    this.handledBy,
    this.createdAt,
  });
  final String id, code, uid, userName, contactName, contactPhone, address;
  final String? note, handledBy;
  final TagOrderStatus status;
  final List<TagOrderItem> items;
  final int extraBlank;
  final List<TagOrderEvent> history;
  final DateTime? createdAt;

  int get bookmarkCount => items.length;
}
