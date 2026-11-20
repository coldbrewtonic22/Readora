import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/firebase/firestore_paths.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/utils/isbn.dart';
import 'package:readora/core/utils/vi_normalizer.dart';
import 'package:readora/features/books/domain/book.dart';

final bookLookupServiceProvider = Provider<BookLookupService>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  final db = ref.watch(firebaseEnabledProvider)
      ? FirebaseFirestore.instance
      : null;
  return BookLookupService(client, db);
});

class BookLookupService {
  BookLookupService(this._client, [this._db]);
  final http.Client _client;
  final FirebaseFirestore? _db;
  static const _key = String.fromEnvironment('READORA_GOOGLE_BOOKS_KEY');

  Future<List<BookDraft>> search(String query) async {
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': query,
      'maxResults': '20',
      if (_key.isNotEmpty) 'key': _key,
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode == 429) {
      throw const AppException(AppStrings.bookLookupRateLimited);
    }
    if (response.statusCode != 200) {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final results = <BookDraft>[];
    for (final item in payload['items'] as List? ?? const []) {
      final info = item['volumeInfo'] as Map<String, dynamic>?;
      if (info == null || info['title'] is! String) continue;
      final identifiers = (info['industryIdentifiers'] as List?) ?? const [];
      final isbn = identifiers
          .map((id) => normalizeIsbn(id['identifier']?.toString() ?? ''))
          .whereType<String>()
          .firstOrNull;
      final images = info['imageLinks'] as Map<String, dynamic>?;
      results.add(
        BookDraft(
          title: info['title'] as String,
          originalTitle: info['title'] as String,
          authors:
              (info['authors'] as List?)?.whereType<String>().toList() ??
              const [],
          isbn13: isbn,
          publisher: info['publisher'] as String?,
          pageCount: info['pageCount'] as int?,
          description: info['description'] as String?,
          language: info['language'] as String?,
          publishedYear: int.tryParse(
            (info['publishedDate'] as String? ?? '').split('-').first,
          ),
          coverUrl: _https(images?['thumbnail'] as String?),
          source: BookSource.googleBooks,
        ),
      );
    }
    return results;
  }

  Future<BookDraft?> byIsbn(String isbn) async {
    final cached = await _fromCatalog(isbn);
    if (cached != null) return cached;
    Exception? googleFailure;
    try {
      final results = await search('isbn:$isbn');
      final match = results.where((book) => book.isbn13 == isbn).firstOrNull;
      if (match != null) return match;
    } on Exception catch (error) {
      googleFailure = error;
    }
    final key = 'ISBN:$isbn';
    final uri = Uri.https('openlibrary.org', '/api/books', {
      'bibkeys': key,
      'jscmd': 'data',
      'format': 'json',
    });
    final response = await _client.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode == 429) {
      throw const AppException(AppStrings.bookLookupRateLimited);
    }
    if (response.statusCode != 200) {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }
    final info =
        (jsonDecode(response.body) as Map<String, dynamic>)[key]
            as Map<String, dynamic>?;
    if (info == null || info['title'] is! String) {
      if (googleFailure != null) throw googleFailure;
      return null;
    }
    return BookDraft(
      title: info['title'] as String,
      isbn13: isbn,
      authors: ((info['authors'] as List?) ?? const [])
          .map((item) => item['name'])
          .whereType<String>()
          .toList(),
      publisher: ((info['publishers'] as List?) ?? const [])
          .map((item) => item['name'])
          .whereType<String>()
          .firstOrNull,
      coverUrl: _https(
        (info['cover'] as Map<String, dynamic>?)?['medium'] as String?,
      ),
      pageCount: info['number_of_pages'] as int?,
      source: BookSource.openLibrary,
    );
  }

  Future<void> cacheToCatalog(BookDraft draft, String uid) async {
    final isbn = draft.isbn13;
    final db = _db;
    if (db == null ||
        isbn == null ||
        draft.source == BookSource.catalog ||
        draft.format == BookFormat.audio) {
      return;
    }
    final doc = db.collection(FirestorePaths.catalog).doc(isbn);
    final now = FieldValue.serverTimestamp();
    await db.runTransaction((transaction) async {
      if ((await transaction.get(doc)).exists) return;
      transaction.set(doc, {
        'isbn13': isbn,
        'isbn10': null,
        'title': toNfc(draft.title.trim()),
        'titleNorm': normalizeVi(draft.title.trim()),
        'originalTitle': draft.originalTitle,
        'authors': draft.authors,
        'coverUrl': draft.coverUrl,
        'pageCount': draft.pageCount,
        'publisher': draft.publisher,
        'publishedYear': draft.publishedYear,
        'description': draft.description,
        'language': draft.language,
        'genreIds': draft.genreIds,
        'source': switch (draft.source) {
          BookSource.googleBooks => 'google_books',
          BookSource.openLibrary => 'open_library',
          _ => 'manual',
        },
        'verified': false,
        'createdBy': uid,
        'updatedBy': uid,
        'createdAt': now,
        'updatedAt': now,
      });
    });
  }

  Future<BookDraft?> _fromCatalog(String isbn) async {
    final doc = _db?.collection(FirestorePaths.catalog).doc(isbn);
    if (doc == null) return null;
    try {
      final data = (await doc.get().timeout(const Duration(seconds: 3))).data();
      final title = data?['title'];
      if (data == null || title is! String || title.trim().isEmpty) return null;
      return BookDraft(
        title: title,
        originalTitle: data['originalTitle'] as String?,
        authors:
            (data['authors'] as List?)?.whereType<String>().toList() ??
            const [],
        isbn13: isbn,
        coverUrl: _https(data['coverUrl'] as String?),
        pageCount: data['pageCount'] as int?,
        publisher: data['publisher'] as String?,
        publishedYear: data['publishedYear'] as int?,
        description: data['description'] as String?,
        language: data['language'] as String?,
        genreIds:
            (data['genreIds'] as List?)?.whereType<String>().toList() ??
            const [],
        source: BookSource.catalog,
      );
    } on Exception {
      return null;
    }
  }

  static String? _https(String? url) {
    if (url == null) return null;
    final parsed = Uri.tryParse(url);
    if (parsed == null || parsed.host.isEmpty) return null;
    return switch (parsed.scheme) {
      'http' => parsed.replace(scheme: 'https').toString(),
      'https' => parsed.toString(),
      _ => null,
    };
  }
}
