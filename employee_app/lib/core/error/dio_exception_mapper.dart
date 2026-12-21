import 'package:dio/dio.dart';

import 'app_exception.dart';

abstract final class DioExceptionMapper {
  static AppException fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkException(
          'Unable to reach the server. Please check your connection.',
        );
      case DioExceptionType.cancel:
        return const RequestCancelledException();
      case DioExceptionType.badCertificate:
        return const NetworkException('Secure connection failed.');
      case DioExceptionType.badResponse:
        return _fromResponse(error.response);
      case DioExceptionType.unknown:
        if (error.response != null) {
          return _fromResponse(error.response);
        }
        return const NetworkException();
    }
  }

  static AppException _fromResponse(Response<dynamic>? response) {
    final statusCode = response?.statusCode ?? 500;
    final data = response?.data;

    String? code;
    String? message;
    final fieldErrors = <String, String>{};

    if (data is Map<String, dynamic>) {
      final errorObj = data['error'];
      if (errorObj is Map<String, dynamic>) {
        if (errorObj['code'] is String) {
          code = errorObj['code'] as String;
        }
        if (errorObj['message'] is String) {
          message = errorObj['message'] as String;
        }
        final details = errorObj['details'];
        if (details is List) {
          for (final item in details) {
            if (item is Map<String, dynamic>) {
              final field = item['field']?.toString();
              final msg = item['message']?.toString();
              if (field != null && msg != null) {
                fieldErrors[field] = msg;
              }
            }
          }
        }
      } else if (data['message'] is String) {
        message = data['message'] as String;
      }
    }

    var resolvedMessage = message ?? 'Request failed ($statusCode).';
    if (message == null &&
        (statusCode == 502 || statusCode == 503 || statusCode == 504)) {
      resolvedMessage =
          'The server is starting up or temporarily unavailable. '
          'Please try again in a moment.';
    }

    switch (statusCode) {
      case 400:
        return ValidationException(
          resolvedMessage,
          statusCode: 400,
          code: code ?? 'VALIDATION_ERROR',
          fieldErrors: fieldErrors,
        );
      case 401:
        return UnauthorizedException(resolvedMessage, code ?? 'UNAUTHORIZED');
      case 403:
        return ForbiddenException(resolvedMessage, code ?? 'FORBIDDEN');
      case 404:
        return NotFoundException(resolvedMessage, code ?? 'NOT_FOUND');
      case 409:
        return ConflictException(resolvedMessage, code ?? 'CONFLICT');
      case 429:
        return RateLimitException(resolvedMessage, code ?? 'TOO_MANY_REQUESTS');
      default:
        return ServerException(
          resolvedMessage,
          statusCode: statusCode,
          code: code ?? 'SERVER_ERROR',
        );
    }
  }
}
