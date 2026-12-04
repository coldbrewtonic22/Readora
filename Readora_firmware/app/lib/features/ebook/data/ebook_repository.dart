import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/strings/app_strings.dart';
import '../../../core/errors/app_exception.dart';
import '../../auth/application/auth_providers.dart';
import '../domain/ebook.dart';

final ebookRepositoryProvider = Provider<EbookRepository>((ref) {
  final owner = ref.watch(activeAccountIdProvider);
  if (owner == null) throw const AppException(AppStrings.ebookUnavailable);
  return EbookRepository(owner, SharedPreferencesAsync());
});

class EbookRepository {
  EbookRepository(this._owner, this._preferences);

  static const _channel = MethodChannel('readora/ebook');
  static const _maxFileBytes = 100 * 1024 * 1024;
  final String _owner;
  final SharedPreferencesAsync _preferences;

  String _key(String id) => 'ebook:${_encoded(_owner)}:${_encoded(id)}';
  String _encoded(String value) => base64Url.encode(utf8.encode(value));

  Future<Directory> _root() async {
    final directory = await getApplicationSupportDirectory();
    return Directory('${directory.path}/ebooks/${_encoded(_owner)}')
        .create(recursive: true);
  }

  Future<EbookDocument?> pick() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'epub'],
    );
    if (picked.isEmpty) return null;
    final source = picked.single;
    final type = switch (source.extension?.toLowerCase()) {
      'pdf' => EbookFileType.pdf,
      'epub' => EbookFileType.epub,
      _ => throw const AppException(AppStrings.ebookFileError),
    };
    final path = source.path;
    if (path == null) {
      throw const AppException(AppStrings.ebookFileError);
    }
    final selected = File(path);
    final length = await selected.length();
    if (length <= 0 || length > _maxFileBytes) {
      throw const AppException(AppStrings.ebookFileError);
    }
    final root = await _root();
    final staging = await root.createTemp('import-');
    try {
      final file = await selected.copy('${staging.path}/book.${type.name}');
      final fallbackTitle = source.name.substring(
        0,
        source.name.length - type.name.length - 1,
      );
      return await _inspect(file, type, fallbackTitle);
    } catch (_) {
      await staging.delete(recursive: true);
      rethrow;
    }
  }

  Future<EbookDocument?> open(String id) async {
    final record = await _record(id);
    final name = record['file'] as String?;
    if (name == null) return null;
    final root = await _root();
    final file = File('${root.path}/$name');
    if (!await file.exists()) return null;
    final type = name.endsWith('.pdf') ? EbookFileType.pdf : EbookFileType.epub;
    return _inspect(file, type, '');
  }

  Future<EbookDocument> _inspect(
    File file,
    EbookFileType type,
    String fallbackTitle,
  ) async {
    final data = await _channel.invokeMapMethod<String, Object?>('inspect', {
      'path': file.path,
    });
    if (data == null) throw const AppException(AppStrings.ebookFileError);
    final title = data['title'] as String?;
    return EbookDocument(
      path: file.path,
      type: type,
      title: title == null || title.isEmpty ? fallbackTitle : title,
      authors: (data['authors'] as List?)?.cast<String>() ?? const [],
      pageCount: data['pages'] as int? ?? 0,
      sections: [
        for (final section in (data['chapters'] as List? ?? const []))
          EbookSection(
            section['title'] as String,
            ebookParagraphs(section['text'] as String),
          ),
      ],
    );
  }

  Future<Map<String, dynamic>> _record(String id) async {
    final json = await _preferences.getString(_key(id));
    return json == null ? {} : jsonDecode(json) as Map<String, dynamic>;
  }

  Future<bool> wouldReplace(String id, EbookDocument candidate) async {
    final record = await _record(id);
    final oldName = record['file'] as String?;
    if (oldName == null) {
      final position = await readPosition(id);
      return position.section != 0 || position.paragraph != 0;
    }
    final root = await _root();
    final old = File('${root.path}/$oldName');
    final next = File(candidate.path);
    if (!await old.exists()) {
      return record['fingerprint'] != await _fingerprint(next);
    }
    if (await old.length() != await next.length()) return true;
    final previous = await old.open();
    try {
      final proposed = await next.open();
      try {
        while (true) {
          final before = await previous.read(65536);
          final after = await proposed.read(65536);
          if (!listEquals(before, after)) return true;
          if (before.isEmpty) return false;
        }
      } finally {
        await proposed.close();
      }
    } finally {
      await previous.close();
    }
  }

  Future<String> _fingerprint(File file) async {
    var hash = 0xcbf29ce484222325;
    await for (final bytes in file.openRead()) {
      for (final byte in bytes) {
        hash = (hash ^ byte) * 0x100000001b3;
      }
    }
    return '${await file.length()}:${hash.toRadixString(16)}';
  }

  Future<EbookDocument> attach(
    String id,
    EbookDocument candidate, {
    required bool resetPosition,
  }) async {
    final root = await _root();
    final record = await _record(id);
    final oldName = record['file'] as String?;
    final source = File(candidate.path);
    final name =
        '${_encoded(id)}-${source.parent.uri.pathSegments.where((s) => s.isNotEmpty).last}.${candidate.type.name}';
    final fingerprint = await _fingerprint(source);
    final target = await source.copy('${root.path}/$name');
    try {
      await _preferences.setString(
        _key(id),
        jsonEncode({
          ...record,
          'file': name,
          'fingerprint': fingerprint,
          if (resetPosition) ...{'section': 0, 'paragraph': 0},
        }),
      );
    } catch (_) {
      await target.delete();
      rethrow;
    }
    await discard(candidate);
    if (oldName != null && oldName != name) {
      final previous = File('${root.path}/$oldName');
      if (await previous.exists()) await previous.delete();
    }
    return candidate.movedTo(target.path);
  }

  Future<void> discard(EbookDocument candidate) async {
    final staging = File(candidate.path).parent;
    if (await staging.exists()) await staging.delete(recursive: true);
  }

  Future<EbookPosition> readPosition(String id) async {
    final record = await _record(id);
    return (
      section: record['section'] as int? ?? 0,
      paragraph: record['paragraph'] as int? ?? 0,
    );
  }

  Future<void> savePosition(String id, EbookPosition position) async {
    final record = await _record(id);
    await _preferences.setString(
      _key(id),
      jsonEncode({
        ...record,
        'section': position.section,
        'paragraph': position.paragraph,
      }),
    );
  }

  Future<Uint8List> render(EbookDocument document, int page) async =>
      (await _channel.invokeMethod<Uint8List>('page', {
        'path': document.path,
        'index': page,
      }))!;

  Future<List<String>> text(EbookDocument document, int section) async {
    if (!document.isPdf) return document.sections[section].paragraphs;
    final value = await _channel.invokeMethod<String>('pageText', {
      'path': document.path,
      'index': section,
    });
    return ebookParagraphs(value ?? '');
  }

  Future<bool> prepareVoice() async =>
      await _channel.invokeMethod<bool>('voice') ?? false;

  Future<bool> speak(String text, double rate) async =>
      await _channel.invokeMethod<bool>('speak', {
        'text': text,
        'rate': rate,
      }) ??
      false;

  Future<void> stop() => _channel.invokeMethod<void>('stop');

  Future<void> voiceSettings() => _channel.invokeMethod<void>('voiceSettings');
}
