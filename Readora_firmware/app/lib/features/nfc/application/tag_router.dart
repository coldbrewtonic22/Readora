import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/services/nfc_service.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/application/books_providers.dart';
import '../../books/data/books_repository.dart';
import '../../books/domain/book.dart';
import '../data/bookmark_repository.dart';
import '../domain/bookmark_tag.dart';

sealed class TagRoute {
  const TagRoute();
}

class Invalid extends TagRoute {
  const Invalid();
}

class Revoked extends TagRoute {
  const Revoked();
}

class Claimable extends TagRoute {
  const Claimable();
}

class Foreign extends TagRoute {
  const Foreign();
}

class Unbound extends TagRoute {
  const Unbound([this.label]);
  final String? label;
}

class Bound extends TagRoute {
  const Bound(this.book, this.label);
  final Book book;
  final String? label;
}

class PreviewTag extends TagRoute {
  const PreviewTag();
}

final bookmarkRepositoryProvider = Provider<BookmarkRepository>(
  (_) => BookmarkRepository(FirebaseFirestore.instance),
);

final bookmarkActionsProvider = Provider<BookmarkActions>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw const AppException(AppStrings.nfcBindUnavailable);
  return BookmarkActions(ref.watch(bookmarkRepositoryProvider), uid);
});

final ownedBookmarksProvider = StreamProvider.autoDispose<List<BookmarkTag>>((
  ref,
) {
  final uid = ref.watch(currentUidProvider);
  if (!ref.watch(firebaseEnabledProvider) || uid == null) {
    return Stream.value(const <BookmarkTag>[]);
  }
  return ref.watch(bookmarkRepositoryProvider).watchOwned(uid);
});

final bookmarkOrderStatusProvider = StreamProvider.autoDispose
    .family<String?, String>((ref, orderId) {
      if (!ref.watch(firebaseEnabledProvider) ||
          ref.watch(currentUidProvider) == null ||
          orderId.isEmpty ||
          orderId.contains('/')) {
        return Stream.value(null);
      }
      return ref.watch(bookmarkRepositoryProvider).watchOrderStatus(orderId);
    });

final bookmarkDetailsProvider = FutureProvider.autoDispose
    .family<BookmarkTag?, String>((ref, tagId) {
      if (!ref.watch(firebaseEnabledProvider) ||
          ref.watch(currentUidProvider) == null) {
        return null;
      }
      return ref.watch(bookmarkRepositoryProvider).getById(tagId);
    });

class BookmarkActions {
  BookmarkActions(this._repository, this._uid);
  final BookmarkRepository _repository;
  final String _uid;

  Future<void> rename(String tagId, String label) =>
      _repository.rename(tagId, label);

  Future<void> revoke(String tagId) => _repository.revoke(tagId, _uid);

  Future<void> restore(String tagId) async {
    try {
      await _repository.restore(tagId, _uid);
    } on FirebaseException catch (error) {
      final message = switch (error.code) {
        'permission-denied' => AppStrings.nfcRestorePermissionDenied,
        'unavailable' || 'deadline-exceeded' => AppStrings.nfcRestoreNetwork,
        _ => AppStrings.nfcRestoreFailed,
      };
      throw AppException(message, code: error.code, cause: error);
    }
  }

  Future<void> claim(String tagId) async {
    try {
      await _repository.claim(tagId, _uid);
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        throw AppException(AppStrings.nfcClaimLost, cause: error);
      }
      rethrow;
    }
  }

  Future<void> bind(String tagId, String bookId) =>
      _repository.bind(tagId, _uid, bookId);
}

final tagRouteProvider = FutureProvider.autoDispose.family<TagRoute, String>((
  ref,
  tagId,
) {
  if (!NfcService.isValidTagId(tagId)) return const Invalid();
  if (!ref.watch(firebaseEnabledProvider)) return const PreviewTag();
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const Invalid();
  return resolveTag(
    tagId,
    uid: uid,
    bookmarks: ref.watch(bookmarkRepositoryProvider),
    books: ref.watch(booksRepositoryProvider),
  );
});

Future<TagRoute> resolveTag(
  String tagId, {
  required String uid,
  required BookmarkRepository bookmarks,
  required BooksRepository books,
}) async {
  BookmarkTag? tag;
  try {
    tag = await bookmarks.getById(tagId);
  } on FirebaseException catch (error) {
    // For active accounts, the rules deny direct lookups of other owners' tags.
    if (error.code == 'permission-denied') return const Foreign();
    rethrow;
  }
  if (tag == null) return const Invalid();
  if (tag.ownerUid != null && tag.ownerUid != uid) return const Foreign();
  if (tag.status == TagStatus.revoked) return const Revoked();
  final orderId = tag.orderId;
  if (tag.source == TagSource.order && orderId != null) {
    final status = await bookmarks.watchOrderStatus(orderId).first;
    if (status == 'cancelled') return const Revoked();
  }
  if (tag.ownerUid == null) {
    return tag.source == TagSource.stock ? const Claimable() : const Invalid();
  }
  final bookId = tag.bookId;
  if (bookId == null || bookId.isEmpty || bookId.contains('/')) {
    return Unbound(tag.label);
  }
  final book = await books.getById(bookId);
  if (book == null || book.format != BookFormat.paper) {
    return Unbound(tag.label);
  }
  return Bound(book, tag.label);
}
