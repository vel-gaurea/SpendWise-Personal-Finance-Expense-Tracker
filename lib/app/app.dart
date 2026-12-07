import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/presentation/auth_providers.dart';
import '../features/sync/presentation/sync_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root SpendWise application widget wired to Riverpod, GoRouter, and sync hooks.
class SpendWiseApp extends ConsumerStatefulWidget {
  const SpendWiseApp({super.key, this.enablePlatformListeners = true});

  /// Can be disabled in isolated widget tests if platform channels are unwanted.
  final bool enablePlatformListeners;

  @override
  ConsumerState<SpendWiseApp> createState() => _SpendWiseAppState();
}

class _SpendWiseAppState extends ConsumerState<SpendWiseApp>
    with WidgetsBindingObserver {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_bootstrapSessionAndSync);

    if (widget.enablePlatformListeners) {
      try {
        _connectivitySub = Connectivity().onConnectivityChanged.listen((
          results,
        ) {
          final hasNetwork = results.any((r) => r != ConnectivityResult.none);
          if (hasNetwork && mounted) {
            ref.read(syncControllerProvider.notifier).syncIfAuthenticated();
          }
        });
      } catch (_) {
        // Connectivity plugin unavailable in unit-test VM; ignore safely.
      }
    }
  }

  Future<void> _bootstrapSessionAndSync() async {
    if (ref.read(authSessionProvider).isRestoring) {
      await ref.read(authSessionProvider.notifier).restoreSession();
    }
    if (mounted) {
      await ref.read(syncControllerProvider.notifier).syncIfAuthenticated();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(syncControllerProvider.notifier).syncIfAuthenticated();
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'SpendWise',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      scrollBehavior: const _SpendWiseScrollBehavior(),
      routerConfig: router,
    );
  }
}

class _SpendWiseScrollBehavior extends MaterialScrollBehavior {
  const _SpendWiseScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}
