import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/utils/vi_normalizer.dart';

class OcrService {
  const OcrService();

  static final _whitespace = RegExp(r'\s+');

  Future<List<String>> recognize(File image) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFile(image));
      return result.blocks
          .expand((block) => block.lines)
          .map((line) => toNfc(line.text).replaceAll(_whitespace, ' ').trim())
          .where((line) => line.isNotEmpty)
          .toList();
    } finally {
      await recognizer.close();
    }
  }
}
