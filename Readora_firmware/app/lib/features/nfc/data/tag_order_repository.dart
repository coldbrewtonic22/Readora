import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/domain/app_user.dart';
import '../../books/domain/book.dart';
import '../domain/bookmark_tag.dart';
import '../domain/tag_order.dart';
import '../domain/tag_order_draft.dart';

class TagOrderRepository {
  TagOrderRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection(FirestorePaths.tagOrders);

  String newId() => _orders.doc().id;

  Future<void> submit(
    String orderId,
    AppUser profile,
    TagOrderDraft draft,
  ) async {
    final validation = draft.error;
    if (validation != null) throw AppException(validation);
    final order = _orders.doc(orderId);
    final books = _db.collection(FirestorePaths.books(profile.uid));

    await _db.runTransaction((transaction) async {
      final existing = (await transaction.get(order)).data();
      if (existing != null) {
        if (existing['uid'] == profile.uid) return;
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      final items = <Map<String, Object?>>[];
      for (final bookId in draft.bookIds) {
        final book = (await transaction.get(books.doc(bookId))).data();
        final title = book?['title'];
        if (title is! String ||
            book?['format'] != BookFormat.paper.name ||
            book?['tagId'] != null) {
          throw const AppException(AppStrings.nfcOrderBooksChanged);
        }
        items.add({'bookId': bookId, 'bookTitle': title, 'tagId': null});
      }
      final at = DateTime.now();
      final suffix = (at.millisecondsSinceEpoch % 10000).toString().padLeft(
        4,
        '0',
      );
      transaction.set(order, {
        'uid': profile.uid,
        'code': 'RD-$suffix',
        'userName': profile.displayName,
        'userEmail': profile.email,
        'items': items,
        'extraBlank': draft.extraBlank,
        'contactName': toNfc(draft.contactName.trim()),
        'contactPhone': draft.normalizedPhone,
        'address': toNfc(draft.address.trim()),
        'note': draft.note.trim().isEmpty ? null : toNfc(draft.note.trim()),
        'status': TagOrderStatus.pending.name,
        'handledBy': null,
        'history': [
          {
            'status': TagOrderStatus.pending.name,
            'at': Timestamp.fromDate(at),
            'by': profile.uid,
          },
        ],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<TagOrder>> watchOwned(String uid) =>
      _orders.where('uid', isEqualTo: uid).snapshots().map(_sortedOrders);

  Stream<List<TagOrder>> watchQueue() => _orders.snapshots().map(_sortedOrders);

  Future<void> accept(String orderId, String adminUid) {
    final order = _orders.doc(orderId);
    return _db.runTransaction((transaction) async {
      final data = (await transaction.get(order)).data();
      if (data?['status'] != TagOrderStatus.pending.name ||
          data?['handledBy'] != null) {
        throw const AppException(AppStrings.nfcOrderAlreadyTaken);
      }
      transaction.update(order, {
        'status': TagOrderStatus.processing.name,
        'handledBy': adminUid,
        'history': [
          ...?data?['history'] as List?,
          {
            'status': TagOrderStatus.processing.name,
            'at': Timestamp.now(),
            'by': adminUid,
          },
        ],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> recordTag({
    required String orderId,
    required String adminUid,
    required int index,
    required TagOrderItem expected,
    required String tagId,
    required String tagUid,
  }) {
    final order = _orders.doc(orderId);
    final tag = _db.collection(FirestorePaths.tags).doc(tagId);
    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(order);
      final data = snapshot.data();
      final value = _decode(snapshot);
      if (data == null ||
          value == null ||
          value.handledBy != adminUid ||
          index < 0 ||
          index >= value.items.length) {
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      final item = value.items[index];
      if (item.bookId != expected.bookId ||
          item.bookTitle != expected.bookTitle) {
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      if (item.tagId == tagId) return;
      if (value.status != TagOrderStatus.processing || item.tagId != null) {
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      final label = item.bookTitle ?? AppStrings.nfcBlankBookmark;
      final items = List<Map<String, dynamic>>.of(
        (data['items'] as List).cast<Map<String, dynamic>>(),
      );
      if (index > items.length) {
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      final recorded = {
        'bookId': item.bookId,
        'bookTitle': item.bookTitle,
        'tagId': tagId,
      };
      if (index < items.length) {
        items[index] = recorded;
      } else {
        // Blank extras can be implicit. Write the first pending blank slot.
        items.add(recorded);
      }
      final now = FieldValue.serverTimestamp();
      transaction.set(tag, {
        'ownerUid': value.uid,
        'source': TagSource.order.name,
        'status': TagStatus.active.name,
        'bookId': item.bookId,
        'bookTitle': item.bookTitle,
        'orderId': value.id,
        'label': String.fromCharCodes(label.runes.take(50)),
        'tagUid': tagUid,
        'createdBy': adminUid,
        'createdAt': now,
        'updatedAt': now,
      });
      transaction.update(order, {'items': items, 'updatedAt': now});
    });
  }

  Future<void> progress(
    String orderId,
    String adminUid,
    TagOrderStatus next, {
    String? reason,
  }) {
    final order = _orders.doc(orderId);
    final note = toNfc(reason?.trim() ?? '');
    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(order);
      final value = _decode(snapshot);
      if (value == null) {
        throw const AppException(AppStrings.nfcOrderUnavailable);
      }
      final assigned = value.handledBy == adminUid;
      final allowed = switch (next) {
        TagOrderStatus.shipped =>
          assigned &&
              value.status == TagOrderStatus.processing &&
              value.items.isNotEmpty &&
              value.items.every((item) => item.tagId != null),
        TagOrderStatus.completed =>
          assigned && value.status == TagOrderStatus.shipped,
        TagOrderStatus.cancelled =>
          note.isNotEmpty &&
              note.runes.length <= 250 &&
              (value.status == TagOrderStatus.pending ||
                  (assigned && value.status == TagOrderStatus.processing)),
        _ => false,
      };
      if (!allowed) throw const AppException(AppStrings.nfcOrderUnavailable);
      transaction.update(order, {
        'status': next.name,
        'history': [
          ...?(snapshot.data()?['history'] as List?),
          {
            'status': next.name,
            'at': Timestamp.now(),
            'by': adminUid,
            if (next == TagOrderStatus.cancelled) 'reason': note,
          },
        ],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static List<TagOrder> _sortedOrders(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final items = snapshot.docs.map(_decode).whereType<TagOrder>().toList();
    items.sort((left, right) {
      final order = (right.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
        left.createdAt?.millisecondsSinceEpoch ?? 0,
      );
      return order == 0 ? left.id.compareTo(right.id) : order;
    });
    return items;
  }

  Stream<TagOrder?> watch(String orderId) =>
      _orders.doc(orderId).snapshots().map(_decode);

  Future<void> cancel(String orderId, String uid) {
    final order = _orders.doc(orderId);
    return _db.runTransaction((transaction) async {
      final data = (await transaction.get(order)).data();
      if (data?['uid'] != uid ||
          data?['status'] != TagOrderStatus.pending.name) {
        throw const AppException(AppStrings.nfcCancelOrderUnavailable);
      }
      transaction.update(order, {
        'status': TagOrderStatus.cancelled.name,
        'history': [
          ...?data?['history'] as List?,
          {
            'status': TagOrderStatus.cancelled.name,
            'at': Timestamp.now(),
            'by': uid,
          },
        ],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  static TagOrderStatus? _status(Object? value) =>
      TagOrderStatus.values.where((status) => status.name == value).firstOrNull;

  static TagOrder? _decode(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    final status = _status(data?['status']);
    final code = data?['code'];
    if (data == null || status == null || code is! String || code.isEmpty) {
      return null;
    }
    final items = ((data['items'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => TagOrderItem(
            bookId: item['bookId'] as String?,
            bookTitle: item['bookTitle'] as String?,
            tagId: item['tagId'] as String?,
          ),
        )
        .toList();
    final blankCount = (data['extraBlank'] as int? ?? 0).clamp(0, 100);
    final representedBlanks = items.where((item) => item.isBlank).length;
    for (var i = representedBlanks; i < blankCount; i++) {
      items.add(const TagOrderItem(isImplicit: true));
    }
    final history = <TagOrderEvent>[];
    for (final event
        in ((data['history'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()) {
      final state = _status(event['status']);
      if (state != null) {
        history.add(
          TagOrderEvent(
            state,
            (event['at'] as Timestamp?)?.toDate(),
            event['reason'] as String?,
            by: event['by'] as String?,
          ),
        );
      }
    }
    return TagOrder(
      id: snapshot.id,
      code: code,
      uid: data['uid'] as String? ?? '',
      userName: data['userName'] as String? ?? '',
      status: status,
      items: items,
      extraBlank: items.where((item) => item.isBlank).length,
      history: history,
      contactName: data['contactName'] as String? ?? '',
      contactPhone: data['contactPhone'] as String? ?? '',
      address: data['address'] as String? ?? '',
      note: data['note'] as String?,
      handledBy: data['handledBy'] as String?,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ??
          history.firstOrNull?.at,
    );
  }
}
