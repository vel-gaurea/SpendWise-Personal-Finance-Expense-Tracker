import 'package:dio/dio.dart';

import '../../features/auth/data/token_storage.dart';

/// Default API base URL; override via `--dart-define=API_BASE_URL=...`.
const String kDefaultApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000/api/v1',
);

/// Callback invoked when refresh fails and the authenticated session must expire.
typedef SessionExpiredCallback = Future<void> Function();

/// Configures the [Dio] HTTP client with timeouts, auth headers, and
/// single-flight refresh retry on 401 responses.
class ApiClient {
  ApiClient({
    required this._tokenStorage,
    String baseUrl = kDefaultApiBaseUrl,
    this._onSessionExpired,
    Dio? dio,
  }) : dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               headers: const {'Content-Type': 'application/json'},
             ),
           ) {
    this.dio.interceptors.add(_AuthInterceptor(this));
  }

  final Dio dio;
  final TokenStorage _tokenStorage;
  final SessionExpiredCallback? _onSessionExpired;

  Future<String?>? _inFlightRefresh;

  Future<String?> _refreshAccessToken() {
    final existing = _inFlightRefresh;
    if (existing != null) return existing;

    final future = _performRefresh();
    _inFlightRefresh = future;
    future.whenComplete(() {
      if (identical(_inFlightRefresh, future)) {
        _inFlightRefresh = null;
      }
    });
    return future;
  }

  Future<String?> _performRefresh() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }

    try {
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: dio.options.baseUrl,
          connectTimeout: dio.options.connectTimeout,
          receiveTimeout: dio.options.receiveTimeout,
          headers: const {'Content-Type': 'application/json'},
        ),
      );
      final response = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data;
      if (data == null) return null;
      final newAccess = data['accessToken'] as String?;
      final newRefresh = data['refreshToken'] as String?;
      if (newAccess == null || newRefresh == null) return null;

      await _tokenStorage.saveTokens(
        accessToken: newAccess,
        refreshToken: newRefresh,
      );
      return newAccess;
    } catch (_) {
      await _tokenStorage.clear();
      if (_onSessionExpired != null) {
        await _onSessionExpired();
      }
      return null;
    }
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._client);

  final ApiClient _client;

  static const _retriedKey = '_retriedAfterRefresh';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final path = options.path;
    final isPublicAuth =
        path.endsWith('/auth/login') ||
        path.endsWith('/auth/register') ||
        path.endsWith('/auth/refresh') ||
        path.endsWith('/auth/forgot-password') ||
        path.endsWith('/auth/reset-password');

    if (!isPublicAuth) {
      final token = await _client._tokenStorage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final response = err.response;
    final options = err.requestOptions;
    final alreadyRetried = options.extra[_retriedKey] == true;
    final isAuthEndpoint =
        options.path.endsWith('/auth/login') ||
        options.path.endsWith('/auth/refresh');

    if (response?.statusCode == 401 && !alreadyRetried && !isAuthEndpoint) {
      final refreshed = await _client._refreshAccessToken();
      if (refreshed != null) {
        options.extra[_retriedKey] = true;
        options.headers['Authorization'] = 'Bearer $refreshed';
        try {
          final retriedResponse = await _client.dio.fetch<dynamic>(options);
          handler.resolve(retriedResponse);
          return;
        } on DioException catch (retryErr) {
          handler.next(retryErr);
          return;
        }
      }
    }

    handler.next(err);
  }
}
