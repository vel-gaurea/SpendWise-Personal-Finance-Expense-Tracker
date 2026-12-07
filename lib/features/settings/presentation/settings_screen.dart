import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/utils/app_date_utils.dart';
import '../../../core/utils/csv_exporter.dart';
import '../../../core/utils/money_utils.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../categories/presentation/category_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../sync/domain/sync_state.dart';
import '../../sync/presentation/sync_providers.dart';

/// Profile and application settings screen.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign out?',
      message:
          'Your synced cloud session will be cleared from this device. '
          'Offline records stay safe in local storage.',
      confirmLabel: 'Sign Out',
    );
    if (!confirmed) return;
    await ref.read(authSessionProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final session = ref.watch(authSessionProvider);
    final syncStatus = ref.watch(syncControllerProvider);
    final defaultCurrency = ref.watch(defaultCurrencyProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        child: Text(
                          session.user?.displayName.isNotEmpty == true
                              ? session.user!.displayName[0].toUpperCase()
                              : 'U',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.user?.displayName ?? 'User',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (session.user != null)
                              Text(
                                session.user!.email,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _confirmLogout(context, ref),
                    icon: const Icon(Icons.logout),
                    label: const Text('Sign Out'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (session.isAuthenticated) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Synchronization',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: syncStatus.phase == SyncPhase.syncing
                              ? null
                              : () => ref
                                    .read(syncControllerProvider.notifier)
                                    .syncIfAuthenticated(force: true),
                          icon: const Icon(Icons.sync, size: 18),
                          label: const Text('Sync Now'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Status: ${syncStatus.phase.label} · '
                      '${syncStatus.pendingCount} pending · '
                      '${syncStatus.conflictCount} conflicts',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (syncStatus.lastSyncedAt != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Last synced: '
                        '${AppDateUtils.formatDateTime(syncStatus.lastSyncedAt!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if (syncStatus.lastError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        syncStatus.lastError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Appearance',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                        icon: Icon(Icons.brightness_auto_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                        icon: Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                        icon: Icon(Icons.dark_mode_outlined),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (selection) {
                      ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(selection.first);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Default Currency & Export',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue:
                        MoneyUtils.supportedCurrencies.containsKey(
                          defaultCurrency,
                        )
                        ? defaultCurrency
                        : MoneyUtils.defaultCurrencyCode,
                    decoration: const InputDecoration(
                      labelText: 'Default Currency',
                    ),
                    items: [
                      for (final spec in MoneyUtils.supportedCurrencies.values)
                        DropdownMenuItem(
                          value: spec.code,
                          child: Text('${spec.code} (${spec.symbol})'),
                        ),
                    ],
                    onChanged: (value) async {
                      if (value == null) return;
                      final userId = ref.read(activeUserIdProvider);
                      final repo = ref.read(userRepositoryProvider);
                      final profile = await repo.getById(userId);
                      if (profile != null) {
                        await repo.upsert(
                          profile.copyWith(
                            defaultCurrency: value,
                            updatedAt: DateTime.now().toUtc(),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final txs =
                          ref
                              .read(allActiveTransactionsProvider)
                              .asData
                              ?.value ??
                          const [];
                      final cats = ref.read(categoryMapProvider);
                      final csv = CsvExporter.exportTransactions(
                        transactions: txs,
                        categories: cats,
                      );
                      await Clipboard.setData(ClipboardData(text: csv));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Copied ${txs.length} transactions as CSV.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Copy Transactions CSV'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
