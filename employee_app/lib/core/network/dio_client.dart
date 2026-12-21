import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/providers/auth_session_provider.dart';
import '../config/env_config.dart';
import '../realtime/socket_service.dart';
import '../storage/secure_storage_service.dart';
import 'auth_interceptor.dart';

final envConfigProvider = Provider<EnvConfig>((ref) {
  return EnvConfig.load();
});

final dioClientProvider = Provider<Dio>((ref) {
  final env = ref.watch(envConfigProvider);
  final storage = ref.watch(secureStorageProvider);

  final baseOptions = BaseOptions(
    baseUrl: env.apiBaseUrl,
    // Render free-tier cold starts can take ~50s; keep timeouts high enough
    // for the first request after idle, plus the retry interceptor below.
    connectTimeout: const Duration(seconds: 30),
    receiveTimeout: const Duration(seconds: 60),
    sendTimeout: const Duration(seconds: 30),
    headers: const {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    },
  );

  final dio = Dio(baseOptions);
  // Dedicated Dio instance without AuthInterceptor to prevent refresh recursion.
  final refreshDio = Dio(baseOptions);

  dio.interceptors.add(
    _TransientErrorRetryInterceptor(dio),
  );

  dio.interceptors.add(
    AuthInterceptor(
      storage: storage,
      refreshDio: refreshDio,
      retryDio: dio,
      onSessionRefreshed: (session) {
        ref
            .read(socketServiceProvider)
            .updateAccessToken(session.tokens.accessToken);
        ref.read(authSessionProvider.notifier).applyRefreshedSession(session);
      },
      onSessionExpired: () async {
        ref.read(socketServiceProvider).disconnect();
        await ref.read(authSessionProvider.notifier).handleSessionExpired();
      },
    ),
  );

  if (env.enableNetworkLogs && kDebugMode) {
    dio.interceptors.add(
      LogInterceptor(
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        logPrint: (object) => debugPrint(object.toString()),
      ),
    );
  }

  return dio;
});

/// Retries a request once when the failure looks transient: connection
/// errors/timeouts or gateway responses (502/503/504) typically returned by
/// the host while the backend instance is waking up or redeploying.
class _TransientErrorRetryInterceptor extends Interceptor {
  _TransientErrorRetryInterceptor(this._dio);

  final Dio _dio;

  static const int _maxRetries = 1;
  static const Duration _retryDelay = Duration(seconds: 2);

  static bool _isRetryable(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      default:
        break;
    }
    final statusCode = error.response?.statusCode;
    return statusCode == 502 || statusCode == 503 || statusCode == 504;
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final retries = (err.requestOptions.extra['retryCount'] as int?) ?? 0;
    if (retries >= _maxRetries || !_isRetryable(err)) {
      handler.next(err);
      return;
    }

    await Future<void>.delayed(_retryDelay);

    try {
      err.requestOptions.extra['retryCount'] = retries + 1;
      final response = await _dio.fetch<dynamic>(err.requestOptions);
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }
}
