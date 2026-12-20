import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';

class _SmokeAuthRepository implements AuthRepository {
  @override
  Future<void> clearStoredSession() async {}

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => 'Changed';

  @override
  Future<String> forgotPassword({required String email}) async => 'Sent';

  @override
  Future<AuthUser> getProfile() => throw UnimplementedError();

  @override
  Future<UserRole?> getStoredRole() async => null;

  @override
  Future<AuthTokens?> getStoredTokens() async => null;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) => throw UnimplementedError();

  @override
  Future<void> logout() async {}

  @override
  Future<int> logoutAll() async => 0;

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) =>
      throw UnimplementedError();

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async => 'Reset';
}

class _SmokeSocketService extends SocketService {
  _SmokeSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

void main() {
  testWidgets(
    'App initializes and redirects unauthenticated user to Welcome screen',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_SmokeAuthRepository()),
            socketServiceProvider.overrideWithValue(_SmokeSocketService()),
          ],
          child: const CrmApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CRM'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
    },
  );
}
