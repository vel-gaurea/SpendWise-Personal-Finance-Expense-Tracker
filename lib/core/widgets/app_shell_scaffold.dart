import 'package:animated_icon/animated_icon.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router/app_routes.dart';
import 'spendwise_animated_icon.dart';
import 'spendwise_logo.dart';

/// Top-level navigation shell for SpendWise primary destinations.
class AppShellScaffold extends ConsumerStatefulWidget {
  const AppShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShellScaffold> createState() => _AppShellScaffoldState();
}

class _AppShellScaffoldState extends ConsumerState<AppShellScaffold> {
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

  bool _isBottomBarVisible = true;

  void _onSelectDestination(int index) {
    if (!_isBottomBarVisible) {
      setState(() => _isBottomBarVisible = true);
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      final pixels = notification.metrics.pixels;
      if (delta > 4 && pixels > 16 && _isBottomBarVisible) {
        setState(() => _isBottomBarVisible = false);
      } else if ((delta < -4 || pixels <= 8) && !_isBottomBarVisible) {
        setState(() => _isBottomBarVisible = true);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = widget.navigationShell.currentIndex;
    final currentTitle = _destinations[currentIndex].label;
    final isWide = MediaQuery.sizeOf(context).width >= 600;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      extendBody: !isWide,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SpendWiseLogo(size: 28),
            const SizedBox(width: 10),
            Text(currentTitle),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: SpendWiseAnimatedIcon(
                key: const ValueKey('appbar_settings'),
                toolTip: 'Profile & Settings',
                animateIcon: AnimateIcons.settings,
                iconType: IconType.animatedOnTap,
                size: 24,
                color: colorScheme.onSurface,
                onTap: () => context.push(AppRoutes.settings),
              ),
            ),
          ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _handleScrollNotification,
        child: isWide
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
                  Expanded(child: widget.navigationShell),
                ],
              )
            : widget.navigationShell,
      ),
      bottomNavigationBar: isWide
          ? null
          : AnimatedSlide(
              offset: _isBottomBarVisible ? Offset.zero : const Offset(0, 1.35),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: AnimatedOpacity(
                opacity: _isBottomBarVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.8,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: NavigationBar(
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
                      ),
                    ),
                  ),
                ),
              ),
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
