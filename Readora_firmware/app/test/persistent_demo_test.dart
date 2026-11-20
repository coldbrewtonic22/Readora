import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readora/core/firebase/firebase_setup.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/stats/presentation/progress_demo_screen.dart';
import 'package:readora/features/stats/application/persistent_demo.dart';
import 'package:readora/features/stats/application/progress_demo.dart';

void main() {
  test(
    'persistent demo serializes bounded, consistent library and notebook data',
    () async {
      final fixture = buildDemoPayload(
        ProgressDemoData.seed(DateTime(2026, 11, 20)),
      );
      final counts = fixture['stats'] as Map;
      final documents = fixture['documents'] as Map;
      expect(counts['totalBooks'], 22);
      expect(counts['entryCount'], 142);
      final entries = documents.entries.where(
        (entry) => (entry.key as String).startsWith('entries/'),
      );
      expect(
        entries
            .where((entry) => (entry.value as Map)['type'] == 'quote')
            .length,
        96,
      );
      expect(counts['currentStreak'], 12);
      expect(counts['longestStreak'], 21);
      expect(documents.length, lessThan(499));
      expect(
        documents['entries/seed-white-nights']['content'],
        contains('hạnh phúc'),
      );
      final payload = encodeDemoPayload(fixture);
      expect(payload, contains('@timestamp'));
      if (const bool.fromEnvironment('CAPTURE_FIVE_DELIVERABLES')) {
        final file = File('build/five-deliverables/demo-payload.json');
        await file.parent.create(recursive: true);
        await file.writeAsString(payload);
      }
    },
  );

  testWidgets('Firebase demo replacement asks for two confirmations', (
    tester,
  ) async {
    final demo = _DemoWriter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseEnabledProvider.overrideWithValue(true),
          persistentDemoEligibleProvider.overrideWith((_) async => true),
          persistentDemoProvider.overrideWithValue(demo),
        ],
        child: const MaterialApp(home: ProgressDemoScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.profileDemoSeed));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileDemoReplace), findsOneWidget);
    expect(demo.requests, 0);
    await tester.tap(find.text(AppStrings.ocrNext));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.profileDemoReplaceAgain), findsOneWidget);
    expect(demo.requests, 0);
    await tester.tap(
      find.widgetWithText(FilledButton, AppStrings.profileDemoSeed).last,
    );
    await tester.pumpAndSettle();
    expect(demo.requests, 1);
    expect(find.text(AppStrings.profileDemoSaved), findsOneWidget);
  });
}

class _DemoWriter implements PersistentDemo {
  int requests = 0;
  @override
  Future<void> seed(ProgressDemoData demo) async {
    requests++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
