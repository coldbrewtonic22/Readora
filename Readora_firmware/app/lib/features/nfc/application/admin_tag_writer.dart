import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/services/nfc_service.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../domain/bookmark_tag.dart';
import 'tag_router.dart';

typedef RegisterAdminTag = Future<void> Function(String tagId, String tagUid);
typedef WriteAdminTag = Future<void> Function(
  String scope,
  RegisterAdminTag register,
);

final adminTagWriterProvider = Provider<WriteAdminTag>((ref) {
  final preferences = SharedPreferencesAsync();
  return (scope, register) async {
    final uid = requireTagAdmin(ref);
    final key = 'order-tag-write-v1:$uid:$scope';
    final previous = (await preferences.getString(key))?.split(':');
    final tagId = previous?.first ?? _newTagId();
    var tagUid = previous?.elementAtOrNull(1);
    if (tagUid == null) {
      final nfc = ref.read(nfcServiceProvider);
      if (!await nfc.isAvailable()) {
        throw const AppException(AppStrings.nfcWriteUnavailable);
      }
      await preferences.setString(key, tagId);
      _requireSameAdmin(ref, uid);
      tagUid = await nfc.writeReadoraTag(tagId);
      if (tagUid == null || !_physicalUid.hasMatch(tagUid)) {
        throw const AppException(AppStrings.nfcIncompleteWrite);
      }
      await preferences.setString(key, '$tagId:$tagUid');
    }
    _requireSameAdmin(ref, uid);
    await register(tagId, tagUid);
    await preferences.remove(key);
  };
});

final adminStockProvider = StreamProvider.autoDispose<List<BookmarkTag>>((ref) {
  if (!ref.watch(isAdminProvider)) return Stream.value(const <BookmarkTag>[]);
  return ref.watch(bookmarkRepositoryProvider).watchStock();
});

final stockOwnerProvider = FutureProvider.autoDispose.family<String?, String>((
  ref,
  uid,
) async {
  if (!ref.watch(isAdminProvider)) return null;
  final profile = await ref.watch(userRepositoryProvider).watch(uid).first;
  return profile?.displayName;
});

final writeStockTagProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    final uid = requireTagAdmin(ref);
    await ref.read(adminTagWriterProvider)(
      'stock',
      (id, tagUid) => ref
          .read(bookmarkRepositoryProvider)
          .registerStock(id: id, adminUid: uid, tagUid: tagUid),
    );
  };
});

final _physicalUid = RegExp(r'^[a-f0-9]{14}$');

String requireTagAdmin(Ref ref) {
  final uid = ref.read(currentUidProvider);
  if (!ref.read(isAdminProvider) || uid == null) {
    throw const AppException(AppStrings.nfcOrderUnavailable);
  }
  return uid;
}

void _requireSameAdmin(Ref ref, String uid) {
  if (requireTagAdmin(ref) != uid) {
    throw const AppException(AppStrings.nfcOrderUnavailable);
  }
}

String _newTagId() {
  final random = Random.secure();
  const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return List.generate(
    12,
    (_) => alphabet[random.nextInt(alphabet.length)],
  ).join();
}
