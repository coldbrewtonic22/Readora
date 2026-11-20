import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:readora/core/firebase/firestore_paths.dart';
import 'package:readora/core/utils/vi_normalizer.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/books/domain/book.dart';

class CatalogBook {
  CatalogBook(this.isbn, this.data);
  final String isbn;
  final Map<String, dynamic> data;
  bool get verified => data['verified'] == true;
  String get source => data['source'] as String? ?? 'manual';
  BookDraft get draft => BookDraft(
    title: data['title'] as String,
    originalTitle: data['originalTitle'] as String?,
    authors:
        (data['authors'] as List?)?.whereType<String>().toList() ?? const [],
    coverUrl: data['coverUrl'] as String?,
    pageCount: data['pageCount'] as int?,
    publisher: data['publisher'] as String?,
    isbn13: isbn,
  );
}

final catalogProvider = StreamProvider.autoDispose<List<CatalogBook>>((ref) {
  if (!ref.watch(isAdminProvider)) return Stream.value(const []);
  return ref.watch(catalogRepositoryProvider).watch();
});

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (_) => CatalogRepository(FirebaseFirestore.instance),
);

class CatalogRepository {
  CatalogRepository(FirebaseFirestore firestore)
    : _catalog = firestore.collection(FirestorePaths.catalog);

  final CollectionReference<Map<String, dynamic>> _catalog;

  Stream<List<CatalogBook>> watch() => _catalog
      .orderBy('titleNorm')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map((doc) => CatalogBook(doc.id, doc.data()))
            .toList(),
      );

  Future<void> save(
    CatalogBook book,
    BookDraft draft,
    String uid, {
    bool verify = false,
  }) {
    String? clean(String? value) =>
        value == null || value.trim().isEmpty ? null : toNfc(value.trim());
    return _catalog.doc(book.isbn).update({
      'title': clean(draft.title),
      'titleNorm': normalizeVi(draft.title.trim()),
      'originalTitle': clean(draft.originalTitle),
      'authors': draft.authors.map(clean).nonNulls.toList(),
      'pageCount': draft.pageCount,
      'publisher': clean(draft.publisher),
      if (verify) 'verified': true,
      'updatedBy': uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> delete(String isbn) => _catalog.doc(isbn).delete();
}
