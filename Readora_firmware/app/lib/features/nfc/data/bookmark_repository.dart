import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../books/domain/book.dart';
import '../domain/bookmark_tag.dart';

class BookmarkRepository {
  BookmarkRepository(this._db);

  final FirebaseFirestore _db;

  Future<String?> registerWritten({
    required String id,
    required String uid,
    required String label,
    required String tagUid,
    String? bookId,
  }) async {
    final tag = _tags.doc(id);
    final book = bookId == null
        ? null
        : _db.collection(FirestorePaths.books(uid)).doc(bookId);
    return _db.runTransaction((transaction) async {
      final previous = (await transaction.get(tag)).data();
      if (previous != null) {
        if (previous['ownerUid'] == uid &&
            previous['tagUid'] == tagUid &&
            previous['source'] == TagSource.self.name &&
            previous['status'] == TagStatus.active.name) {
          return previous['bookTitle'] as String?;
        }
        throw const AppException(AppStrings.nfcInvalid);
      }
      final selected = book == null
          ? null
          : (await transaction.get(book)).data();
      final title = selected?['title'];
      final linkBook =
          book != null &&
          title is String &&
          selected?['format'] == BookFormat.paper.name &&
          selected?['tagId'] == null;
      final now = FieldValue.serverTimestamp();
      transaction.set(tag, {
        'ownerUid': uid,
        'source': TagSource.self.name,
        'status': TagStatus.active.name,
        'bookId': linkBook ? bookId : null,
        'bookTitle': linkBook ? title : null,
        'label': label,
        'tagUid': tagUid,
        'createdBy': uid,
        'createdAt': now,
        'updatedAt': now,
      });
      if (linkBook) {
        transaction.update(book, {'tagId': id, 'updatedAt': now});
        return title;
      }
      return null;
    });
  }

  Stream<List<BookmarkTag>> watchStock() => _tags
      .where('source', isEqualTo: TagSource.stock.name)
      .snapshots()
      .map((snapshot) {
        final entries = snapshot.docs
            .map(_decode)
            .whereType<BookmarkTag>()
            .toList();
        entries.sort((left, right) {
          final a = left.acquiredAt?.millisecondsSinceEpoch ?? 0;
          final b = right.acquiredAt?.millisecondsSinceEpoch ?? 0;
          final order = b.compareTo(a);
          return order == 0 ? left.id.compareTo(right.id) : order;
        });
        return entries;
      });

  Future<void> registerStock({
    required String id,
    required String adminUid,
    required String tagUid,
  }) {
    final tag = _tags.doc(id);
    return _db.runTransaction((transaction) async {
      final previous = (await transaction.get(tag)).data();
      if (previous != null) {
        if (previous['source'] == TagSource.stock.name &&
            previous['tagUid'] == tagUid &&
            previous['createdBy'] == adminUid) {
          return;
        }
        throw const AppException(AppStrings.nfcInvalid);
      }
      final now = FieldValue.serverTimestamp();
      transaction.set(tag, {
        'source': TagSource.stock.name,
        'status': TagStatus.active.name,
        'ownerUid': null,
        'bookId': null,
        'bookTitle': null,
        'claimedAt': null,
        'tagUid': tagUid,
        'createdBy': adminUid,
        'createdAt': now,
        'updatedAt': now,
      });
    });
  }

  Future<void> claim(String tagId, String uid) async {
    final tag = _db.collection(FirestorePaths.tags).doc(tagId);
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(tag)).data();
      if (data == null ||
          data['source'] != TagSource.stock.name ||
          data['status'] != TagStatus.active.name) {
        throw const AppException(AppStrings.nfcInvalid);
      }
      if (data['ownerUid'] == uid) return;
      if (data['ownerUid'] != null) {
        throw const AppException(AppStrings.nfcForeign);
      }
      transaction.update(tag, {
        'ownerUid': uid,
        'claimedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> bind(String tagId, String uid, String bookId) async {
    final tags = _db.collection(FirestorePaths.tags);
    final books = _db.collection(FirestorePaths.books(uid));
    final tag = tags.doc(tagId);
    final book = books.doc(bookId);

    await _db.runTransaction((transaction) async {
      final tagData = (await transaction.get(tag)).data();
      if (tagData == null ||
          tagData['ownerUid'] != uid ||
          tagData['status'] != TagStatus.active.name) {
        throw const AppException(AppStrings.nfcBindUnavailable);
      }
      final bookData = (await transaction.get(book)).data();
      final title = bookData?['title'];
      if (title is! String || bookData?['format'] != BookFormat.paper.name) {
        throw const AppException(AppStrings.nfcPaperOnly);
      }

      final previousBookId = tagData['bookId'];
      DocumentReference<Map<String, dynamic>>? previousBook;
      if (previousBookId is String &&
          previousBookId.isNotEmpty &&
          !previousBookId.contains('/') &&
          previousBookId != bookId) {
        final reference = books.doc(previousBookId);
        final previous = (await transaction.get(reference)).data();
        if (previous?['tagId'] == tagId) previousBook = reference;
      }

      final previousTagId = bookData?['tagId'];
      DocumentReference<Map<String, dynamic>>? previousTag;
      if (previousTagId is String && previousTagId != tagId) {
        if (!_tagIdPattern.hasMatch(previousTagId)) {
          throw const AppException(AppStrings.nfcBindUnavailable);
        }
        final reference = tags.doc(previousTagId);
        final previous = (await transaction.get(reference)).data();
        if (previous != null && previous['bookId'] == bookId) {
          if (previous['ownerUid'] != uid ||
              previous['status'] != TagStatus.active.name) {
            throw const AppException(AppStrings.nfcBindUnavailable);
          }
          previousTag = reference;
        }
      }

      final now = FieldValue.serverTimestamp();
      if (previousBook != null) {
        transaction.update(previousBook, {'tagId': null, 'updatedAt': now});
      }
      if (previousTag != null) {
        transaction.update(previousTag, {
          'bookId': null,
          'bookTitle': null,
          'updatedAt': now,
        });
      }
      transaction.update(tag, {
        'bookId': bookId,
        'bookTitle': title,
        'updatedAt': now,
      });
      transaction.update(book, {'tagId': tagId, 'updatedAt': now});
    });
  }

  Stream<List<BookmarkTag>> watchOwned(String uid) =>
      _tags.where('ownerUid', isEqualTo: uid).snapshots().map((snapshot) {
        final tags = snapshot.docs
            .map(_decode)
            .whereType<BookmarkTag>()
            .toList();
        tags.sort((left, right) {
          final leftTime = left.acquiredAt?.millisecondsSinceEpoch ?? 0;
          final rightTime = right.acquiredAt?.millisecondsSinceEpoch ?? 0;
          final order = rightTime.compareTo(leftTime);
          return order == 0 ? left.id.compareTo(right.id) : order;
        });
        return tags;
      });

  Stream<String?> watchOrderStatus(String orderId) => _db
      .collection(FirestorePaths.tagOrders)
      .doc(orderId)
      .snapshots()
      .map((order) => order.data()?['status'] as String?);

  Future<void> rename(String tagId, String label) async {
    final name = toNfc(label.trim());
    if (name.isEmpty || name.runes.length > 50) {
      throw const AppException(AppStrings.nfcInvalidLabel);
    }
    await _tags.doc(tagId).update({
      'label': name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> revoke(String tagId, String uid) async {
    final tag = _tags.doc(tagId);
    final books = _db.collection(FirestorePaths.books(uid));
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(tag)).data();
      if (data == null || data['ownerUid'] != uid) {
        throw const AppException(AppStrings.nfcForeign);
      }
      if (data['status'] == TagStatus.revoked.name) return;
      if (data['status'] != TagStatus.active.name) {
        throw const AppException(AppStrings.nfcInvalid);
      }
      DocumentReference<Map<String, dynamic>>? boundBook;
      final bookId = data['bookId'];
      if (bookId is String && bookId.isNotEmpty && !bookId.contains('/')) {
        final reference = books.doc(bookId);
        final book = (await transaction.get(reference)).data();
        if (book?['tagId'] == tagId) boundBook = reference;
      }
      final now = FieldValue.serverTimestamp();
      if (boundBook != null) {
        transaction.update(boundBook, {'tagId': null, 'updatedAt': now});
      }
      transaction.update(tag, {
        'status': TagStatus.revoked.name,
        'bookId': null,
        'bookTitle': null,
        'updatedAt': now,
      });
    });
  }

  Future<void> restore(String tagId, String uid) async {
    final tag = _tags.doc(tagId);
    await _db.runTransaction((transaction) async {
      final data = (await transaction.get(tag)).data();
      if (data == null || data['ownerUid'] != uid) {
        throw const AppException(AppStrings.nfcForeign);
      }
      if (data['status'] == TagStatus.active.name) return;
      if (data['status'] != TagStatus.revoked.name ||
          data['bookId'] != null ||
          data['bookTitle'] != null) {
        throw const AppException(AppStrings.nfcRestoreUnavailable);
      }
      if (data['source'] == TagSource.order.name) {
        final orderId = data['orderId'];
        if (orderId is! String || orderId.isEmpty || orderId.contains('/')) {
          throw const AppException(AppStrings.nfcRestoreUnavailable);
        }
        final order = _db.collection(FirestorePaths.tagOrders).doc(orderId);
        final orderData = (await transaction.get(order)).data();
        if (orderData?['uid'] != uid ||
            ![
              'processing',
              'shipped',
              'completed',
            ].contains(orderData?['status'])) {
          throw const AppException(AppStrings.nfcRestoreUnavailable);
        }
      }
      transaction.update(tag, {
        'status': TagStatus.active.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  CollectionReference<Map<String, dynamic>> get _tags =>
      _db.collection(FirestorePaths.tags);

  static final _tagIdPattern = RegExp(r'^[a-z0-9]{12}$');

  Future<BookmarkTag?> getById(String tagId) async {
    final snapshot = await _db
        .collection(FirestorePaths.tags)
        .doc(tagId)
        .get(const GetOptions(source: Source.server));
    return _decode(snapshot);
  }

  static BookmarkTag? _decode(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null) return null;
    final source = TagSource.values
        .where((value) => value.name == data['source'])
        .firstOrNull;
    final status = TagStatus.values
        .where((value) => value.name == data['status'])
        .firstOrNull;
    if (source == null || status == null) return null;
    return BookmarkTag(
      id: snapshot.id,
      source: source,
      status: status,
      ownerUid: data['ownerUid'] as String?,
      bookId: data['bookId'] as String?,
      bookTitle: data['bookTitle'] as String?,
      label: data['label'] as String?,
      orderId: data['orderId'] as String?,
      tagUid: data['tagUid'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      claimedAt: (data['claimedAt'] as Timestamp?)?.toDate(),
    );
  }
}
