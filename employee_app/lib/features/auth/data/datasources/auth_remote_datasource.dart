import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../../../../core/domain/entities/user_role.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/error/dio_exception_mapper.dart';
import '../../../../core/network/dio_client.dart';
import '../models/auth_session_result_model.dart';
import '../models/auth_user_model.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return AuthRemoteDataSourceImpl(dio: ref.watch(dioClientProvider));
});

abstract interface class AuthRemoteDataSource {
  Future<AuthSessionResultModel> login({
    required String email,
    required String password,
    String? deviceName,
    UserRole? role,
  });

  Future<AuthSessionResultModel> refresh({required String refreshToken});

  Future<AuthUserModel> getProfile();

  Future<void> logout({required String refreshToken});

  Future<int> logoutAll();

  Future<String> forgotPassword({required String email});

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  });

  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  });
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  AuthRemoteDataSourceImpl({required this._dio});

  final Dio _dio;

  @override
  Future<AuthSessionResultModel> login({
    required String email,
    required String password,
    String? deviceName,
    UserRole? role,
  }) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.login,
        data: {
          'email': email.trim().toLowerCase(),
          'password': password,
          if (deviceName != null && deviceName.trim().isNotEmpty)
            'deviceName': deviceName.trim(),
          if (role != null) 'role': role.apiValue,
        },
      );
      final data = _extractDataMap(response.data);
      return AuthSessionResultModel.fromJson(data);
    });
  }

  @override
  Future<AuthSessionResultModel> refresh({required String refreshToken}) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );
      final data = _extractDataMap(response.data);
      return AuthSessionResultModel.fromJson(data);
    });
  }

  @override
  Future<AuthUserModel> getProfile() async {
    return _execute(() async {
      final response = await _dio.get<dynamic>(ApiEndpoints.me);
      final data = _extractDataMap(response.data);
      final userJson = data['user'];
      if (userJson is! Map<String, dynamic>) {
        throw const ServerException('Invalid profile response from server.');
      }
      return AuthUserModel.fromJson(userJson);
    });
  }

  @override
  Future<void> logout({required String refreshToken}) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.logout,
        data: {'refreshToken': refreshToken},
      );
      _extractEnvelope(response.data);
    });
  }

  @override
  Future<int> logoutAll() async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(ApiEndpoints.logoutAll);
      final data = _extractDataMap(response.data);
      final count = data['revokedSessions'];
      if (count is int) {
        return count;
      }
      if (count is num) {
        return count.toInt();
      }
      throw const ServerException('Invalid logout-all response from server.');
    });
  }

  @override
  Future<String> forgotPassword({required String email}) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.forgotPassword,
        data: {'email': email.trim().toLowerCase()},
      );
      final envelope = _extractEnvelope(response.data);
      final message = envelope['message'];
      return message is String && message.isNotEmpty
          ? message
          : 'Password reset instructions have been processed.';
    });
  }

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.resetPassword,
        data: {'token': token.trim(), 'newPassword': newPassword},
      );
      final envelope = _extractEnvelope(response.data);
      final message = envelope['message'];
      return message is String && message.isNotEmpty
          ? message
          : 'Password has been reset successfully.';
    });
  }

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    return _execute(() async {
      final response = await _dio.post<dynamic>(
        ApiEndpoints.changePassword,
        data: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
      final envelope = _extractEnvelope(response.data);
      final message = envelope['message'];
      return message is String && message.isNotEmpty
          ? message
          : 'Password changed successfully.';
    });
  }

  Future<T> _execute<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } on DioException catch (e) {
      throw DioExceptionMapper.fromDioException(e);
    } on FormatException catch (e) {
      throw ServerException(e.message);
    }
  }

  Map<String, dynamic> _extractEnvelope(dynamic body) {
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const ServerException('Unexpected response format from server.');
    }
    return body;
  }

  Map<String, dynamic> _extractDataMap(dynamic body) {
    final envelope = _extractEnvelope(body);
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerException('Missing data payload in server response.');
    }
    return data;
  }
}
