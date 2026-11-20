import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../auth/application/auth_providers.dart';
import '../data/tag_order_repository.dart';
import '../domain/tag_order.dart';
import '../domain/tag_order_draft.dart';
import 'admin_tag_writer.dart';

final tagOrderRepositoryProvider = Provider<TagOrderRepository>(
  (_) => TagOrderRepository(FirebaseFirestore.instance),
);

final newTagOrderIdProvider = Provider<String Function()>((ref) {
  return () {
    if (!ref.read(firebaseEnabledProvider)) {
      throw const AppException(AppStrings.setupPending);
    }
    return ref.read(tagOrderRepositoryProvider).newId();
  };
});

final submitTagOrderProvider =
    Provider<Future<void> Function(String, TagOrderDraft)>((ref) {
      return (id, draft) async {
        final profile = ref.read(currentUserProvider).value;
        if (!ref.read(firebaseEnabledProvider) ||
            profile == null ||
            profile.uid != ref.read(currentUidProvider)) {
          throw const AppException(AppStrings.setupPending);
        }
        await ref.read(tagOrderRepositoryProvider).submit(id, profile, draft);
      };
    });

final ownTagOrdersProvider = StreamProvider.autoDispose<List<TagOrder>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (!ref.watch(firebaseEnabledProvider) || uid == null) {
    return Stream.value(const <TagOrder>[]);
  }
  return ref.watch(tagOrderRepositoryProvider).watchOwned(uid);
});

final ownTagOrderProvider = StreamProvider.autoDispose
    .family<TagOrder?, String>((ref, id) {
      final uid = ref.watch(currentUidProvider);
      if (!ref.watch(firebaseEnabledProvider) ||
          uid == null ||
          id.isEmpty ||
          id.contains('/')) {
        return Stream.value(null);
      }
      return ref.watch(tagOrderRepositoryProvider).watch(id);
    });

final cancelTagOrderProvider = Provider<Future<void> Function(String orderId)>((
  ref,
) {
  return (orderId) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    await ref.read(tagOrderRepositoryProvider).cancel(orderId, uid);
  };
});

final adminTagOrdersProvider = StreamProvider.autoDispose<List<TagOrder>>((
  ref,
) {
  if (!ref.watch(isAdminProvider)) return Stream.value(const <TagOrder>[]);
  return ref.watch(tagOrderRepositoryProvider).watchQueue();
});

final adminTagOrderProvider = StreamProvider.autoDispose
    .family<TagOrder?, String>((ref, id) {
      if (!ref.watch(isAdminProvider) || id.isEmpty || id.contains('/')) {
        return Stream.value(null);
      }
      return ref.watch(tagOrderRepositoryProvider).watch(id);
    });

final acceptTagOrderProvider = Provider<Future<void> Function(String)>((ref) {
  return (id) async {
    final uid = ref.read(currentUidProvider);
    if (!ref.read(isAdminProvider) || uid == null) {
      throw const AppException(AppStrings.nfcOrderUnavailable);
    }
    await ref.read(tagOrderRepositoryProvider).accept(id, uid);
  };
});

typedef WriteOrderTag = Future<void> Function(TagOrder order, int index);
typedef ProgressTagOrder = Future<void> Function(
  String id,
  TagOrderStatus status, {
  String? reason,
});

final progressTagOrderProvider = Provider<ProgressTagOrder>((ref) {
  return (id, status, {reason}) => ref
      .read(tagOrderRepositoryProvider)
      .progress(id, requireTagAdmin(ref), status, reason: reason);
});

final writeOrderTagProvider = Provider<WriteOrderTag>((ref) {
  return (order, index) async {
    final uid = requireTagAdmin(ref);
    if (order.handledBy != uid || order.status != TagOrderStatus.processing) {
      throw const AppException(AppStrings.nfcOrderUnavailable);
    }
    final item = order.items[index];
    await ref.read(adminTagWriterProvider)(
      '${order.id}:$index:${item.bookId ?? ''}',
      (tagId, tagUid) => ref
          .read(tagOrderRepositoryProvider)
          .recordTag(
            orderId: order.id,
            adminUid: uid,
            index: index,
            expected: item,
            tagId: tagId,
            tagUid: tagUid,
          ),
    );
  };
});
