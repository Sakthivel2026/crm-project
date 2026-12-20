import 'dart:async';

import 'package:dio/dio.dart';

import '../../features/auth/data/models/auth_session_result_model.dart';
import '../../features/auth/domain/entities/auth_session_result.dart';
import '../constants/api_endpoints.dart';
import '../constants/storage_keys.dart';
import '../storage/secure_storage_service.dart';

typedef SessionRefreshedCallback = void Function(AuthSessionResult session);
typedef SessionExpiredCallback = Future<void> Function();

class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this._storage,
    required this._refreshDio,
    required this._retryDio,
    this._onSessionRefreshed,
    this._onSessionExpired,
  });

  static const String _retriedAfterRefreshKey = '_retriedAfterRefresh';
  static const String _skipAuthRefreshKey = '_skipAuthRefresh';

  static const Set<String> _publicAuthPaths = {
    ApiEndpoints.login,
    ApiEndpoints.refresh,
    ApiEndpoints.forgotPassword,
    ApiEndpoints.resetPassword,
  };

  final SecureStorageService _storage;
  final Dio _refreshDio;
  final Dio _retryDio;
  final SessionRefreshedCallback? _onSessionRefreshed;
  final SessionExpiredCallback? _onSessionExpired;

  Completer<String?>? _refreshCompleter;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublicAuthPath(options.path)) {
      final token = await _storage.read(StorageKeys.accessToken);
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
    final statusCode = err.response?.statusCode;
    final options = err.requestOptions;

    if (statusCode != 401 || !_shouldAttemptRefresh(options)) {
      handler.next(err);
      return;
    }

    final newAccessToken = await _refreshAccessTokenSingleFlight();
    if (newAccessToken == null || newAccessToken.isEmpty) {
      handler.next(err);
      return;
    }

    options.headers['Authorization'] = 'Bearer $newAccessToken';
    options.extra[_retriedAfterRefreshKey] = true;

    try {
      final retryResponse = await _retryDio.fetch<dynamic>(options);
      handler.resolve(retryResponse);
    } on DioException catch (retryError) {
      handler.next(retryError);
    }
  }

  bool _shouldAttemptRefresh(RequestOptions options) {
    if (_isPublicAuthPath(options.path)) {
      return false;
    }
    if (options.extra[_retriedAfterRefreshKey] == true) {
      return false;
    }
    if (options.extra[_skipAuthRefreshKey] == true) {
      return false;
    }
    return true;
  }

  bool _isPublicAuthPath(String path) {
    for (final publicPath in _publicAuthPaths) {
      if (path == publicPath || path.endsWith(publicPath)) {
        return true;
      }
    }
    return false;
  }

  Future<String?> _refreshAccessTokenSingleFlight() {
    final existing = _refreshCompleter;
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;
    unawaited(_performRefresh(completer));
    return completer.future;
  }

  Future<void> _performRefresh(Completer<String?> completer) async {
    try {
      final refreshToken = await _storage.read(StorageKeys.refreshToken);
      if (refreshToken == null || refreshToken.isEmpty) {
        await _handleRefreshFailure();
        completer.complete(null);
        return;
      }

      final response = await _refreshDio.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );

      final body = response.data;
      if (body is! Map<String, dynamic> || body['success'] != true) {
        throw const FormatException('Invalid refresh response envelope');
      }
      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Missing refresh payload data');
      }

      final sessionModel = AuthSessionResultModel.fromJson(data);
      await Future.wait([
        _storage.write(
          StorageKeys.accessToken,
          sessionModel.tokens.accessToken,
        ),
        _storage.write(
          StorageKeys.refreshToken,
          sessionModel.tokens.refreshToken,
        ),
        _storage.write(StorageKeys.userRole, sessionModel.user.role.apiValue),
        _storage.write(StorageKeys.userId, sessionModel.user.id),
      ]);

      final session = sessionModel.toEntity();
      _onSessionRefreshed?.call(session);

      if (!completer.isCompleted) {
        completer.complete(session.tokens.accessToken);
      }
    } catch (_) {
      await _handleRefreshFailure();
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    } finally {
      _refreshCompleter = null;
    }
  }

  Future<void> _handleRefreshFailure() async {
    await _storage.clearSession();
    if (_onSessionExpired != null) {
      await _onSessionExpired();
    }
  }
}
