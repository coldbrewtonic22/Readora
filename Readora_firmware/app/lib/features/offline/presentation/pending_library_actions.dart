import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/strings/app_strings.dart';
import '../application/library_outbox.dart';

class PendingLibraryActions extends ConsumerWidget {
  const PendingLibraryActions({
    required this.id,
    required this.failed,
    super.key,
  });
  final String id;
  final bool failed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(libraryOutboxProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          failed ? AppStrings.librarySyncFailed : AppStrings.librarySyncPending,
        ),
        if (failed && queue != null)
          TextButton(
            onPressed: () => queue.retry(id),
            child: const Text(AppStrings.retry),
          ),
        if (queue != null)
          TextButton(
            onPressed: () async {
              final discard = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text(AppStrings.libraryDiscardPending),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text(AppStrings.nfcCancel),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text(AppStrings.entriesDelete),
                    ),
                  ],
                ),
              );
              if (discard != true || !context.mounted) return;
              try {
                await queue.discard(id);
                if (context.mounted && context.canPop()) context.pop();
              } on Exception {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(AppStrings.librarySyncBusy)),
                  );
                }
              }
            },
            child: const Text(AppStrings.libraryDiscardPending),
          ),
      ],
    );
  }
}
