import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router/app_routes.dart';
import '../../features/auth/presentation/auth_providers.dart';
import '../../features/sync/domain/sync_state.dart';
import '../../features/sync/presentation/sync_providers.dart';

/// Top-level navigation shell for SpendWise primary destinations.
class AppShellScaffold extends ConsumerWidget {
  const AppShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const List<_NavDestination> _destinations = [
    _NavDestination(
      label: 'Dashboard',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
    ),
    _NavDestination(
      label: 'Transactions',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    _NavDestination(
      label: 'Budgets',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
    ),
    _NavDestination(
      label: 'Analytics',
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights,
    ),
  ];

  void _onSelectDestination(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final currentTitle = _destinations[currentIndex].label;
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final session = ref.watch(authSessionProvider);
    final syncStatus = ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(currentTitle),
        actions: [
          if (session.isAuthenticated)
            IconButton(
              tooltip: 'Sync: ${syncStatus.phase.label}',
              icon: syncStatus.phase == SyncPhase.syncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(switch (syncStatus.phase) {
                      SyncPhase.idle =>
                        syncStatus.pendingCount > 0
                            ? Icons.cloud_upload_outlined
                            : Icons.cloud_done_outlined,
                      SyncPhase.syncing => Icons.sync,
                      SyncPhase.error => Icons.cloud_off_outlined,
                      SyncPhase.conflict => Icons.warning_amber_outlined,
                    }),
              onPressed: () => ref
                  .read(syncControllerProvider.notifier)
                  .syncIfAuthenticated(force: true),
            ),
          IconButton(
            tooltip: 'Profile & Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: currentIndex,
                  onDestinationSelected: _onSelectDestination,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final dest in _destinations)
                      NavigationRailDestination(
                        icon: Icon(dest.icon),
                        selectedIcon: Icon(dest.selectedIcon),
                        label: Text(dest.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            )
          : navigationShell,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: _onSelectDestination,
              destinations: [
                for (final dest in _destinations)
                  NavigationDestination(
                    icon: Icon(dest.icon),
                    selectedIcon: Icon(dest.selectedIcon),
                    label: dest.label,
                  ),
              ],
            ),
    );
  }
}

class _NavDestination {
  const _NavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
