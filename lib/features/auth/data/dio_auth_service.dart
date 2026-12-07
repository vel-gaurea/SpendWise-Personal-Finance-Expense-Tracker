import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exceptions.dart';
import '../domain/auth_session.dart';
import '../domain/user_profile.dart';
import 'token_storage.dart';

/// Dio + secure-storage backed implementation of [AuthService].
class DioAuthService implements AuthService {
  DioAuthService({
    required this._apiClient,
    required this._tokenStorage,
    required this._userRepository,
  });

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final UserRepository _userRepository;

  @override
  Future<AuthSession> restoreSession() async {
    final accessToken = await _tokenStorage.readAccessToken();
    final savedUserId = await _tokenStorage.readActiveUserId();
    if (accessToken == null || savedUserId == null) {
      return const AuthSession.unauthenticated();
    }

    final cachedProfile = await _userRepository.getById(savedUserId);
    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/users/me',
      );
      final profile = _parseUserProfile(response.data!);
      await _userRepository.upsert(profile);
      return AuthSession.authenticated(profile);
    } on DioException catch (e) {
      final mapped = ApiException.fromDio(e);
      if (mapped.isUnauthorized) {
        await _tokenStorage.clear();
        return AuthSession.expired(message: mapped.message);
      }
      // Offline during startup: trust existing local cached profile safely.
      if (cachedProfile != null) {
        return AuthSession.authenticated(cachedProfile);
      }
      return const AuthSession.unauthenticated();
    }
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String displayName,
    required String password,
    String defaultCurrency = 'INR',
  }) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'email': email.trim(),
          'displayName': displayName.trim(),
          'password': password,
          'defaultCurrency': defaultCurrency,
        },
      );
      return await _persistAuthResponse(response.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email.trim(), 'password': password},
      );
      return await _persistAuthResponse(response.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<void> logout() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await _apiClient.dio.post<void>(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
        );
      } catch (_) {
        // Always clear local session even if server is unreachable.
      }
    }
    await _tokenStorage.clear();
  }

  @override
  Future<String> requestPasswordReset({required String email}) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/auth/forgot-password',
        data: {'email': email.trim()},
      );
      return (response.data?['message'] as String?) ??
          'Password reset instructions requested.';
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/auth/reset-password',
        data: {'token': token.trim(), 'newPassword': newPassword},
      );
      return (response.data?['message'] as String?) ??
          'Password updated successfully.';
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AuthSession> _persistAuthResponse(Map<String, dynamic> data) async {
    final accessToken = data['accessToken'] as String;
    final refreshToken = data['refreshToken'] as String;
    final profile = _parseUserProfile(data['user'] as Map<String, dynamic>);

    await _tokenStorage.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
    await _tokenStorage.saveActiveUserId(profile.id);
    await _userRepository.upsert(profile);
    return AuthSession.authenticated(profile);
  }

  UserProfile _parseUserProfile(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      email: json['email'] as String,
      displayName: json['displayName'] as String,
      defaultCurrency: (json['defaultCurrency'] as String?) ?? 'INR',
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
