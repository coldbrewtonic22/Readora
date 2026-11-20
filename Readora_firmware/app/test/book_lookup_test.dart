import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:readora/core/errors/app_exception.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/core/utils/isbn.dart';
import 'package:readora/features/books/domain/book.dart';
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
      final service = BookLookupService(
        MockClient((request) async {
          if (request.url.host == 'www.googleapis.com') {
            return http.Response('{}', 429);
          }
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
    },
  );
}
