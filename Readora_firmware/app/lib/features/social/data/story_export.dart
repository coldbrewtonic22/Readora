import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final storyExportProvider = Provider<StoryExport>((ref) => const StoryExport());

class StoryExport {
  const StoryExport();

  static const _channel = MethodChannel('readora/story');
  static const _appId = String.fromEnvironment('READORA_META_APP_ID');

  Future<String?> save(Uint8List png) =>
      _channel.invokeMethod<String>('save', {'png': png});

  Future<bool> openInstagram(Uint8List png) async =>
      await _channel.invokeMethod<bool>('instagram', {
        'png': png,
        'appId': _appId,
      }) ??
      false;
}
