import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/app/theme/tokens.dart';
import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/books/application/books_providers.dart';
import 'package:readora/features/books/domain/book.dart';
import 'package:readora/features/checkin/application/checkin_service.dart';
import 'package:readora/features/entries/data/entries_repository.dart';
import 'package:readora/features/sessions/data/sessions_repository.dart';
import 'package:readora/features/auth/application/auth_actions.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/domain/app_user.dart';

import 'profile_dialogs.dart';

class ReaderProfileScreen extends ConsumerWidget {
  const ReaderProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProvider).value;
    final books = ref.watch(booksStreamProvider).value ?? [];
    final entries = ref.watch(entriesStreamProvider).value ?? [];
    final sessions = ref.watch(sessionHistoryProvider).value ?? [];
    final checkins = ref.watch(checkinsProvider).value ?? [];
    final name = profile?.displayName ?? AppStrings.profileTitle;
    final photo = Uri.tryParse(profile?.photoUrl ?? '');
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .reversed
        .take(2)
        .toList()
        .reversed
        .map((word) => word.characters.firstOrNull ?? '')
        .join()
        .toUpperCase();
    final streak = computeStreak(
      checkins.where((item) => item.qualified).map((item) => item.date).toSet(),
      DateTime.now(),
    );
    final stats = [
      (books.length, AppStrings.profileBooks),
      (
        books.where((book) => book.status == BookStatus.finished).length,
        AppStrings.statsFinished,
      ),
      (
        sessions
                .where((item) => !item.isActive)
                .fold<int>(0, (sum, item) => sum + item.activeSec) ~/
            3600,
        AppStrings.statsHours,
      ),
      (entries.length, AppStrings.statsEntries),
      (streak.current, AppStrings.checkinStreak),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.profileTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              radius: AppTokens.space32,
              foregroundImage:
                  photo?.scheme == 'https' && photo?.hasAuthority == true
                  ? NetworkImage(photo.toString())
                  : null,
              child: Text(initials),
            ),
            title: Text(name, style: Theme.of(context).textTheme.titleLarge),
            subtitle: profile == null ? null : Text(profile.email),
            trailing: profile == null
                ? null
                : IconButton(
                    tooltip: AppStrings.entriesEdit,
                    onPressed: () => _rename(context, ref, profile),
                    icon: const Icon(Symbols.edit_rounded),
                  ),
          ),
          const SizedBox(height: AppTokens.space16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space16),
              child: Wrap(
                spacing: AppTokens.space16,
                runSpacing: AppTokens.space12,
                children: [
                  for (final value in stats)
                    SizedBox(
                      width: AppTokens.space48 * 1.7,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${value.$1}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            value.$2,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space16),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final link in [
                  (AppStrings.deviceMine, Symbols.router_rounded, '/devices'),
                  (
                    AppStrings.nfcBookmark,
                    Symbols.bookmark_rounded,
                    '/bookmarks',
                  ),
                  (
                    AppStrings.nfcMyOrders,
                    Symbols.local_shipping_rounded,
                    '/bookmarks/orders',
                  ),
                  (
                    AppStrings.sessionHistory,
                    Symbols.history_rounded,
                    '/read/history',
                  ),
                  (
                    AppStrings.profileSettings,
                    Symbols.settings_rounded,
                    '/settings',
                  ),
                ])
                  ListTile(
                    leading: Icon(link.$2),
                    title: Text(link.$1),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () => context.push(link.$3),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
          if (profile?.role == UserRole.admin) ...[
            OutlinedButton.icon(
              onPressed: () => context.go('/admin'),
              icon: const Icon(Symbols.admin_panel_settings_rounded),
              label: const Text(AppStrings.administration),
            ),
            const SizedBox(height: AppTokens.space8),
          ],
          OutlinedButton.icon(
            onPressed: ref.read(authActionsProvider).signOut,
            icon: const Icon(Symbols.logout_rounded),
            label: const Text(AppStrings.signOut),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    AppUser profile,
  ) async {
    final name = await showProfileTextDialog(
      context,
      AppStrings.profileName,
      profile.displayName,
      maxLength: 50,
    );
    if (!context.mounted || name == null || name.trim().isEmpty) return;
    try {
      await ref
          .read(userRepositoryProvider)
          .updateProfile(profile.uid, displayName: name);
    } on Exception {
      if (context.mounted) showProfileSaveError(context);
    }
  }
}
