import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_setup.dart';
import '../../auth/application/auth_providers.dart';
import '../../offline/application/library_outbox.dart';
import '../data/books_repository.dart';
import '../domain/book.dart';

final booksRepositoryProvider = Provider<BooksRepository>((ref) {
  final uid = ref.watch(currentUidProvider);
  final enabled = ref.watch(firebaseEnabledProvider);
  final BooksRepository repository;
  if (enabled) {
    if (uid == null) throw StateError('No authenticated reader.');
    repository = FirestoreBooksRepository(FirebaseFirestore.instance, uid);
  } else {
    ref.watch(appAccessProvider);
    repository = PreviewBooksRepository();
  }
  ref.onDispose(() => unawaited(repository.dispose()));
  return repository;
});

final booksStreamProvider = StreamProvider<List<Book>>((ref) {
  final repo = ref.watch(booksRepositoryProvider);
  final queue = pendingLibraryFor(ref).where((row) => row.isBook);
  return repo.watchAll().map((books) {
    final existing = books.map((book) => book.id).toSet();
    return [
      for (final row in queue)
        if (!existing.contains(row.id))
          FirestoreBooksRepository.fromFields(
            row.id,
            row.fields,
            pendingSync: true,
            syncFailed: row.failed,
          ),
      ...books,
    ];
  });
});
