import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/nfc_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../data/bookmark_repository.dart';
import 'tag_router.dart';

class BookmarkWriteDraft {
  const BookmarkWriteDraft({
    required this.id,
    required this.label,
    this.bookId,
    this.bookTitle,
    this.tagUid,
  });

  final String id, label;
  final String? bookId, bookTitle, tagUid;

  BookmarkWriteDraft verified(String uid) => BookmarkWriteDraft(
    id: id,
    label: label,
    bookId: bookId,
    bookTitle: bookTitle,
    tagUid: uid,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'tagUid': tagUid,
  };

  factory BookmarkWriteDraft.fromJson(Map<String, dynamic> map) =>
      BookmarkWriteDraft(
        id: map['id'] as String,
        label: map['label'] as String,
        bookId: map['bookId'] as String?,
        bookTitle: map['bookTitle'] as String?,
        tagUid: map['tagUid'] as String?,
      );
}

final bookmarkWriterProvider = Provider<BookmarkWriter>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw const AppException(AppStrings.nfcBindUnavailable);
  return BookmarkWriter(
    uid: uid,
    currentUid: () => ref.read(currentUidProvider),
    preferences: SharedPreferencesAsync(),
    nfc: ref.watch(nfcServiceProvider),
    repository: ref.watch(bookmarkRepositoryProvider),
  );
});

class BookmarkWriter {
  BookmarkWriter({
    required this._uid,
    required this._currentUid,
    required this._preferences,
    required this._nfc,
    required this._repository,
  });

  final String _uid;
  final String? Function() _currentUid;
  final SharedPreferencesAsync _preferences;
  final NfcService _nfc;
  final BookmarkRepository _repository;

  String get _key => 'bookmark-write-v1:$_uid';

  Future<BookmarkWriteDraft?> loadPending() async {
    final json = await _preferences.getString(_key);
    if (json == null) return null;
    return BookmarkWriteDraft.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );
  }

  Future<BookmarkWriteDraft> prepare({
    required String label,
    String? bookId,
    String? bookTitle,
  }) async {
    _requireSameAccount();
    final previous = await loadPending();
    if (previous != null) return previous;
    final name = toNfc(label.trim());
    if (name.isEmpty || name.runes.length > 50) {
      throw const AppException(AppStrings.nfcInvalidLabel);
    }
    final random = Random.secure();
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final id = List.generate(
      12,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    final entry = BookmarkWriteDraft(
      id: id,
      label: name,
      bookId: bookId,
      bookTitle: bookTitle,
    );
    await _save(entry);
    return entry;
  }

  Future<String?> complete(BookmarkWriteDraft draft) async {
    _requireSameAccount();
    var verified = draft;
    if (draft.tagUid == null) {
      final tagUid = await _nfc.writeReadoraTag(draft.id);
      if (tagUid == null || !RegExp(r'^[a-f0-9]{14}$').hasMatch(tagUid)) {
        throw const AppException(AppStrings.nfcIncompleteWrite);
      }
      verified = draft.verified(tagUid);
      await _save(verified);
    }
    _requireSameAccount();
    final bookTitle = await _repository.registerWritten(
      id: verified.id,
      uid: _uid,
      label: verified.label,
      tagUid: verified.tagUid!,
      bookId: verified.bookId,
    );
    await _preferences.remove(_key);
    return bookTitle;
  }

  Future<void> _save(BookmarkWriteDraft draft) =>
      _preferences.setString(_key, jsonEncode(draft.toJson()));

  void _requireSameAccount() {
    if (_currentUid() != _uid) {
      throw const AppException(AppStrings.nfcBindUnavailable);
    }
  }
}
