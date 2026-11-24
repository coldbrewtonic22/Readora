import 'dart:async';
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
  static const _configuredKey = String.fromEnvironment('GOOGLE_BOOKS_API_KEY');
  static const _legacyKey = String.fromEnvironment('READORA_GOOGLE_BOOKS_KEY');
  static const _releaseSha1 = String.fromEnvironment('READORA_RELEASE_SHA1');
  static final _key = _configuredKey.trim().isEmpty
      ? _legacyKey.trim()
      : _configuredKey.trim();

  bool get hasGoogleBooksApiKey => _key.isNotEmpty;

  Future<List<BookDraft>> search(String query) async {
    final uri = Uri.https('www.googleapis.com', '/books/v1/volumes', {
      'q': query,
      'maxResults': '20',
      if (_key.isNotEmpty) 'key': _key,
    });
    final response = await _get(
      uri,
      headers: {
        if (hasGoogleBooksApiKey && _releaseSha1.isNotEmpty) ...{
          'X-Android-Package': 'com.readora.app',
          'X-Android-Cert': _releaseSha1,
        },
      },
    );
    if (response.statusCode == 429) {
      throw const AppException(AppStrings.bookLookupRateLimited, code: '429');
    }
    if (response.statusCode == 403) {
      throw const AppException(AppStrings.googleBooksForbidden, code: '403');
    }
    if (response.statusCode != 200) {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }

    final items = _decodeObject(response)['items'];
    if (items == null) return const [];
    if (items is! List) {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }
    final results = <BookDraft>[];
    for (final item in items.whereType<Map<String, dynamic>>()) {
      final info = item['volumeInfo'];
      if (info is! Map<String, dynamic>) continue;
      final title = _text(info['title']);
      if (title == null || title.trim().isEmpty) continue;

      final isbn = _rows(info['industryIdentifiers'])
          .map((id) => normalizeIsbn(id['identifier']?.toString() ?? ''))
          .whereType<String>()
          .firstOrNull;
      final images = info['imageLinks'];
      final date = _text(info['publishedDate']);
      results.add(
        BookDraft(
          title: title,
          originalTitle: title,
          authors: _strings(info['authors']),
          isbn13: isbn,
          publisher: _text(info['publisher']),
          pageCount: _number(info['pageCount']),
          description: _text(info['description']),
          language: _text(info['language']),
          publishedYear: int.tryParse(date?.split('-').first ?? ''),
          coverUrl: _https(
            images is Map<String, dynamic> ? _text(images['thumbnail']) : null,
          ),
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
    final response = await _get(uri);
    if (response.statusCode == 429) {
      throw const AppException(AppStrings.bookLookupRateLimited);
    }
    if (response.statusCode != 200) {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }
    final info = _decodeObject(response)[key];
    if (info is! Map<String, dynamic> || info['title'] is! String) {
      if (googleFailure != null) throw googleFailure;
      return null;
    }
    final cover = info['cover'];
    return BookDraft(
      title: info['title'] as String,
      isbn13: isbn,
      authors: _rows(info['authors'])
          .map((item) => item['name'])
          .whereType<String>()
          .toList(),
      publisher: _rows(info['publishers'])
          .map((item) => item['name'])
          .whereType<String>()
          .firstOrNull,
      coverUrl: _https(
        _text(cover is Map<String, dynamic> ? cover['medium'] : null),
      ),
      pageCount: _number(info['number_of_pages']),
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

  Future<http.Response> _get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    try {
      return await _client
          .get(uri, headers: {'Accept': 'application/json', ...headers})
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const AppException(AppStrings.bookLookupNetworkError);
    } on http.ClientException {
      throw const AppException(AppStrings.bookLookupNetworkError);
    }
  }

  static Map<String, dynamic> _decodeObject(http.Response response) {
    try {
      final payload = jsonDecode(utf8.decode(response.bodyBytes));
      if (payload is Map<String, dynamic>) return payload;
    } on FormatException {
      throw const AppException(AppStrings.bookLookupUnavailable);
    }
    throw const AppException(AppStrings.bookLookupUnavailable);
  }

  static Iterable<Map<String, dynamic>> _rows(Object? value) =>
      value is List ? value.whereType<Map<String, dynamic>>() : const [];

  static List<String> _strings(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  static String? _text(Object? value) => value is String ? value : null;

  static int? _number(Object? value) => value is int ? value : null;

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
