import 'package:dio/dio.dart';

/// User-safe exception mapped from HTTP/network failures.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.isUnauthorized = false,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isUnauthorized;
  final bool isNetworkError;

  @override
  String toString() => message;

  /// Maps a [DioException] into a sanitized [ApiException] without exposing
  /// tokens, credentials, or internal stack traces.
  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;

    String? serverMessage;
    if (data is Map<String, dynamic>) {
      final rawMsg = data['message'];
      if (rawMsg is String && rawMsg.trim().isNotEmpty) {
        serverMessage = rawMsg.trim();
      } else if (rawMsg is List && rawMsg.isNotEmpty) {
        serverMessage = rawMsg.first.toString();
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message:
              'Request timed out. Your offline changes remain saved locally.',
          isNetworkError: true,
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Cannot reach server. Working in offline mode.',
          isNetworkError: true,
        );
      case DioExceptionType.badResponse:
        if (statusCode == 401) {
          return ApiException(
            message: serverMessage ?? 'Session expired. Please sign in again.',
            statusCode: 401,
            isUnauthorized: true,
          );
        }
        return ApiException(
          message:
              serverMessage ??
              'Server returned an error (${statusCode ?? 'unknown'}).',
          statusCode: statusCode,
        );
      case DioExceptionType.cancel:
        return const ApiException(message: 'Request was cancelled.');
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Network request failed. Please try again later.',
          isNetworkError: true,
        );
    }
  }
}
