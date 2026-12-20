import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/constants/api_endpoints.dart';
import 'package:employee_app/core/constants/storage_keys.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/storage/secure_storage_service.dart';
import 'package:employee_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:employee_app/features/auth/data/models/auth_session_result_model.dart';
import 'package:employee_app/features/auth/data/models/auth_tokens_model.dart';
import 'package:employee_app/features/auth/data/models/auth_user_model.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';

class _CapturedRequest {
  _CapturedRequest({
    required this.method,
    required this.path,
    required this.data,
  });

  final String method;
  final String path;
  final dynamic data;
}

typedef _ResponseHandler = ResponseBody Function(RequestOptions options);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final _ResponseHandler _handler;
  final List<_CapturedRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _CapturedRequest(
        method: options.method,
        path: options.path,
        data: options.data,
      ),
    );
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _InMemorySecureStorageService extends SecureStorageService {
  _InMemorySecureStorageService() : super(const FlutterSecureStorage());

  final Map<String, String> store = {};

  @override
  Future<void> write(String key, String value) async {
    store[key] = value;
  }

  @override
  Future<String?> read(String key) async {
    return store[key];
  }

  @override
  Future<void> delete(String key) async {
    store.remove(key);
  }

  @override
  Future<void> clearSession() async {
    store.remove(StorageKeys.accessToken);
    store.remove(StorageKeys.refreshToken);
    store.remove(StorageKeys.userRole);
    store.remove(StorageKeys.userId);
  }
}

void main() {
  const sampleAdminJson = <String, dynamic>{
    'id': 'u-admin-1',
    'email': 'admin@crm.local',
    'fullName': 'System Admin',
    'phone': null,
    'role': 'ADMIN',
    'isActive': true,
    'lastLoginAt': '2026-12-19T10:00:00.000Z',
    'createdAt': '2026-12-19T09:00:00.000Z',
  };

  const sampleEmployeeJson = <String, dynamic>{
    'id': 'u-emp-1',
    'email': 'emp@crm.local',
    'fullName': 'Employee One',
    'phone': '+15551234567',
    'role': 'EMPLOYEE',
    'isActive': true,
    'lastLoginAt': null,
    'createdAt': '2026-12-19T09:00:00.000Z',
  };

  const sampleTokensJson = <String, dynamic>{
    'accessToken': 'jwt.access.token',
    'refreshToken': 'jwt.refresh.token',
  };

  group('Auth JSON Models', () {
    test('parses Stage 2 ADMIN and EMPLOYEE user payloads accurately', () {
      final admin = AuthUserModel.fromJson(sampleAdminJson).toEntity();
      expect(admin.id, 'u-admin-1');
      expect(admin.role, UserRole.admin);
      expect(admin.phone, isNull);
      expect(admin.lastLoginAt, DateTime.parse('2026-12-19T10:00:00.000Z'));

      final employee = AuthUserModel.fromJson(sampleEmployeeJson).toEntity();
      expect(employee.role, UserRole.employee);
      expect(employee.phone, '+15551234567');
      expect(employee.lastLoginAt, isNull);
    });

    test('parses AuthSessionResultModel and redacts tokens in toString', () {
      final session = AuthSessionResultModel.fromJson({
        'user': sampleEmployeeJson,
        'tokens': sampleTokensJson,
      }).toEntity();

      expect(session.user.id, 'u-emp-1');
      expect(session.tokens.accessToken, 'jwt.access.token');
      expect(session.tokens.refreshToken, 'jwt.refresh.token');
      expect(session.tokens.toString(), isNot(contains('jwt.access.token')));
      expect(
        const AuthTokensModel(
          accessToken: 'secret-a',
          refreshToken: 'secret-r',
        ).toString(),
        isNot(contains('secret-r')),
      );
    });

    test('throws FormatException on invalid role', () {
      expect(
        () => AuthUserModel.fromJson({
          ...sampleEmployeeJson,
          'role': 'SUPERUSER',
        }),
        throwsFormatException,
      );
    });
  });

  group('AuthRemoteDataSourceImpl', () {
    test('sends login to /auth/login and parses Stage 2 envelope', () async {
      final adapter = _FakeHttpClientAdapter((options) {
        return _jsonResponse(200, {
          'success': true,
          'data': {'user': sampleAdminJson, 'tokens': sampleTokensJson},
        });
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = adapter;

      final ds = AuthRemoteDataSourceImpl(dio: dio);
      final result = await ds.login(
        email: '  Admin@CRM.local ',
        password: 'Password123!',
        deviceName: 'Pixel 8',
      );

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, ApiEndpoints.login);
      expect(adapter.requests.single.data, {
        'email': 'admin@crm.local',
        'password': 'Password123!',
        'deviceName': 'Pixel 8',
      });
      expect(result.user.role, UserRole.admin);
      expect(result.tokens.accessToken, 'jwt.access.token');
    });

    test('maps Stage 2 error responses into typed AppException', () async {
      final adapter = _FakeHttpClientAdapter((options) {
        if (options.path == ApiEndpoints.login) {
          return _jsonResponse(400, {
            'success': false,
            'error': {
              'code': 'VALIDATION_ERROR',
              'message': 'Invalid request payload',
              'details': [
                {
                  'field': 'email',
                  'message': 'Please provide a valid email address',
                },
              ],
            },
          });
        }
        if (options.path == ApiEndpoints.refresh) {
          return _jsonResponse(401, {
            'success': false,
            'error': {
              'code': 'TOKEN_REUSE_DETECTED',
              'message': 'Refresh token reuse detected.',
            },
          });
        }
        return _jsonResponse(429, {
          'success': false,
          'error': {
            'code': 'TOO_MANY_REQUESTS',
            'message': 'Too many authentication attempts.',
          },
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = adapter;
      final ds = AuthRemoteDataSourceImpl(dio: dio);

      await expectLater(
        ds.login(email: 'bad', password: 'x'),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.fieldErrors['email'],
            'email error',
            'Please provide a valid email address',
          ),
        ),
      );

      await expectLater(
        ds.refresh(refreshToken: 'reused'),
        throwsA(
          isA<UnauthorizedException>().having(
            (e) => e.code,
            'code',
            'TOKEN_REUSE_DETECTED',
          ),
        ),
      );

      await expectLater(
        ds.forgotPassword(email: 'emp@crm.local'),
        throwsA(isA<RateLimitException>()),
      );
    });

    test('parses /auth/me, /auth/logout-all, and password endpoints', () async {
      final adapter = _FakeHttpClientAdapter((options) {
        switch (options.path) {
          case ApiEndpoints.me:
            return _jsonResponse(200, {
              'success': true,
              'data': {'user': sampleEmployeeJson},
            });
          case ApiEndpoints.logoutAll:
            return _jsonResponse(200, {
              'success': true,
              'data': {'revokedSessions': 3},
              'message': 'All sessions have been revoked',
            });
          case ApiEndpoints.forgotPassword:
          case ApiEndpoints.resetPassword:
          case ApiEndpoints.changePassword:
            return _jsonResponse(200, {
              'success': true,
              'message': 'Operation succeeded',
            });
          default:
            return _jsonResponse(404, {'success': false});
        }
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = adapter;
      final ds = AuthRemoteDataSourceImpl(dio: dio);

      final me = await ds.getProfile();
      expect(me.email, 'emp@crm.local');

      final revoked = await ds.logoutAll();
      expect(revoked, 3);

      expect(
        await ds.forgotPassword(email: 'emp@crm.local'),
        'Operation succeeded',
      );
      expect(
        await ds.resetPassword(token: 'abc', newPassword: 'NewPassword1!'),
        'Operation succeeded',
      );
      expect(
        await ds.changePassword(
          currentPassword: 'OldPassword1!',
          newPassword: 'NewPassword1!',
        ),
        'Operation succeeded',
      );
    });
  });

  group('AuthRepositoryImpl', () {
    test(
      'persists session on login and clears on logout even if remote fails',
      () async {
        var failLogout = false;
        final adapter = _FakeHttpClientAdapter((options) {
          if (options.path == ApiEndpoints.login) {
            return _jsonResponse(200, {
              'success': true,
              'data': {'user': sampleEmployeeJson, 'tokens': sampleTokensJson},
            });
          }
          if (options.path == ApiEndpoints.logout && failLogout) {
            return _jsonResponse(500, {
              'success': false,
              'error': {'code': 'SERVER_ERROR', 'message': 'Server down'},
            });
          }
          return _jsonResponse(200, {'success': true, 'message': 'OK'});
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
          ..httpClientAdapter = adapter;
        final storage = _InMemorySecureStorageService();
        final repo = AuthRepositoryImpl(
          remoteDataSource: AuthRemoteDataSourceImpl(dio: dio),
          storage: storage,
        );

        final session = await repo.login(
          email: 'emp@crm.local',
          password: 'Password123!',
        );
        expect(session.user.role, UserRole.employee);
        expect(storage.store[StorageKeys.accessToken], 'jwt.access.token');
        expect(storage.store[StorageKeys.refreshToken], 'jwt.refresh.token');
        expect(storage.store[StorageKeys.userRole], 'EMPLOYEE');
        expect(storage.store[StorageKeys.userId], 'u-emp-1');

        expect(await repo.getStoredRole(), UserRole.employee);
        expect(
          (await repo.getStoredTokens())?.refreshToken,
          'jwt.refresh.token',
        );

        failLogout = true;
        await expectLater(repo.logout(), throwsA(isA<ServerException>()));
        expect(storage.store, isEmpty);
      },
    );

    test('clears stored session on changePassword', () async {
      final adapter = _FakeHttpClientAdapter((options) {
        return _jsonResponse(200, {
          'success': true,
          'message': 'Password changed successfully. Please sign in again.',
        });
      });
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = adapter;
      final storage = _InMemorySecureStorageService()
        ..store[StorageKeys.accessToken] = 'old-a'
        ..store[StorageKeys.refreshToken] = 'old-r'
        ..store[StorageKeys.userRole] = 'ADMIN'
        ..store[StorageKeys.userId] = 'u-admin-1';

      final repo = AuthRepositoryImpl(
        remoteDataSource: AuthRemoteDataSourceImpl(dio: dio),
        storage: storage,
      );

      final msg = await repo.changePassword(
        currentPassword: 'OldPassword1!',
        newPassword: 'NewPassword1!',
      );

      expect(msg, 'Password changed successfully. Please sign in again.');
      expect(storage.store, isEmpty);
    });
  });
}
