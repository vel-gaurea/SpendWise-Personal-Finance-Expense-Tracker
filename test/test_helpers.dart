import 'package:spendwise/core/database/seed/default_categories.dart';
import 'package:spendwise/features/auth/domain/auth_session.dart';
import 'package:spendwise/features/auth/domain/user_profile.dart';
import 'package:spendwise/features/auth/presentation/auth_providers.dart';

class _TestAuthNotifier extends AuthSessionNotifier {
  _TestAuthNotifier(this._initialSession);
  final AuthSession _initialSession;

  @override
  AuthSession build() => _initialSession;
}

/// Provides a pre-authenticated session matching `DefaultCategories.localUserId`
/// for feature widget tests.
AuthSessionNotifier Function() authenticatedSessionOverride() {
  final now = DateTime.utc(2026, 12, 1);
  final profile = UserProfile(
    id: DefaultCategories.localUserId,
    email: 'test@spendwise.app',
    displayName: 'Test User',
    defaultCurrency: 'INR',
    createdAt: now,
    updatedAt: now,
  );
  return () => _TestAuthNotifier(AuthSession.authenticated(profile));
}
