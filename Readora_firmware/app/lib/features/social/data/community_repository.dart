import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/data/books_repository.dart';
import '../../books/domain/book.dart';
import '../domain/community.dart';

Stream<String> launchCommunityLinks() {
  const channel = MethodChannel('readora/community');
  final links = StreamController<String>();
  Future<void> take() async {
    try {
      final id = await channel.invokeMethod<String>('takePost');
      if (!links.isClosed &&
          id != null &&
          RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(id)) {
        links.add(id);
      }
    } on MissingPluginException {
      // External links are delivered by the Android activity.
    }
  }

  links.onListen = () {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'postAvailable') await take();
    });
    unawaited(take());
  };
  links.onCancel = () => channel.setMethodCallHandler(null);
  return links.stream;
}

final communityRepositoryProvider = Provider<CommunityRepository?>((ref) {
  if (!ref.watch(firebaseEnabledProvider)) return null;
  final uid = ref.watch(activeAccountIdProvider);
  return uid == null || uid.isEmpty
      ? null
      : CommunityRepository(FirebaseFirestore.instance, uid);
});

final publicCommunityPostsProvider =
    StreamProvider.autoDispose<List<CommunityPost>>((ref) {
      return ref.watch(communityRepositoryProvider)?.watchPosts() ??
          Stream.value([]);
    });

final communityPostProvider = StreamProvider.autoDispose
    .family<CommunityPost?, String>(
      (ref, id) {
        return ref.watch(communityRepositoryProvider)?.watchPost(id) ??
            Stream.value(null);
      },
      retry: (retryCount, error) {
        if (error is FirebaseException && error.code == 'permission-denied') {
          return null;
        }
        return ProviderContainer.defaultRetry(retryCount, error);
      },
    );

final communityProfileProvider = StreamProvider.autoDispose
    .family<CommunityProfile?, String>((ref, uid) {
      return ref.watch(communityRepositoryProvider)?.watchProfile(uid) ??
          Stream.value(null);
    });

final communityFollowsProvider = StreamProvider.autoDispose
    .family<bool, String>((ref, uid) {
      return ref.watch(communityRepositoryProvider)?.watchFollow(uid) ??
          Stream.value(false);
    });

final communityLikeProvider = StreamProvider.autoDispose.family<bool, String>((
  ref,
  id,
) {
  return ref.watch(communityRepositoryProvider)?.watchLike(id) ??
      Stream.value(false);
});

final communityCommentsProvider = StreamProvider.autoDispose
    .family<List<({String author, String text})>, String>((ref, id) {
      return ref.watch(communityRepositoryProvider)?.watchComments(id) ??
          Stream.value([]);
    });

class CommunityRepository {
  CommunityRepository(this._db, this.uid);
  final FirebaseFirestore _db;
  final String uid;

  static const profileRequiredCode = 'community-profile-required';
  static const _share = MethodChannel('readora/share');
  static const _searchLimit = 20;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _db.collection(FirestorePaths.communityPosts);
  CollectionReference<Map<String, dynamic>> get _profiles =>
      _db.collection(FirestorePaths.communityProfiles);

  Stream<List<CommunityPost>> watchPosts({
    String? authorId,
    bool followers = false,
  }) {
    Query<Map<String, dynamic>> query = _posts;
    if (authorId != null) query = query.where('authorId', isEqualTo: authorId);
    query = query.where(
      'visibility',
      isEqualTo: followers ? 'followers' : 'public',
    );
    return query
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots(includeMetadataChanges: true)
        .where((value) => !value.metadata.isFromCache)
        .map(
          (value) =>
              value.docs.map((doc) => _post(doc.id, doc.data())).toList(),
        );
  }

  Stream<CommunityPost?> watchPost(String id) => _posts
      .doc(id)
      .snapshots(includeMetadataChanges: true)
      .where((value) => !value.metadata.isFromCache)
      .map((doc) => doc.data() == null ? null : _post(doc.id, doc.data()!));

  Stream<CommunityProfile?> watchProfile(String userId) => _profiles
      .doc(userId)
      .snapshots()
      .map((doc) => doc.data() == null ? null : _profile(doc.id, doc.data()!));

  Future<List<CommunityProfile>> findProfiles(String input) async {
    final query = toNfc(input.trim());
    if (query.isEmpty) return [];
    final handleOnly = query.startsWith('@');
    final handle = (handleOnly ? query.substring(1) : query).toLowerCase();
    final matches = await Future.wait([
      if (RegExp(r'^[a-z0-9_]{1,24}$').hasMatch(handle))
        _profilePrefix('handle', handle),
      if (!handleOnly && query.length <= 50)
        _profilePrefix('nameNorm', normalizeVi(query)),
    ]);
    final profiles = {
      for (final result in matches)
        for (final doc in result.docs) doc.id: _profile(doc.id, doc.data()),
    };
    return profiles.values.take(_searchLimit).toList();
  }

  Future<QuerySnapshot<Map<String, dynamic>>> _profilePrefix(
    String field,
    String prefix,
  ) => _profiles
      .orderBy(field)
      .startAt([prefix])
      .endAt(['$prefix\u{10FFFF}'])
      .limit(_searchLimit)
      .get(const GetOptions(source: Source.server));

  Future<void> saveProfile(String name, String handle, String bio) async {
    final clean = handle.trim().toLowerCase().replaceFirst(RegExp('^@'), '');
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(clean) ||
        name.trim().isEmpty ||
        name.trim().length > 50 ||
        bio.trim().length > 160) {
      throw const AppException(AppStrings.communityInvalidProfile);
    }
    final displayName = toNfc(name.trim());
    final about = toNfc(bio.trim());
    await _profiles.doc(uid).set({
      'handle': clean,
      'name': displayName,
      'nameNorm': normalizeVi(displayName),
      'bio': about,
      'bioNorm': normalizeVi(about),
    });
  }

  DocumentReference<Map<String, dynamic>> _follow(String target) =>
      _db.doc(FirestorePaths.communityFollow(target, uid));

  Stream<bool> watchFollow(String target) =>
      _follow(target)
          .snapshots(includeMetadataChanges: true)
          .where((doc) => !doc.metadata.isFromCache)
          .map((doc) => doc.exists);

  Future<void> setFollow(String target, bool follow) => follow
      ? _follow(target).set({'createdAt': FieldValue.serverTimestamp()})
      : _follow(target).delete();

  Future<String> publish(
    CommunityContent content,
    CommunityVisibility visibility,
    String text,
  ) async {
    final profile = await _profiles
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    final data = profile.data();
    if (data == null) {
      throw const AppException(
        AppStrings.communityNeedProfile,
        code: profileRequiredCode,
      );
    }
    final book = content.book;
    final body = toNfc(text.trim());
    final title = toNfc(content.title.trim());
    final ref = _posts.doc();
    await ref.set({
      'authorId': uid,
      'authorName': data['name'],
      'visibility': visibility.name,
      'kind': content.kind.name,
      'text': body,
      'textNorm': normalizeVi(body),
      'title': title,
      'titleNorm': normalizeVi(title),
      'authors': content.authors.take(20).map(toNfc).toList(),
      'book': content.kind == CommunityPostKind.book && book != null
          ? {
              'key': base64Url
                  .encode(utf8.encode('$uid/${book.id}'))
                  .replaceAll('=', ''),
              'isbn': book.isbn13,
              'format': book.format == BookFormat.ebook ? 'ebook' : 'paper',
              'cover': _httpsCover(book.draft.coverUrl),
            }
          : null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  String? _httpsCover(String? uri) =>
      uri != null && Uri.tryParse(uri)?.scheme == 'https' ? uri : null;

  Future<void> setVisibility(String id, CommunityVisibility value) =>
      _posts.doc(id).update({'visibility': value.name});

  Future<void> editPost(String id, String text) {
    final clean = toNfc(text.trim());
    return _posts.doc(id).update({
      'text': clean,
      'textNorm': normalizeVi(clean),
    });
  }

  Future<void> remove(String id) => _posts.doc(id).delete();

  DocumentReference<Map<String, dynamic>> _like(String id) =>
      _db.doc(FirestorePaths.communityReaction(id, uid));

  Stream<bool> watchLike(String id) =>
      _like(id).snapshots().map((doc) => doc.exists);

  Future<void> setLike(String id, bool enabled) => enabled
      ? _like(id).set({'createdAt': FieldValue.serverTimestamp()})
      : _like(id).delete();

  Stream<List<({String author, String text})>> watchComments(String id) => _db
      .collection(FirestorePaths.communityComments(id))
      .orderBy('createdAt')
      .limit(100)
      .snapshots(includeMetadataChanges: true)
      .where((value) => !value.metadata.isFromCache)
      .map(
        (value) => value.docs
            .map(
              (doc) => (
                author: doc.data()['authorName'] as String,
                text: doc.data()['text'] as String,
              ),
            )
            .toList(),
      );

  Future<void> comment(String id, String text) async {
    final profile = await _profiles
        .doc(uid)
        .get(const GetOptions(source: Source.server));
    if (!profile.exists) {
      throw const AppException(AppStrings.communityNeedProfile);
    }
    final content = toNfc(text.trim());
    if (content.isEmpty || content.length > 1000) {
      throw const AppException(AppStrings.communityInvalidPost);
    }
    await _db.collection(FirestorePaths.communityComments(id)).add({
      'authorId': uid,
      'authorName': profile.data()!['name'],
      'text': content,
      'textNorm': normalizeVi(content),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> saveBook(String postId) async {
    final source = await _posts
        .doc(postId)
        .get(const GetOptions(source: Source.server));
    if (!source.exists) throw const AppException(AppStrings.communityRemoved);
    final post = _post(source.id, source.data()!);
    final draft = post.bookDraft;
    final sharedId = post.sharedLibraryId;
    if (draft == null || (draft.isbn13 == null && sharedId == null)) {
      throw const AppException(AppStrings.communityInvalidPost);
    }
    final books = FirestoreBooksRepository(_db, uid);
    return books.syncCreation(
      draft.isbn13 == null ? sharedId! : books.reserveId(draft.isbn13),
      FirestoreBooksRepository.creationFields(draft, BookStatus.want),
    );
  }

  Future<void> shareLink(String id) => _share.invokeMethod<void>(
    'shareText',
    Uri(scheme: 'readora', host: 'post', pathSegments: [id]).toString(),
  );

  static CommunityProfile _profile(String id, Map<String, dynamic> data) =>
      CommunityProfile(
        id,
        data['handle'] as String,
        data['name'] as String,
        data['bio'] as String,
      );

  static CommunityPost _post(String id, Map<String, dynamic> data) {
    final title = data['title'] as String;
    final authors = (data['authors'] as List).whereType<String>().toList();
    final book = data['book'] as Map<String, dynamic>?;
    return CommunityPost(
      id: id,
      authorId: data['authorId'] as String,
      authorName: data['authorName'] as String,
      visibility: CommunityVisibility.values.byName(
        data['visibility'] as String,
      ),
      content: CommunityContent(
        kind: CommunityPostKind.values.byName(data['kind'] as String),
        title: title,
        authors: authors,
        text: data['text'] as String,
      ),
      bookKey: book?['key'] as String?,
      bookDraft: book == null
          ? null
          : BookDraft(
              title: title,
              authors: authors,
              isbn13: book['isbn'] as String?,
              coverUrl: book['cover'] as String?,
              format: BookFormat.values.byName(book['format'] as String),
            ),
    );
  }
}
