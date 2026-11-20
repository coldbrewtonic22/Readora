import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../nfc/presentation/admin_orders_screen.dart';
import '../application/auth_providers.dart';
import '../domain/app_user.dart';

final _usersProvider = StreamProvider.autoDispose<List<AppUser>>((ref) {
  if (!ref.watch(isAdminProvider)) return Stream.value(const []);
  return ref.watch(userRepositoryProvider).watchUsers();
});

final _userProvider = StreamProvider.autoDispose.family<AppUser?, String>((
  ref,
  uid,
) {
  if (!ref.watch(isAdminProvider)) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watch(uid);
});

enum _UserFilter {
  all(AppStrings.adminUserAll),
  active(AppStrings.adminUserActive),
  locked(AppStrings.adminUserLocked),
  admin(AppStrings.adminUserAdmin);

  const _UserFilter(this.label);
  final String label;

  bool matches(AppUser user) => switch (this) {
    all => true,
    active => user.status == UserStatus.active,
    locked => user.status == UserStatus.locked,
    admin => user.role == UserRole.admin,
  };
}

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  String _query = '';
  _UserFilter _filter = _UserFilter.all;

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(_usersProvider);
    final profile = ref.watch(currentUserProvider).value;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const AdminTitle(AppStrings.nfcAdminUsers, main: true),
        actions: [
          if (profile != null)
            Padding(
              padding: const EdgeInsets.only(right: AppTokens.space16),
              child: _Avatar(profile, radius: AppTokens.space16),
            ),
        ],
      ),
      bottomNavigationBar: const AdminNavigationBar(selected: 1),
      body: users.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(_usersProvider),
            child: const Text(AppStrings.retry),
          ),
        ),
        data: (all) {
          final found = all
              .where(
                (user) =>
                    _filter.matches(user) &&
                    normalizeVi('${user.displayName} ${user.email}')
                        .contains(_query),
              )
              .toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.space16,
                  AppTokens.space8,
                  AppTokens.space16,
                  AppTokens.space8,
                ),
                child: SearchBar(
                  leading: const Icon(Symbols.search_rounded),
                  hintText: AppStrings.adminUserSearch,
                  onChanged: (value) =>
                      setState(() => _query = normalizeVi(value.trim())),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.space16,
                ),
                child: Row(
                  children: [
                    for (final filter in _UserFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: AppTokens.space8),
                        child: ChoiceChip(
                          selected: _filter == filter,
                          label: Text(
                            '${filter.label} ${all.where(filter.matches).length}',
                          ),
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space8),
              Expanded(
                child: found.isEmpty
                    ? const Center(child: Text(AppStrings.adminUserEmpty))
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.space16,
                        ),
                        itemCount: found.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final user = found[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: _Avatar(user, radius: AppTokens.space16),
                            title: Wrap(
                              spacing: AppTokens.space8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(user.displayName),
                                if (user.role == UserRole.admin)
                                  const _Badge(AppStrings.adminUserAdmin),
                                if (user.status == UserStatus.locked)
                                  const _Badge(
                                    AppStrings.adminUserLocked,
                                    locked: true,
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              _lastActive(user),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            onTap: () => context.push(
                              '/admin/users/${Uri.encodeComponent(user.uid)}',
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminUserDetailsScreen extends ConsumerStatefulWidget {
  const AdminUserDetailsScreen({required this.uid, super.key});
  final String uid;

  @override
  ConsumerState<AdminUserDetailsScreen> createState() =>
      _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState
    extends ConsumerState<AdminUserDetailsScreen> {
  bool _busy = false;

  Future<void> _change({
    UserRole? role,
    UserStatus? status,
    String? reason,
  }) async {
    final actor = ref.read(currentUidProvider);
    if (_busy || actor == null || !ref.read(isAdminProvider)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(userRepositoryProvider)
          .administer(
            actor,
            widget.uid,
            role: role,
            status: status,
            reason: reason,
          );
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.adminUserError)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lock(AppUser user) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: AppTokens.nfcScrim,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _LockSheet(user.displayName),
    );
    if (mounted && note != null) {
      await _change(status: UserStatus.locked, reason: note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(_userProvider(widget.uid));
    final actor = ref.watch(currentUidProvider);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/users');
            }
          },
        ),
        titleSpacing: AppTokens.space4,
        title: const AdminTitle(AppStrings.nfcAdminUsers),
      ),
      bottomNavigationBar: const AdminNavigationBar(selected: 1),
      body: value.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text(AppStrings.adminUserError)),
        data: (user) {
          if (user == null) {
            return const Center(child: Text(AppStrings.adminUserEmpty));
          }
          final locked = user.status == UserStatus.locked;
          final admin = user.role == UserRole.admin;
          final hours =
              (user.stats.totalReadingSec + user.stats.totalListeningSec) ~/
              3600;
          return ListView(
            padding: const EdgeInsets.all(AppTokens.space16),
            children: [
              Row(
                children: [
                  _Avatar(user, radius: AppTokens.space32 + AppTokens.space4),
                  const SizedBox(width: AppTokens.space16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                                height: 26 / 19,
                              ),
                        ),
                        Text(user.email),
                        const SizedBox(height: AppTokens.space4),
                        Wrap(
                          spacing: AppTokens.space8,
                          children: [
                            _Badge(
                              admin
                                  ? AppStrings.adminUserAdmin
                                  : AppStrings.adminUserRegular,
                            ),
                            _Badge(
                              locked
                                  ? AppStrings.adminUserLocked
                                  : AppStrings.adminUserActive,
                              locked: locked,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (locked && user.statusReason != null) ...[
                const SizedBox(height: AppTokens.space16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space12,
                    vertical: AppTokens.space20 / 2,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.light
                        ? AppTokens.nfcDangerSoft
                        : colors.errorContainer,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.adminUserReason,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.error),
                      ),
                      const SizedBox(height: AppTokens.space4),
                      Text(
                        user.statusReason!,
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: colors.error),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppTokens.space16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.space16,
                    vertical: AppTokens.space12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final data in [
                        ('${user.stats.totalBooks}', AppStrings.adminUserBooks),
                        ('$hours', AppStrings.adminUserReadHours),
                        (_lastActive(user), AppStrings.adminUserLastActive),
                      ])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data.$1,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                data.$2,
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
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.space12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Symbols.lock_outline_rounded,
                        size: AppTokens.space20,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppTokens.space12),
                      Expanded(
                        child: Text(
                          AppStrings.adminUserPrivacy,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 20 / 14,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (actor != null && actor != user.uid) ...[
                const SizedBox(height: AppTokens.space16),
                FilledButton.tonalIcon(
                  onPressed: _busy
                      ? null
                      : locked
                      ? () => _change(status: UserStatus.active)
                      : () => _lock(user),
                  icon: Icon(
                    locked ? Symbols.lock_open_rounded : Symbols.lock_rounded,
                  ),
                  label: Text(
                    locked
                        ? AppStrings.adminUserUnlock
                        : AppStrings.adminUserLock,
                  ),
                ),
                const SizedBox(height: AppTokens.space12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: colors.outlineVariant),
                    foregroundColor: colors.onSurface,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _change(
                          role: admin ? UserRole.user : UserRole.admin,
                        ),
                  icon: const Icon(Symbols.admin_panel_settings_rounded),
                  label: Text(
                    admin
                        ? AppStrings.adminUserRevoke
                        : AppStrings.adminUserGrant,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _LockSheet extends StatefulWidget {
  const _LockSheet(this.name);
  final String name;

  @override
  State<_LockSheet> createState() => _LockSheetState();
}

class _LockSheetState extends State<_LockSheet> {
  String _reason = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppTokens.space24,
          0,
          AppTokens.space24,
          AppTokens.space12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppTokens.space12),
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.outlineVariant,
                  borderRadius: BorderRadius.circular(AppTokens.radiusPill),
                ),
                child: const SizedBox(
                  width: AppTokens.space32,
                  height: AppTokens.space4,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            Text(
              AppStrings.adminUserLockTitle(widget.name),
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                height: 26 / 19,
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            Text(
              AppStrings.adminUserLockWarning(widget.name),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 20 / 14,
              ),
            ),
            const SizedBox(height: AppTokens.space16),
            Text(
              AppStrings.adminUserReasonRequired,
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: AppTokens.space8),
            TextField(
              maxLength: 250,
              minLines: 3,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: AppStrings.adminUserReasonHint,
                counterText: '',
                filled: true,
                fillColor: colors.surfaceContainerHighest,
                contentPadding: const EdgeInsets.all(AppTokens.space16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) => setState(() => _reason = value.trim()),
            ),
            const SizedBox(height: AppTokens.space16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: AppTokens.onPrimary,
                disabledBackgroundColor: colors.error.withValues(alpha: 0.38),
                disabledForegroundColor: AppTokens.onPrimary,
              ),
              onPressed: _reason.isEmpty
                  ? null
                  : () => Navigator.pop(context, _reason),
              icon: const Icon(Symbols.lock_rounded),
              label: const Text(AppStrings.adminUserLock),
            ),
            const SizedBox(height: AppTokens.space16),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(0, AppTokens.tapTarget),
              ),
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.user, {required this.radius});
  final AppUser user;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final initials = user.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.primary,
      child: Text(initials),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {this.locked = false});
  final String label;
  final bool locked;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: locked ? colors.errorContainer : colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppTokens.radiusPill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.space8,
          vertical: AppTokens.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: locked ? colors.onErrorContainer : colors.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}

String _lastActive(AppUser user) {
  final date = user.lastActiveAt?.toLocal();
  if (date == null) return AppStrings.adminUserNoActivity;
  final now = DateTime.now();
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  return switch (days) {
    <= 0 => AppStrings.adminUserToday,
    1 => AppStrings.adminUserYesterday,
    _ => AppStrings.adminUserDaysAgo(days),
  };
}
