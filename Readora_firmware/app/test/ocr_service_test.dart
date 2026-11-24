import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readora/features/entries/data/ocr_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'OCR exposes NFC Vietnamese lines before the quote UI selects them',
    () async {
      const channel = MethodChannel('google_mlkit_text_recognizer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      var closed = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'vision#closeTextRecognizer') {
          closed = true;
          return null;
        }
        expect(call.method, 'vision#startTextRecognizer');
        expect(call.arguments['script'], 0);
        return {
          'text': 'Tô Hoài',
          'blocks': [
            {
              'text': 'Tô Hoài',
              'rect': <String, int>{},
              'recognizedLanguages': <String>[],
              'points': <Object>[],
              'lines': [
                for (final line in [
                  '  To\u0302   Hoa\u0300i ',
                  '   ',
                  ' Đọc sách ',
                ])
                  {
                    'text': line,
                    'rect': <String, int>{},
                    'recognizedLanguages': <String>[],
                    'points': <Object>[],
                    'elements': <Object>[],
                  },
              ],
            },
          ],
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final lines = await const OcrService().recognize(File('vietnamese.jpg'));
      expect(lines, ['Tô Hoài', 'Đọc sách']);
      expect(closed, isTrue);
    },
  );
}
