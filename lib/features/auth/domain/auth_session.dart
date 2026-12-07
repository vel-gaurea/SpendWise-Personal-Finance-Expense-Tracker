import 'user_profile.dart';

/// Authentication/session lifecycle states.
enum AuthStatus { restoring, unauthenticated, authenticated, expired }

/// Immutable authentication state exposed to the app shell and route guards.
class AuthSession {
  const AuthSession({required this.status, this.user, this.message});

  const AuthSession.restoring() : this(status: AuthStatus.restoring);

  const AuthSession.unauthenticated({String? message})
    : this(status: AuthStatus.unauthenticated, message: message);

  const AuthSession.authenticated(UserProfile user)
    : this(status: AuthStatus.authenticated, user: user);

  const AuthSession.expired({String? message})
    : this(status: AuthStatus.expired, message: message);

  final AuthStatus status;
  final UserProfile? user;
  final String? message;

  bool get isRestoring => status == AuthStatus.restoring;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;
}

/// Contract for remote authentication and session restoration.
abstract interface class AuthService {
  Future<AuthSession> restoreSession();

  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
    String defaultCurrency = 'INR',
  });

  Future<AuthSession> login({required String email, required String password});

  Future<void> logout();

  Future<String> requestPasswordReset({required String email});

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  });
}
