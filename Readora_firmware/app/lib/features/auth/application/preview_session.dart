import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PreviewSession { signedOut, reader, admin, locked }

const previewEnabled = bool.fromEnvironment(
  'READORA_DEMO',
  defaultValue: kDebugMode,
);

final previewSessionProvider =
    NotifierProvider<PreviewSessionController, PreviewSession>(
      PreviewSessionController.new,
    );

class PreviewSessionController extends Notifier<PreviewSession> {
  @override
  PreviewSession build() => PreviewSession.signedOut;

  void select(PreviewSession session) {
    if (previewEnabled) state = session;
  }

  void signOut() => state = PreviewSession.signedOut;
}
