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
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 20),
    sendTimeout: const Duration(seconds: 20),
    headers: const {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    },
  );

  final dio = Dio(baseOptions);
  // Dedicated Dio instance without AuthInterceptor to prevent refresh recursion.
  final refreshDio = Dio(baseOptions);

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
