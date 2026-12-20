import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/constants/api_endpoints.dart';
import 'package:employee_app/core/constants/storage_keys.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/network/auth_interceptor.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/storage/secure_storage_service.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/providers/auth_session_provider.dart';

typedef _AsyncResponseHandler = Future<ResponseBody> Function(
  RequestOptions options,
);

class _AsyncFakeAdapter implements HttpClientAdapter {
  _AsyncFakeAdapter(this._handler);

  final _AsyncResponseHandler _handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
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

class _InMemorySecureStorage extends SecureStorageService {
  _InMemorySecureStorage() : super(const FlutterSecureStorage());

  final Map<String, String> values = {};

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }

  @override
  Future<void> clearSession() async {
    values.remove(StorageKeys.accessToken);
    values.remove(StorageKeys.refreshToken);
    values.remove(StorageKeys.userRole);
    values.remove(StorageKeys.userId);
  }
}

class _SpySocketService extends SocketService {
  _SpySocketService() : super(env: EnvConfig.load());

  final List<String?> connectedTokens = [];
  final List<String> updatedTokens = [];
  int disconnectCount = 0;

  @override
  void connect({String? accessToken}) {
    connectedTokens.add(accessToken);
  }

  @override
  void updateAccessToken(String accessToken) {
    updatedTokens.add(accessToken);
  }

  @override
  void disconnect() {
    disconnectCount++;
  }
}

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository(this._storage);

  final _InMemorySecureStorage _storage;
  AuthUser? profileResult;
  AppException? profileError;
  AuthSessionResult? loginResult;
  AppException? loginError;
  int logoutCalls = 0;
  int logoutAllCalls = 0;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    if (loginError != null) throw loginError!;
    final res = loginResult!;
    await _storage.write(StorageKeys.accessToken, res.tokens.accessToken);
    await _storage.write(StorageKeys.refreshToken, res.tokens.refreshToken);
    await _storage.write(StorageKeys.userRole, res.user.role.apiValue);
    await _storage.write(StorageKeys.userId, res.user.id);
    return res;
  }

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) {
    throw UnimplementedError();
  }

  @override
  Future<AuthUser> getProfile() async {
    if (profileError != null) throw profileError!;
    return profileResult!;
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    await _storage.clearSession();
  }

  @override
  Future<int> logoutAll() async {
    logoutAllCalls++;
    await _storage.clearSession();
    return 2;
  }

  @override
  Future<String> forgotPassword({required String email}) async => 'Sent';

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async => 'Reset';

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _storage.clearSession();
    return 'Changed';
  }

  @override
  Future<AuthTokens?> getStoredTokens() async {
    final access = await _storage.read(StorageKeys.accessToken);
    final refresh = await _storage.read(StorageKeys.refreshToken);
    if (access == null || refresh == null) return null;
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }

  @override
  Future<UserRole?> getStoredRole() async {
    return UserRole.tryParse(await _storage.read(StorageKeys.userRole));
  }

  @override
  Future<void> clearStoredSession() => _storage.clearSession();
}

void main() {
  const userJson = <String, dynamic>{
    'id': 'u-1',
    'email': 'emp@crm.local',
    'fullName': 'Test Employee',
    'phone': null,
    'role': 'EMPLOYEE',
    'isActive': true,
    'lastLoginAt': null,
    'createdAt': '2026-12-19T09:00:00.000Z',
  };

  final sampleUser = AuthUser(
    id: 'u-1',
    email: 'emp@crm.local',
    fullName: 'Test Employee',
    role: UserRole.employee,
    isActive: true,
    createdAt: DateTime.parse('2026-12-19T09:00:00.000Z'),
  );

  group('AuthInterceptor Single-Flight Refresh', () {
    test('concurrent 401 responses trigger only ONE refresh request and retry all requests once', () async {
      final storage = _InMemorySecureStorage()
        ..values[StorageKeys.accessToken] = 'expired-access'
        ..values[StorageKeys.refreshToken] = 'valid-refresh-1';

      var refreshCallCount = 0;
      var sessionExpiredCalled = false;
      AuthSessionResult? refreshedSession;

      final mainAdapter = _AsyncFakeAdapter((options) async {
        final auth = options.headers['Authorization'];
        if (auth == 'Bearer rotated-access-2') {
          return _jsonResponse(200, {
            'success': true,
            'data': {'path': options.path},
          });
        }
        return _jsonResponse(401, {
          'success': false,
          'error': {'code': 'UNAUTHORIZED', 'message': 'Expired'},
        });
      });

      final refreshAdapter = _AsyncFakeAdapter((options) async {
        refreshCallCount++;
        // Simulate network latency so concurrent requests collide on the lock.
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return _jsonResponse(200, {
          'success': true,
          'data': {
            'user': userJson,
            'tokens': {
              'accessToken': 'rotated-access-2',
              'refreshToken': 'rotated-refresh-2',
            },
          },
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = mainAdapter;
      final refreshDio = Dio(
        BaseOptions(baseUrl: 'http://localhost:4000/api/v1'),
      )..httpClientAdapter = refreshAdapter;

      dio.interceptors.add(
        AuthInterceptor(
          storage: storage,
          refreshDio: refreshDio,
          retryDio: dio,
          onSessionRefreshed: (session) => refreshedSession = session,
          onSessionExpired: () async => sessionExpiredCalled = true,
        ),
      );

      final responses = await Future.wait([
        dio.get<Map<String, dynamic>>('/leads'),
        dio.get<Map<String, dynamic>>('/tasks'),
        dio.get<Map<String, dynamic>>('/profile'),
      ]);

      expect(refreshCallCount, 1);
      expect(sessionExpiredCalled, isFalse);
      expect(refreshedSession?.tokens.accessToken, 'rotated-access-2');
      expect(storage.values[StorageKeys.accessToken], 'rotated-access-2');
      expect(storage.values[StorageKeys.refreshToken], 'rotated-refresh-2');

      expect(responses[0].data?['data']?['path'], '/leads');
      expect(responses[1].data?['data']?['path'], '/tasks');
      expect(responses[2].data?['data']?['path'], '/profile');
    });

    test(
      'prevents infinite refresh loop if retried request still returns 401',
      () async {
        final storage = _InMemorySecureStorage()
          ..values[StorageKeys.accessToken] = 'expired-access'
          ..values[StorageKeys.refreshToken] = 'valid-refresh';

        var refreshCalls = 0;

        final mainAdapter = _AsyncFakeAdapter((options) async {
          return _jsonResponse(401, {
            'success': false,
            'error': {'code': 'UNAUTHORIZED', 'message': 'Still unauthorized'},
          });
        });
        final refreshAdapter = _AsyncFakeAdapter((options) async {
          refreshCalls++;
          return _jsonResponse(200, {
            'success': true,
            'data': {
              'user': userJson,
              'tokens': {
                'accessToken': 'rotated-access',
                'refreshToken': 'rotated-refresh',
              },
            },
          });
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
          ..httpClientAdapter = mainAdapter;
        final refreshDio = Dio(
          BaseOptions(baseUrl: 'http://localhost:4000/api/v1'),
        )..httpClientAdapter = refreshAdapter;

        dio.interceptors.add(
          AuthInterceptor(
            storage: storage,
            refreshDio: refreshDio,
            retryDio: dio,
          ),
        );

        await expectLater(
          dio.get<dynamic>('/auth/me'),
          throwsA(isA<DioException>()),
        );

        expect(refreshCalls, 1);
        expect(mainAdapter.requests.length, 2); // initial + single retry
      },
    );

    test('clears local session and notifies expiration when refresh fails (reuse/revoked)', () async {
      final storage = _InMemorySecureStorage()
        ..values[StorageKeys.accessToken] = 'expired-access'
        ..values[StorageKeys.refreshToken] = 'reused-refresh';

      var expiredCallbacks = 0;

      final mainAdapter = _AsyncFakeAdapter((options) async {
        return _jsonResponse(401, {
          'success': false,
          'error': {'code': 'UNAUTHORIZED', 'message': 'Expired'},
        });
      });
      final refreshAdapter = _AsyncFakeAdapter((options) async {
        return _jsonResponse(401, {
          'success': false,
          'error': {
            'code': 'TOKEN_REUSE_DETECTED',
            'message': 'Session family revoked.',
          },
        });
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
        ..httpClientAdapter = mainAdapter;
      final refreshDio = Dio(
        BaseOptions(baseUrl: 'http://localhost:4000/api/v1'),
      )..httpClientAdapter = refreshAdapter;

      dio.interceptors.add(
        AuthInterceptor(
          storage: storage,
          refreshDio: refreshDio,
          retryDio: dio,
          onSessionExpired: () async => expiredCallbacks++,
        ),
      );

      await expectLater(
        Future.wait([dio.get<dynamic>('/auth/me'), dio.get<dynamic>('/leads')]),
        throwsA(isA<DioException>()),
      );

      expect(refreshAdapter.requests.length, 1);
      expect(expiredCallbacks, 1);
      expect(storage.values, isEmpty);
    });

    test(
      'does not attach Authorization or trigger refresh on /auth/login',
      () async {
        final storage = _InMemorySecureStorage()
          ..values[StorageKeys.accessToken] = 'stale-token'
          ..values[StorageKeys.refreshToken] = 'stale-refresh';

        var refreshCalls = 0;
        final mainAdapter = _AsyncFakeAdapter((options) async {
          return _jsonResponse(401, {
            'success': false,
            'error': {'code': 'INVALID_CREDENTIALS', 'message': 'Bad creds'},
          });
        });
        final refreshAdapter = _AsyncFakeAdapter((options) async {
          refreshCalls++;
          return _jsonResponse(200, {'success': true});
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:4000/api/v1'))
          ..httpClientAdapter = mainAdapter;
        final refreshDio = Dio(
          BaseOptions(baseUrl: 'http://localhost:4000/api/v1'),
        )..httpClientAdapter = refreshAdapter;

        dio.interceptors.add(
          AuthInterceptor(
            storage: storage,
            refreshDio: refreshDio,
            retryDio: dio,
          ),
        );

        await expectLater(
          dio.post<dynamic>(
            ApiEndpoints.login,
            data: {'email': 'a@b.c', 'password': 'x'},
          ),
          throwsA(isA<DioException>()),
        );

        expect(mainAdapter.requests.single.headers['Authorization'], isNull);
        expect(refreshCalls, 0);
        expect(storage.values[StorageKeys.refreshToken], 'stale-refresh');
      },
    );
  });

  group('AuthSessionNotifier Lifecycle', () {
    test('startup initialize() verifies user via backend /auth/me (ignoring tampered stored role)', () async {
      final storage = _InMemorySecureStorage()
        ..values[StorageKeys.accessToken] = 'valid-access'
        ..values[StorageKeys.refreshToken] = 'valid-refresh'
        // Tampered stored role must NOT be trusted for authorization.
        ..values[StorageKeys.userRole] = 'ADMIN';
      final repo = _FakeAuthRepository(storage)..profileResult = sampleUser;
      final socket = _SpySocketService();

      final container = ProviderContainer(
        overrides: [
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initialize();
      final state = container.read(authSessionProvider);

      expect(state.status, AuthStatus.authenticated);
      expect(state.role, UserRole.employee);
      expect(socket.connectedTokens, ['valid-access']);
    });

    test(
      'startup initialize() clears stored session when backend rejects profile',
      () async {
        final storage = _InMemorySecureStorage()
          ..values[StorageKeys.accessToken] = 'bad-access'
          ..values[StorageKeys.refreshToken] = 'bad-refresh'
          ..values[StorageKeys.userRole] = 'ADMIN';
        final repo = _FakeAuthRepository(storage)
          ..profileError = const UnauthorizedException();
        final socket = _SpySocketService();

        final container = ProviderContainer(
          overrides: [
            secureStorageProvider.overrideWithValue(storage),
            authRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(socket),
          ],
        );
        addTearDown(container.dispose);

        await container.read(authSessionProvider.notifier).initialize();
        final state = container.read(authSessionProvider);

        expect(state.status, AuthStatus.unauthenticated);
        expect(state.user, isNull);
        expect(storage.values, isEmpty);
        expect(socket.disconnectCount, 1);
      },
    );

    test('login, logout, logoutAll, and handleSessionExpired update state and socket', () async {
      final storage = _InMemorySecureStorage();
      final repo = _FakeAuthRepository(storage)
        ..loginResult = AuthSessionResult(
          user: sampleUser,
          tokens: const AuthTokens(
            accessToken: 'access-1',
            refreshToken: 'refresh-1',
          ),
        );
      final socket = _SpySocketService();

      final container = ProviderContainer(
        overrides: [
          secureStorageProvider.overrideWithValue(storage),
          authRepositoryProvider.overrideWithValue(repo),
          socketServiceProvider.overrideWithValue(socket),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(authSessionProvider.notifier);

      final ok = await notifier.login(
        email: 'emp@crm.local',
        password: 'Password123!',
      );
      expect(ok, isTrue);
      expect(
        container.read(authSessionProvider).status,
        AuthStatus.authenticated,
      );
      expect(socket.connectedTokens, ['access-1']);

      await notifier.logout();
      expect(repo.logoutCalls, 1);
      expect(
        container.read(authSessionProvider).status,
        AuthStatus.unauthenticated,
      );
      expect(socket.disconnectCount, 1);

      await notifier.login(email: 'emp@crm.local', password: 'Password123!');
      await notifier.logoutAll();
      expect(repo.logoutAllCalls, 1);
      expect(
        container.read(authSessionProvider).status,
        AuthStatus.unauthenticated,
      );

      await notifier.login(email: 'emp@crm.local', password: 'Password123!');
      await notifier.handleSessionExpired();
      expect(
        container.read(authSessionProvider).status,
        AuthStatus.unauthenticated,
      );
      expect(storage.values, isEmpty);
    });
  });
}
