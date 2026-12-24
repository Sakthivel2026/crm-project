import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/storage_keys.dart';
import '../../../../core/domain/entities/user_role.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/auth_session_result.dart';
import '../../domain/entities/auth_tokens.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';
import '../models/auth_session_result_model.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remoteDataSource: ref.watch(authRemoteDataSourceProvider),
    storage: ref.watch(secureStorageProvider),
  );
});

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this._remoteDataSource, required this._storage});

  final AuthRemoteDataSource _remoteDataSource;
  final SecureStorageService _storage;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
    UserRole? role,
  }) async {
    final model = await _remoteDataSource.login(
      email: email,
      password: password,
      deviceName: deviceName,
      role: role,
    );
    await _persistSession(model);
    return model.toEntity();
  }

  @override
  Future<AuthSessionResult> refreshTokens({
    required String refreshToken,
  }) async {
    final model = await _remoteDataSource.refresh(refreshToken: refreshToken);
    await _persistSession(model);
    return model.toEntity();
  }

  @override
  Future<AuthUser> getProfile() async {
    final userModel = await _remoteDataSource.getProfile();
    await _storage.write(StorageKeys.userRole, userModel.role.apiValue);
    await _storage.write(StorageKeys.userId, userModel.id);
    return userModel.toEntity();
  }

  @override
  Future<void> logout() async {
    final refreshToken = await _storage.read(StorageKeys.refreshToken);
    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _remoteDataSource.logout(refreshToken: refreshToken);
      }
    } finally {
      await clearStoredSession();
    }
  }

  @override
  Future<int> logoutAll() async {
    try {
      return await _remoteDataSource.logoutAll();
    } finally {
      await clearStoredSession();
    }
  }

  @override
  Future<String> forgotPassword({required String email}) {
    return _remoteDataSource.forgotPassword(email: email);
  }

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) {
    return _remoteDataSource.resetPassword(
      token: token,
      newPassword: newPassword,
    );
  }

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final message = await _remoteDataSource.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    // Stage 2 backend revokes all active refresh sessions on password change.
    await clearStoredSession();
    return message;
  }

  @override
  Future<AuthTokens?> getStoredTokens() async {
    final results = await Future.wait([
      _storage.read(StorageKeys.accessToken),
      _storage.read(StorageKeys.refreshToken),
    ]);
    final accessToken = results[0];
    final refreshToken = results[1];

    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      return null;
    }

    return AuthTokens(accessToken: accessToken, refreshToken: refreshToken);
  }

  @override
  Future<UserRole?> getStoredRole() async {
    final raw = await _storage.read(StorageKeys.userRole);
    return UserRole.tryParse(raw);
  }

  @override
  Future<void> clearStoredSession() {
    return _storage.clearSession();
  }

  Future<void> _persistSession(AuthSessionResultModel session) async {
    await Future.wait([
      _storage.write(StorageKeys.accessToken, session.tokens.accessToken),
      _storage.write(StorageKeys.refreshToken, session.tokens.refreshToken),
      _storage.write(StorageKeys.userRole, session.user.role.apiValue),
      _storage.write(StorageKeys.userId, session.user.id),
    ]);
  }
}
