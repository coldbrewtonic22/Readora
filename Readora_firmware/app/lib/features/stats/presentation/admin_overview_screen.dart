import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import 'package:readora/core/strings/app_strings.dart';
import 'package:readora/features/auth/application/auth_actions.dart';
import 'package:readora/features/auth/application/auth_providers.dart';
import 'package:readora/features/auth/domain/app_user.dart';
import 'package:readora/features/devices/data/devices_repository.dart';
import 'package:readora/features/nfc/application/tag_orders.dart';
import 'package:readora/features/nfc/domain/tag_order.dart';
import 'package:readora/features/nfc/presentation/admin_orders_screen.dart';
import 'package:readora/app/theme/tokens.dart';

final _accounts = StreamProvider.autoDispose<List<AppUser>>((ref) {
  if (!ref.watch(isAdminProvider)) return Stream.value(const []);
  return ref.watch(userRepositoryProvider).watchUsers();
});

class AdminOverviewScreen extends ConsumerWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(_accounts).value ?? [];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profile = ref.watch(currentUserProvider).value;
    final initials = (profile?.displayName ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final panel = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      side: BorderSide(color: colors.outlineVariant),
    );
    final bookCount = users.fold<int>(
      0,
      (total, user) => total + user.stats.totalBooks,
    );
    final devices = ref.watch(devicesProvider(true)).value ?? [];
    final orders = (ref.watch(adminTagOrdersProvider).value ?? [])
        .where((order) => order.status == TagOrderStatus.pending)
        .toList();
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 7));
    final active = users
        .where((user) => user.lastActiveAt?.isAfter(cutoff) == true)
        .length;
    final onlineByDevice = ref.watch(adminDeviceOnlineProvider).value;
    final online = devices
        .where((device) => onlineByDevice?[device.id] == true)
        .length;
    final hours =
        users.fold<int>(
          0,
          (total, user) =>
              total + user.stats.totalReadingSec + user.stats.totalListeningSec,
        ) ~/
        3600;
    final date = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - 1) - 49,
    );
    final locations = List.generate(
      8,
      (i) => DateTime(date.year, date.month, date.day + i * 7),
    );
    final values = locations
        .map(
          (date) => users.where((user) {
            final created = user.createdAt?.toLocal();
            final end = DateTime(date.year, date.month, date.day + 7);
            return created != null &&
                !created.isBefore(date) &&
                created.isBefore(end);
          }).length,
        )
        .toList();
    final top = values.fold<int>(
      1,
      (largest, value) => value > largest ? value : largest,
    );
    final metrics = [
      (
        Symbols.group_rounded,
        '${users.length}',
        AppStrings.adminAccounts,
        AppStrings.adminActiveUsers(active),
        '/admin/users',
      ),
      (
        Symbols.menu_book_rounded,
        '$bookCount',
        AppStrings.profileBooks,
        '',
        '',
      ),
      (Symbols.timer_rounded, '$hours', AppStrings.statsHours, '', ''),
      (
        Symbols.router_rounded,
        '$online/${devices.length}',
        AppStrings.adminOnlineDevices,
        '',
        '/admin/devices',
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const AdminTitle(AppStrings.adminOverview, main: true),
        actions: [
          PopupMenuButton<bool>(
            tooltip: AppStrings.profileTitle,
            onSelected: (showGenres) {
              if (showGenres) {
                context.push('/admin/genres');
              } else {
                ref.read(authActionsProvider).signOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: true, child: Text(AppStrings.adminGenres)),
              PopupMenuItem(value: false, child: Text(AppStrings.signOut)),
            ],
            icon: CircleAvatar(
              radius: AppTokens.space16,
              backgroundColor: colors.primaryContainer,
              foregroundColor: colors.primary,
              child: initials.isEmpty
                  ? const Icon(Symbols.person_rounded, size: AppTokens.space16)
                  : Text(initials, style: theme.textTheme.labelMedium),
            ),
          ),
          const SizedBox(width: AppTokens.space8),
        ],
      ),
      bottomNavigationBar: const AdminNavigationBar(selected: 0),
      body: ListView(
        padding: const EdgeInsets.all(AppTokens.space16),
        children: [
          for (var start = 0; start < metrics.length; start += 2) ...[
            if (start > 0) const SizedBox(height: AppTokens.space12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, metric)
                      in metrics.skip(start).take(2).indexed) ...[
                    if (index > 0) const SizedBox(width: AppTokens.space12),
                    Expanded(
                      child: Material(
                        color: colors.surface,
                        shape: panel,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: metric.$5.isEmpty
                              ? null
                              : () => context.push(metric.$5),
                          child: Padding(
                            padding: const EdgeInsets.all(AppTokens.space12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  metric.$1,
                                  size: AppTokens.space20,
                                  color: colors.primary,
                                ),
                                const SizedBox(height: AppTokens.space4),
                                Text(
                                  metric.$2,
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: AppTokens.space4),
                                Text(
                                  metric.$3,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                if (metric.$4.isNotEmpty) ...[
                                  const SizedBox(height: AppTokens.space4),
                                  Text(
                                    metric.$4,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space12),
          Material(
            color: AppTokens.nfcLampSoft,
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(
                Symbols.local_shipping_rounded,
                color: AppTokens.nfcLampInk,
              ),
              title: Text(
                AppStrings.adminPendingOrders(orders.length),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTokens.nfcLampInk,
                ),
              ),
              subtitle: orders.isEmpty
                  ? null
                  : Text(
                      orders.take(3).map((order) => order.code).join(' · '),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppTokens.nfcLampInk,
                      ),
                    ),
              trailing: const Icon(
                Symbols.chevron_right_rounded,
                color: AppTokens.nfcLampInk,
              ),
              onTap: () => context.push('/admin/orders'),
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          Material(
            color: colors.surface,
            shape: panel,
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.adminNewUsers,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppTokens.space16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppTokens.space20,
                          right: AppTokens.space8,
                        ),
                        child: SizedBox(
                          height: AppTokens.space48 + AppTokens.space8,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('$top', style: theme.textTheme.bodySmall),
                              Text('0', style: theme.textTheme.bodySmall),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          children: [
                            for (final y in [
                              AppTokens.space24,
                              AppTokens.space24 + AppTokens.space48,
                            ])
                              Positioned(
                                top: y,
                                left: 0,
                                right: 0,
                                child: Divider(
                                  color: colors.outlineVariant,
                                  height: 1,
                                ),
                              ),
                            Row(
                              children: [
                                for (final (index, count) in values.indexed)
                                  Expanded(
                                    child: Column(
                                      children: [
                                        SizedBox(
                                          height:
                                              AppTokens.space24 +
                                              AppTokens.space48,
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.end,
                                            children: [
                                              Flexible(
                                                child: FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    '$count',
                                                    style: theme
                                                        .textTheme
                                                        .bodySmall,
                                                  ),
                                                ),
                                              ),
                                              if (count > 0)
                                                Container(
                                                  width: AppTokens.radiusMd,
                                                  height:
                                                      AppTokens.space48 *
                                                      count /
                                                      top,
                                                  decoration: BoxDecoration(
                                                    color: colors.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          AppTokens.space4,
                                                        ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(
                                          height: AppTokens.space4,
                                        ),
                                        SizedBox(
                                          height: AppTokens.space32,
                                          child: Align(
                                            alignment: index.isEven
                                                ? Alignment.topCenter
                                                : Alignment.bottomCenter,
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                '${locations[index].day}/${locations[index].month}',
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          OutlinedButton.icon(
            onPressed: () => context.go('/home'),
            icon: const Icon(Symbols.menu_book_rounded),
            label: const Text(AppStrings.continueAsReader),
          ),
        ],
      ),
    );
  }
}
