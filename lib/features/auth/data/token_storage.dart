import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Contract for storing sensitive session tokens outside SQLite.
abstract interface class TokenStorage {
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });

  Future<void> saveActiveUserId(String userId);
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<String?> readActiveUserId();
  Future<void> clear();
}

/// Platform keychain/keystore backed [TokenStorage].
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessKey = 'spendwise_access_token';
  static const _refreshKey = 'spendwise_refresh_token';
  static const _userIdKey = 'spendwise_active_user_id';

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessKey, value: accessToken);
    await _storage.write(key: _refreshKey, value: refreshToken);
  }

  @override
  Future<void> saveActiveUserId(String userId) {
    return _storage.write(key: _userIdKey, value: userId);
  }

  @override
  Future<String?> readAccessToken() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  @override
  Future<String?> readActiveUserId() => _storage.read(key: _userIdKey);

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _userIdKey);
  }
}

/// In-memory [TokenStorage] implementation for unit and widget tests.
class MemoryTokenStorage implements TokenStorage {
  String? _access;
  String? _refresh;
  String? _userId;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<void> saveActiveUserId(String userId) async {
    _userId = userId;
  }

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<String?> readActiveUserId() async => _userId;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
    _userId = null;
  }
}
