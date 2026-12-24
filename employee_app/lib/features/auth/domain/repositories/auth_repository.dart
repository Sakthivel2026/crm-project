import '../../../../core/domain/entities/user_role.dart';
import '../entities/auth_session_result.dart';
import '../entities/auth_tokens.dart';
import '../entities/auth_user.dart';

abstract interface class AuthRepository {
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
    UserRole? role,
  });

  Future<AuthSessionResult> refreshTokens({required String refreshToken});

  Future<AuthUser> getProfile();

  Future<void> logout();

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

  Future<AuthTokens?> getStoredTokens();

  Future<UserRole?> getStoredRole();

  Future<void> clearStoredSession();
}
