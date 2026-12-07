import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/network/api_client.dart';
import '../data/dio_auth_service.dart';
import '../data/token_storage.dart';
import '../domain/auth_session.dart';

/// Secure token storage provider (overridable in tests).
final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

/// Configured Dio API client with Bearer token & refresh-on-401 support.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    tokenStorage: ref.watch(tokenStorageProvider),
    onSessionExpired: () async {
      ref.read(authSessionProvider.notifier).markExpired();
    },
  );
});

/// Remote authentication service provider.
final authServiceProvider = Provider<AuthService>((ref) {
  return DioAuthService(
    apiClient: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
    userRepository: ref.watch(userRepositoryProvider),
  );
});

/// Holds the active authentication/session state for SpendWise.
class AuthSessionNotifier extends Notifier<AuthSession> {
  @override
  AuthSession build() => const AuthSession.restoring();

  Future<void> restoreSession() async {
    try {
      final restored = await ref.read(authServiceProvider).restoreSession();
      if (ref.mounted) {
        state = restored;
      }
    } catch (_) {
      if (ref.mounted) {
        state = const AuthSession.unauthenticated();
      }
    }
  }

  Future<void> register({
    required String email,
    required String displayName,
    required String password,
    String defaultCurrency = 'INR',
  }) async {
    final session = await ref
        .read(authServiceProvider)
        .register(
          email: email,
          displayName: displayName,
          password: password,
          defaultCurrency: defaultCurrency,
        );
    if (ref.mounted) {
      state = session;
    }
  }

  Future<void> login({required String email, required String password}) async {
    final session = await ref
        .read(authServiceProvider)
        .login(email: email, password: password);
    if (ref.mounted) {
      state = session;
    }
  }

  Future<void> logout() async {
    await ref.read(authServiceProvider).logout();
    if (ref.mounted) {
      state = const AuthSession.unauthenticated();
    }
  }

  void markExpired() {
    if (ref.mounted) {
      state = const AuthSession.expired(
        message: 'Your session expired. Please sign in again.',
      );
    }
  }
}

final authSessionProvider = NotifierProvider<AuthSessionNotifier, AuthSession>(
  AuthSessionNotifier.new,
);
