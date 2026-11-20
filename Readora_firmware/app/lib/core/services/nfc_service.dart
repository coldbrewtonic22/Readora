import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final nfcServiceProvider = Provider<NfcService>((_) => NfcService());

class NfcService {
  static const _channel = MethodChannel('readora/nfc_intent');
  final _writing = StreamController<void>.broadcast();
  Stream<void> get writing => _writing.stream;

  Future<String?> writeReadoraTag(String tagId) =>
      _channel.invokeMethod<String>('writeTag', {'tagId': tagId});

  Future<bool> cancelWrite() async =>
      await _channel.invokeMethod<bool>('cancelWrite') ?? true;

  static final _tagId = RegExp(r'^[a-z0-9]{12}$');

  static bool isValidTagId(String id) =>
      _tagId.hasMatch(id) || (kDebugMode && id == 'test123');

  static String? _parseTagUri(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'readora' ||
        uri.authority != 'tag' ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.pathSegments.length != 1) {
      return null;
    }
    final tagId = uri.pathSegments.single;
    return isValidTagId(tagId) && uri.path == '/$tagId' ? tagId : null;
  }

  Future<bool> isAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  Stream<String> launchTagIds() {
    late final StreamController<String> stream;

    Future<void> drainPendingTag() async {
      try {
        final uri = await _channel.invokeMethod<String>('takePendingTag');
        if (uri == null || stream.isClosed || !stream.hasListener) return;
        final tagId = _parseTagUri(uri);
        if (tagId != null) stream.add(tagId);
      } on MissingPluginException {
        // Widget tests and platforms without the Android bridge have no NFC events.
      } on PlatformException catch (error, stack) {
        if (stream.hasListener) stream.addError(error, stack);
      }
    }

    stream = StreamController<String>(
      onListen: () {
        _channel.setMethodCallHandler((call) async {
          if (call.method == 'tagAvailable') await drainPendingTag();
          if (call.method == 'tagWriting') _writing.add(null);
        });
        unawaited(drainPendingTag());
      },
      onCancel: () {
        _channel.setMethodCallHandler(null);
      },
    );
    return stream.stream;
  }
}
