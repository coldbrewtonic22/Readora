import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/utils/isbn.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/books/presentation/add_book_screen.dart';
import 'package:readora/features/lookup/data/book_lookup.dart';

void main() {
  const isbn = '9786043541380';

  test(
    'A spaced ISBN is normalized and an empty lookup returns null',
    () async {
      final normalized = normalizeIsbn('978 604 354 138 0');
      expect(normalized, isbn);
      final service = BookLookupService(
        MockClient((request) async {
          if (request.url.host == 'www.googleapis.com') {
            expect(request.url.queryParameters['q'], 'isbn:$isbn');
            return http.Response('{"totalItems":0}', 200);
          }
          expect(request.url.queryParameters['bibkeys'], 'ISBN:$isbn');
          return http.Response('{}', 200);
        }),
      );
      expect(await service.byIsbn(normalized!), isNull);
    },
  );

  test(
    'ISBN lookup reports quota failure if the fallback has no match',
    () async {
      final service = BookLookupService(
        MockClient((request) async {
          return request.url.host == 'www.googleapis.com'
              ? http.Response('{}', 429)
              : http.Response('{}', 200);
        }),
      );
      await expectLater(
        service.byIsbn(isbn),
        throwsA(
          isA<AppException>().having(
            (error) => error.message,
            'message',
            AppStrings.bookLookupRateLimited,
          ),
        ),
      );
    },
  );

  test(
    'ISBN lookup still uses Open Library when Google Books is limited',
    () async {
      const sampleIsbn = '9781627790369';
      final hosts = <String>[];
      final service = BookLookupService(
        MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'www.googleapis.com') {
            return http.Response('{}', 429);
          }
          expect(request.url.path, '/api/books');
          expect(request.url.queryParameters, {
            'bibkeys': 'ISBN:$sampleIsbn',
            'jscmd': 'data',
            'format': 'json',
          });
          return http.Response(
            jsonEncode({
              'ISBN:$sampleIsbn': {'title': 'Algorithms to Live By'},
            }),
            200,
          );
        }),
      );
      final result = await service.byIsbn(sampleIsbn);
      expect(result?.isbn13, sampleIsbn);
      expect(result?.title, 'Algorithms to Live By');
      expect(result?.source, BookSource.openLibrary);
      expect(hosts, ['www.googleapis.com', 'openlibrary.org']);
    },
  );

  test(
    'Search sends the configured key and reads Vietnamese JSON safely',
    () async {
      const term = 'intitle:Dế Mèn phiêu lưu ký';
      const currentKey = String.fromEnvironment('GOOGLE_BOOKS_API_KEY');
      const legacyKey = String.fromEnvironment('READORA_GOOGLE_BOOKS_KEY');
      const releaseSha1 = String.fromEnvironment('READORA_RELEASE_SHA1');
      final key = currentKey.trim().isEmpty
          ? legacyKey.trim()
          : currentKey.trim();
      final lookup = BookLookupService(
        MockClient((request) async {
          expect(request.url.queryParameters['q'], term);
          expect(request.url.queryParameters['maxResults'], '20');
          expect(
            request.url.queryParameters['key'] == (key.isEmpty ? null : key),
            isTrue,
          );
          expect(request.headers['accept'], 'application/json');
          if (key.isNotEmpty && releaseSha1.isNotEmpty) {
            expect(request.headers['x-android-package'], 'com.readora.app');
            expect(request.headers['x-android-cert'], releaseSha1);
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'items': [
                  null,
                  {'volumeInfo': 'invalid'},
                  {
                    'volumeInfo': {
                      'title': 'Dế Mèn phiêu lưu ký',
                      'authors': ['Tô Hoài', null],
                      'imageLinks': null,
                      'publishedDate': null,
                    },
                  },
                ],
              }),
            ),
            200,
          );
        }),
      );
      final book = (await lookup.search(term)).single;
      expect(book.title, 'Dế Mèn phiêu lưu ký');
      expect(book.authors, ['Tô Hoài']);
      expect(book.coverUrl, isNull);
      expect(book.publishedYear, isNull);
    },
  );

  test('Search reports transport and permission failures distinctly', () async {
    final forbidden = BookLookupService(
      MockClient((_) async => http.Response('{}', 403)),
    );
    final offline = BookLookupService(
      MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(
      forbidden.search('intitle:Readora'),
      throwsA(
        isA<AppException>()
            .having((error) => error.code, 'code', '403')
            .having(
              (error) => error.message,
              'message',
              AppStrings.googleBooksForbidden,
            ),
      ),
    );
    await expectLater(
      offline.search('intitle:Readora'),
      throwsA(
        isA<AppException>().having(
          (error) => error.message,
          'message',
          AppStrings.bookLookupNetworkError,
        ),
      ),
    );
  });

  testWidgets('U04 keeps the rate-limit message and explains key setup', (
    tester,
  ) async {
    var requests = 0;
    final lookup = BookLookupService(
      MockClient((_) async {
        requests++;
        return http.Response('{}', 429);
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [bookLookupServiceProvider.overrideWithValue(lookup)],
        child: const MaterialApp(home: AddBookScreen()),
      ),
    );
    await tester.tap(find.text(AppStrings.bookSearchSource));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dế Mèn');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(requests, 1);
    expect(
      find.textContaining(AppStrings.bookLookupRateLimited),
      findsOneWidget,
    );
    expect(
      find.textContaining(AppStrings.googleBooksApiKeySetup),
      lookup.hasGoogleBooksApiKey ? findsNothing : findsOneWidget,
    );
    expect(find.text('Không tìm thấy sách'), findsNothing);
    expect(find.text(AppStrings.retry), findsOneWidget);
  });

  testWidgets('U04 tries the author after a title with no matches', (
    tester,
  ) async {
    final queries = <String?>[];
    final lookup = BookLookupService(
      MockClient((request) async {
        queries.add(request.url.queryParameters['q']);
        return queries.length == 1
            ? http.Response('{"totalItems":0}', 200)
            : http.Response(
                '{"items":[{"volumeInfo":{"title":"A book by this author"}}]}',
                200,
              );
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [bookLookupServiceProvider.overrideWithValue(lookup)],
        child: const MaterialApp(home: AddBookScreen()),
      ),
    );
    await tester.tap(find.text(AppStrings.bookSearchSource));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tô Hoài');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    expect(queries, ['intitle:Tô Hoài', 'inauthor:Tô Hoài']);
    expect(find.text('A book by this author'), findsOneWidget);
  });
}
