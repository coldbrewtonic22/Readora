import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/firebase/firestore_paths.dart';
import 'package:readora/core/utils/vi_normalizer.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/books/domain/book_genres.dart';

class Genre {
  const Genre(this.id, this.name, this.order, this.active);
  final String id, name;
  final int order;
  final bool active;
}

final genresProvider = StreamProvider.autoDispose<List<Genre>>((ref) {
  if (!ref.watch(firebaseEnabledProvider) ||
      ref.watch(currentUidProvider) == null) {
    return Stream.value(const []);
  }
  return ref.watch(genresRepositoryProvider).watch();
});

final genresRepositoryProvider = Provider(
  (_) => GenresRepository(
    FirebaseFirestore.instance.collection(FirestorePaths.genres),
  ),
);

class GenresRepository {
  const GenresRepository(this._collection);
  final CollectionReference<Map<String, dynamic>> _collection;

  Stream<List<Genre>> watch() => _collection
      .orderBy('order')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final value = doc.data();
          return Genre(
            doc.id,
            value['name'] as String,
            value['order'] as int,
            value['active'] == true,
          );
        }).toList(),
      );

  Future<void> seed() async {
    await _collection.firestore.runTransaction((tx) async {
      final defaults = bookGenres.entries.toList();
      final docs = await Future.wait(
        defaults.map((genre) => tx.get(_collection.doc(genre.key))),
      );
      for (final (index, doc) in docs.indexed) {
        if (!doc.exists) {
          tx.set(doc.reference, {
            'name': defaults[index].value,
            'active': true,
            'order': index + 1,
          });
        }
      }
    });
  }

  Future<void> save(String? id, String name, int order, {bool active = true}) =>
      _collection.doc(id).set({
        'name': toNfc(name.trim()),
        'order': order,
        'active': active,
      });

  Future<void> reorder(List<Genre> rows) async {
    final batch = _collection.firestore.batch();
    for (final (index, genre) in rows.indexed) {
      batch.update(_collection.doc(genre.id), {'order': index + 1});
    }
    await batch.commit();
  }
}
