import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/user_role.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/realtime/socket_service.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/auth_session_result.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';

enum AuthStatus { initializing, unauthenticated, authenticated }

class AuthSessionState {
  const AuthSessionState({
    this.status = AuthStatus.unauthenticated,
    this.user,
    this.isLoading = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthUser? user;
  final bool isLoading;
  final String? errorMessage;

  UserRole? get role => user?.role;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthSessionState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthSessionNotifier extends Notifier<AuthSessionState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);
  SocketService get _socketService => ref.read(socketServiceProvider);

  @override
  AuthSessionState build() =>
      const AuthSessionState(status: AuthStatus.initializing);

  /// Restores an existing session on app startup by verifying the user
  /// against `/auth/me` (never trusting locally stored roles).
  Future<void> initialize() async {
    state = state.copyWith(
      status: AuthStatus.initializing,
      isLoading: true,
      clearError: true,
    );

    final storedTokens = await _repository.getStoredTokens();
    if (!ref.mounted) return;

    if (storedTokens == null) {
      _socketService.disconnect();
      state = const AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
      );
      return;
    }

    try {
      final profile = await _repository.getProfile();
      if (!ref.mounted) return;

      if (!profile.isActive) {
        await _repository.clearStoredSession();
        if (!ref.mounted) return;
        _socketService.disconnect();
        state = const AuthSessionState(
          status: AuthStatus.unauthenticated,
          isLoading: false,
          errorMessage: 'Account is disabled.',
        );
        return;
      }

      final latestTokens = await _repository.getStoredTokens();
      if (!ref.mounted) return;

      if (latestTokens != null) {
        _socketService.connect(accessToken: latestTokens.accessToken);
      }

      state = AuthSessionState(
        status: AuthStatus.authenticated,
        user: profile,
        isLoading: false,
      );
    } on UnauthorizedException {
      await _repository.clearStoredSession();
      if (!ref.mounted) return;
      _socketService.disconnect();
      state = const AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
      );
    } on ForbiddenException catch (e) {
      await _repository.clearStoredSession();
      if (!ref.mounted) return;
      _socketService.disconnect();
      state = AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        errorMessage: e.message,
      );
    } on AppException catch (e) {
      // Never grant access from cached role if backend verification failed.
      _socketService.disconnect();
      state = AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        errorMessage: e.message,
      );
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    String? deviceName,
    UserRole? role,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final result = await _repository.login(
        email: email,
        password: password,
        deviceName: deviceName,
        role: role,
      );
      if (!ref.mounted) return false;

      _socketService.connect(accessToken: result.tokens.accessToken);

      state = AuthSessionState(
        status: AuthStatus.authenticated,
        user: result.user,
        isLoading: false,
      );
      return true;
    } on AppException catch (e) {
      if (!ref.mounted) return false;
      state = AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        errorMessage: e.message,
      );
      return false;
    }
  }

  Future<void> refreshProfile() async {
    try {
      final profile = await _repository.getProfile();
      if (!ref.mounted) return;
      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: profile,
        clearError: true,
      );
    } on UnauthorizedException {
      await handleSessionExpired();
    } on AppException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: e.message);
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true, clearError: true);
    _socketService.disconnect();

    try {
      await _repository.logout();
    } catch (_) {
      // Local storage is already cleared in AuthRepositoryImpl.logout().
    }

    if (!ref.mounted) return;
    state = const AuthSessionState(
      status: AuthStatus.unauthenticated,
      isLoading: false,
    );
  }

  Future<void> logoutAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    _socketService.disconnect();

    try {
      await _repository.logoutAll();
    } catch (_) {
      // Local storage is already cleared in AuthRepositoryImpl.logoutAll().
    }

    if (!ref.mounted) return;
    state = const AuthSessionState(
      status: AuthStatus.unauthenticated,
      isLoading: false,
    );
  }

  Future<String?> forgotPassword({required String email}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await _repository.forgotPassword(email: email);
      if (!ref.mounted) return null;
      state = state.copyWith(isLoading: false);
      return message;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    }
  }

  Future<String?> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await _repository.resetPassword(
        token: token,
        newPassword: newPassword,
      );
      if (!ref.mounted) return null;
      state = state.copyWith(isLoading: false);
      return message;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final message = await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      if (!ref.mounted) return null;
      _socketService.disconnect();
      state = const AuthSessionState(
        status: AuthStatus.unauthenticated,
        isLoading: false,
      );
      return message;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    }
  }

  void applyRefreshedSession(AuthSessionResult session) {
    if (!ref.mounted) return;
    if (state.status == AuthStatus.authenticated) {
      state = state.copyWith(user: session.user, clearError: true);
    }
  }

  Future<void> handleSessionExpired() async {
    _socketService.disconnect();
    await _repository.clearStoredSession();
    if (!ref.mounted) return;
    state = const AuthSessionState(
      status: AuthStatus.unauthenticated,
      isLoading: false,
      errorMessage: 'Your session has expired. Please sign in again.',
    );
  }

  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  void clearSession() {
    _socketService.disconnect();
    state = const AuthSessionState(
      status: AuthStatus.unauthenticated,
      isLoading: false,
    );
  }
}

final authSessionProvider =
    NotifierProvider<AuthSessionNotifier, AuthSessionState>(
      AuthSessionNotifier.new,
    );
