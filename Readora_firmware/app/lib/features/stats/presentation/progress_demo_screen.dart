import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../../sessions/data/sessions_repository.dart';
import '../application/persistent_demo.dart';
import '../application/progress_demo.dart';

class ProgressDemoScreen extends ConsumerStatefulWidget {
  const ProgressDemoScreen({super.key});

  @override
  ConsumerState<ProgressDemoScreen> createState() => _ProgressDemoScreenState();
}

class _ProgressDemoScreenState extends ConsumerState<ProgressDemoScreen> {
  bool _busy = false;
  bool _saved = false;

  Future<bool> _confirm(String title, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text(AppStrings.nfcCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _seed() async {
    if (_busy) return;
    if (ref.read(persistentDemoEligibleProvider).asData?.value != true) return;
    if (!await _confirm(AppStrings.profileDemoReplace, AppStrings.ocrNext) ||
        !mounted) {
      return;
    }
    if (!await _confirm(
          AppStrings.profileDemoReplaceAgain,
          AppStrings.profileDemoSeed,
        ) ||
        !mounted) {
      return;
    }
    final repository = ref.read(persistentDemoProvider);
    if (repository == null) return;
    setState(() => _busy = true);
    try {
      await repository.seed(
        ProgressDemoData.seed(ref.read(readingClockProvider)()),
      );
      if (mounted) setState(() => _saved = true);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppException
                  ? error.message
                  : AppStrings.profileDemoWriteFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(progressDemoProvider);
    final controller = ref.read(progressDemoProvider.notifier);
    final firebase = ref.watch(firebaseEnabledProvider);
    final eligible = ref.watch(persistentDemoEligibleProvider);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text(AppStrings.profileDebugTitle)),
        body: ListView(
          padding: const EdgeInsets.all(AppTokens.space16),
          children: [
            Text(
              firebase
                  ? AppStrings.profileDemoPersistentHint
                  : AppStrings.profileDemoExplanation,
            ),
            if (firebase && eligible.isLoading)
              const LinearProgressIndicator()
            else if (firebase && eligible.asData?.value != true)
              const Text(AppStrings.profileDemoAccountRequired),
            FilledButton(
              onPressed: firebase
                  ? eligible.asData?.value == true && !_busy
                        ? _seed
                        : null
                  : controller.seed,
              child: Text(
                _busy
                    ? AppStrings.profileDemoSaving
                    : AppStrings.profileDemoSeed,
              ),
            ),
            if (_saved || (!firebase && data != null)) ...[
              const SizedBox(height: AppTokens.space12),
              Text(
                _saved
                    ? AppStrings.profileDemoSaved
                    : AppStrings.profileDemoReady,
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => context.go(firebase ? '/stats' : '/stats?demo=1'),
                child: const Text(AppStrings.profileDemoStats),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () =>
                          context.go(firebase ? '/checkin' : '/checkin?demo=1'),
                child: const Text(AppStrings.profileDemoCalendar),
              ),
              if (!firebase)
                OutlinedButton(
                  onPressed: controller.clear,
                  child: const Text(AppStrings.profileDemoClear),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
