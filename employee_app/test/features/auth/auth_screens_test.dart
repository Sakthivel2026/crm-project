import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/screens/splash_screen.dart';

class _NoopSocketService extends SocketService {
  _NoopSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

class _Phase2TestAuthRepository implements AuthRepository {
  Completer<AuthSessionResult>? pendingLoginCompleter;
  AppException? loginError;
  AppException? forgotError;
  AppException? resetError;
  int loginCalls = 0;
  int forgotCalls = 0;
  int resetCalls = 0;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    loginCalls++;
    if (pendingLoginCompleter != null) {
      return pendingLoginCompleter!.future;
    }
    if (loginError != null) {
      throw loginError!;
    }
    return AuthSessionResult(
      user: AuthUser(
        id: 'emp-1',
        email: email,
        fullName: 'Employee One',
        role: UserRole.employee,
        isActive: true,
        createdAt: DateTime.parse('2026-12-19T09:00:00.000Z'),
      ),
      tokens: const AuthTokens(
        accessToken: 'access-1',
        refreshToken: 'refresh-1',
      ),
    );
  }

  @override
  Future<String> forgotPassword({required String email}) async {
    forgotCalls++;
    if (forgotError != null) throw forgotError!;
    return 'If an account with that email exists, password reset instructions have been processed.';
  }

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    resetCalls++;
    if (resetError != null) throw resetError!;
    return 'Password has been reset successfully. Please sign in again.';
  }

  @override
  Future<void> clearStoredSession() async {}

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => 'Changed';

  @override
  Future<AuthUser> getProfile() => throw UnimplementedError();

  @override
  Future<UserRole?> getStoredRole() async => null;

  @override
  Future<AuthTokens?> getStoredTokens() async => null;

  @override
  Future<void> logout() async {}

  @override
  Future<int> logoutAll() async => 0;

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) =>
      throw UnimplementedError();
}

Future<void> _pumpToLogin(
  WidgetTester tester,
  _Phase2TestAuthRepository repo,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        socketServiceProvider.overrideWithValue(_NoopSocketService()),
      ],
      child: const CrmApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Get Started'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('SplashScreen renders CRM branding and tagline', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.text('CRM'), findsOneWidget);
    expect(find.text('Leads & Calls Management'), findsOneWidget);
    expect(find.text('Connect • Call • Convert'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets(
    'LoginScreen validates email/password, toggles visibility, prevents duplicate submit, and shows API errors',
    (tester) async {
      final repo = _Phase2TestAuthRepository();
      await _pumpToLogin(tester, repo);

      // 1. Validation on empty fields
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      expect(find.text('Email address is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      // 2. Invalid email format
      await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);

      // 3. Password visibility toggle
      EditableText passwordEditable() => tester.widget<EditableText>(
        find.descendant(
          of: find.byType(TextFormField).at(1),
          matching: find.byType(EditableText),
        ),
      );
      expect(passwordEditable().obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(passwordEditable().obscureText, isFalse);

      // 4. Loading state & duplicate submission prevention
      final completer = Completer<AuthSessionResult>();
      repo.pendingLoginCompleter = completer;

      await tester.enterText(find.byType(TextFormField).at(0), 'emp@crm.local');
      await tester.enterText(find.byType(TextFormField).at(1), 'Password123!');
      await tester.tap(find.text('Login'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(repo.loginCalls, 1);

      // 5. API error display
      repo.pendingLoginCompleter = null;
      completer.completeError(
        const UnauthorizedException(
          'Invalid email or password',
          'INVALID_CREDENTIALS',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Invalid email or password'), findsOneWidget);
    },
  );

  testWidgets(
    'Navigation between Login -> Forgot Password -> Reset Password and password policy validation',
    (tester) async {
      final repo = _Phase2TestAuthRepository();
      await _pumpToLogin(tester, repo);

      // Navigate to Forgot Password
      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot Password'), findsAtLeastNWidgets(1));

      // Validate Forgot Password email
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('Email address is required'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'emp@crm.local');
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(repo.forgotCalls, 1);
      expect(
        find.text(
          'If an account with that email exists, password reset instructions have been processed.',
        ),
        findsOneWidget,
      );

      // Navigate to Reset Password
      await tester.ensureVisible(find.text('Enter Reset Token'));
      await tester.tap(find.text('Enter Reset Token'));
      await tester.pumpAndSettle();
      expect(find.text('Reset Password'), findsAtLeastNWidgets(2));

      // Test Reset Password validation rules (length, uppercase, special char, mismatch)
      await tester.enterText(find.byType(TextFormField).at(0), 'reset-tok-1');
      await tester.enterText(find.byType(TextFormField).at(1), 'lowercase1!');
      await tester.enterText(find.byType(TextFormField).at(2), 'lowercase1!');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must contain at least one uppercase letter'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextFormField).at(1), 'NoSpecial123');
      await tester.enterText(find.byType(TextFormField).at(2), 'Mismatch123');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(
        find.text('Password must contain at least one special character'),
        findsOneWidget,
      );
      expect(find.text('Passwords do not match'), findsOneWidget);

      // Visibility toggles on Reset Password screen
      EditableText newEditable() => tester.widget<EditableText>(
        find.descendant(
          of: find.byType(TextFormField).at(1),
          matching: find.byType(EditableText),
        ),
      );
      EditableText confirmEditable() => tester.widget<EditableText>(
        find.descendant(
          of: find.byType(TextFormField).at(2),
          matching: find.byType(EditableText),
        ),
      );
      expect(newEditable().obscureText, isTrue);
      expect(confirmEditable().obscureText, isTrue);
      await tester.ensureVisible(find.byTooltip('Show new password'));
      await tester.tap(find.byTooltip('Show new password'));
      await tester.ensureVisible(find.byTooltip('Show confirm password'));
      await tester.tap(find.byTooltip('Show confirm password'));
      await tester.pump();
      expect(newEditable().obscureText, isFalse);
      expect(confirmEditable().obscureText, isFalse);

      // Valid Reset Password submits and navigates back to LoginScreen
      await tester.enterText(find.byType(TextFormField).at(1), 'StrongPass1!');
      await tester.enterText(find.byType(TextFormField).at(2), 'StrongPass1!');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(repo.resetCalls, 1);
      expect(find.text('Welcome Back'), findsOneWidget);
    },
  );
}
