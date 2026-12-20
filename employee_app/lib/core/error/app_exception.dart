sealed class AppException implements Exception {
  const AppException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() => 'AppException($code, $statusCode): $message';
}

class NetworkException extends AppException {
  const NetworkException([super.message = 'Unable to connect to the server.'])
    : super(code: 'NETWORK_ERROR');
}

class ValidationException extends AppException {
  const ValidationException(
    super.message, {
    super.statusCode = 400,
    super.code = 'VALIDATION_ERROR',
    this.fieldErrors = const {},
  });

  final Map<String, String> fieldErrors;
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'Session expired or unauthorized.',
    String code = 'UNAUTHORIZED',
  ]) : super(statusCode: 401, code: code);
}

class ForbiddenException extends AppException {
  const ForbiddenException([
    super.message = 'You do not have permission to perform this action.',
    String code = 'FORBIDDEN',
  ]) : super(statusCode: 403, code: code);
}

class NotFoundException extends AppException {
  const NotFoundException([
    super.message = 'Requested resource was not found.',
    String code = 'NOT_FOUND',
  ]) : super(statusCode: 404, code: code);
}

class ConflictException extends AppException {
  const ConflictException([
    super.message = 'Resource conflict occurred.',
    String code = 'CONFLICT',
  ]) : super(statusCode: 409, code: code);
}

class RateLimitException extends AppException {
  const RateLimitException([
    super.message = 'Too many attempts. Please try again later.',
    String code = 'TOO_MANY_REQUESTS',
  ]) : super(statusCode: 429, code: code);
}

class ServerException extends AppException {
  const ServerException(
    super.message, {
    super.statusCode = 500,
    super.code = 'SERVER_ERROR',
  });
}

class RequestCancelledException extends AppException {
  const RequestCancelledException([super.message = 'Request was cancelled.'])
    : super(code: 'REQUEST_CANCELLED');
}
