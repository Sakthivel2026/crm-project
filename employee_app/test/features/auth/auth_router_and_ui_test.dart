import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/app/router/app_router.dart';
import 'package:employee_app/app/router/route_names.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:employee_app/features/employee/dashboard/data/repositories/employee_dashboard_repository_impl.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_data.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_stats.dart';
import 'package:employee_app/features/employee/dashboard/domain/repositories/employee_dashboard_repository.dart';

class _TestSocketService extends SocketService {
  _TestSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void updateAccessToken(String accessToken) {}

  @override
  void disconnect() {}
}

class _TestAuthRepository implements AuthRepository {
  AuthTokens? storedTokens;
  AuthUser? profileUser;
  AuthSessionResult? nextLoginResult;
  AppException? nextLoginError;

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    if (nextLoginError != null) {
      throw nextLoginError!;
    }
    final res = nextLoginResult!;
    storedTokens = res.tokens;
    profileUser = res.user;
    return res;
  }

  @override
  Future<AuthUser> getProfile() async => profileUser!;

  @override
  Future<AuthTokens?> getStoredTokens() async => storedTokens;

  @override
  Future<UserRole?> getStoredRole() async => profileUser?.role;

  @override
  Future<void> clearStoredSession() async {
    storedTokens = null;
    profileUser = null;
  }

  @override
  Future<void> logout() async => clearStoredSession();

  @override
  Future<int> logoutAll() async {
    await clearStoredSession();
    return 1;
  }

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) =>
      throw UnimplementedError();

  @override
  Future<String> forgotPassword({required String email}) async =>
      'Reset requested';

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async => 'Password reset';

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await clearStoredSession();
    return 'Password changed';
  }
}

class _EmptyDashboardRepository implements EmployeeDashboardRepository {
  @override
  Future<EmployeeDashboardData> getDashboardOverview() async {
    return const EmployeeDashboardData(
      stats: EmployeeDashboardStats(
        myLeadsCount: 0,
        callsMadeCount: 0,
        pendingFollowUpsCount: 0,
        completedTasksCount: 0,
      ),
      recentLeads: [],
    );
  }
}

void main() {
  final adminUser = AuthUser(
    id: 'admin-1',
    email: 'admin@crm.local',
    fullName: 'Admin User',
    role: UserRole.admin,
    isActive: true,
    createdAt: DateTime.parse('2026-12-19T09:00:00.000Z'),
  );

  final employeeUser = AuthUser(
    id: 'emp-1',
    email: 'emp@crm.local',
    fullName: 'Employee User',
    role: UserRole.employee,
    isActive: true,
    createdAt: DateTime.parse('2026-12-19T09:00:00.000Z'),
  );

  group('resolveAuthRedirect unit tests', () {
    test('keeps initializing state on splash', () {
      const state = AuthSessionState(status: AuthStatus.initializing);
      expect(
        resolveAuthRedirect(session: state, matchedLocation: RoutePaths.splash),
        isNull,
      );
      expect(
        resolveAuthRedirect(session: state, matchedLocation: RoutePaths.login),
        RoutePaths.splash,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.adminDashboard,
        ),
        RoutePaths.splash,
      );
    });

    test('protects private routes when unauthenticated and allows public auth routes', () {
      const state = AuthSessionState(status: AuthStatus.unauthenticated);
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.welcome,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(session: state, matchedLocation: RoutePaths.login),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.forgotPassword,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.resetPassword,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.employeeDashboard,
        ),
        RoutePaths.welcome,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.adminDashboard,
        ),
        RoutePaths.welcome,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.changePassword,
        ),
        RoutePaths.welcome,
      );

      // Session-expired unauthenticated state routes straight to login.
      const expiredState = AuthSessionState(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Your session has expired. Please sign in again.',
      );
      expect(
        resolveAuthRedirect(
          session: expiredState,
          matchedLocation: RoutePaths.employeeDashboard,
        ),
        RoutePaths.login,
      );
    });

    test('redirects EMPLOYEE away from login and admin routes', () {
      final state = AuthSessionState(
        status: AuthStatus.authenticated,
        user: employeeUser,
      );
      expect(
        resolveAuthRedirect(session: state, matchedLocation: RoutePaths.login),
        RoutePaths.employeeDashboard,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.adminDashboard,
        ),
        RoutePaths.employeeDashboard,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.employeeDashboard,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.changePassword,
        ),
        isNull,
      );
    });

    test('redirects ADMIN away from login and employee routes', () {
      final state = AuthSessionState(
        status: AuthStatus.authenticated,
        user: adminUser,
      );
      expect(
        resolveAuthRedirect(session: state, matchedLocation: RoutePaths.login),
        RoutePaths.adminDashboard,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.employeeDashboard,
        ),
        RoutePaths.adminDashboard,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.adminDashboard,
        ),
        isNull,
      );
      expect(
        resolveAuthRedirect(
          session: state,
          matchedLocation: RoutePaths.adminReports,
        ),
        isNull,
      );
    });
  });

  group('Role-based navigation & expired session widget tests', () {
    testWidgets(
      'navigates EMPLOYEE and ADMIN after login and handles session expiration',
      (tester) async {
        final repo = _TestAuthRepository()
          ..nextLoginResult = AuthSessionResult(
            user: employeeUser,
            tokens: const AuthTokens(
              accessToken: 'emp-access',
              refreshToken: 'emp-refresh',
            ),
          );

        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
            socketServiceProvider.overrideWithValue(_TestSocketService()),
            employeeDashboardRepositoryProvider.overrideWithValue(
              _EmptyDashboardRepository(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CrmApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Starts unauthenticated on WelcomeScreen -> tap Get Started to reach LoginScreen.
        expect(find.text('Get Started'), findsOneWidget);
        await tester.tap(find.text('Get Started'));
        await tester.pumpAndSettle();

        expect(find.text('Welcome Back'), findsOneWidget);

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'emp@crm.local',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Password123!',
        );
        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();

        expect(find.text('Employee Dashboard'), findsOneWidget);
        expect(find.text('Hello, Employee User'), findsOneWidget);

        // Simulate token refresh failure / expired session.
        await container
            .read(authSessionProvider.notifier)
            .handleSessionExpired();
        await tester.pumpAndSettle();

        expect(find.text('Welcome Back'), findsOneWidget);
        expect(
          find.text('Your session has expired. Please sign in again.'),
          findsOneWidget,
        );

        // Sign in as ADMIN -> routes to Admin Dashboard.
        repo.nextLoginResult = AuthSessionResult(
          user: adminUser,
          tokens: const AuthTokens(
            accessToken: 'admin-access',
            refreshToken: 'admin-refresh',
          ),
        );
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'admin@crm.local',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'Password123!',
        );
        await tester.tap(find.text('Login'));
        await tester.pumpAndSettle();

        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.text('Admin User'), findsOneWidget);
        final adminNav = find.byType(NavigationBar);
        expect(adminNav, findsOneWidget);
        await tester.tap(
          find.descendant(of: adminNav, matching: find.text('More')),
        );
        await tester.pumpAndSettle();
        expect(find.text('CRM Management'), findsOneWidget);
        expect(find.text('Call Activity'), findsOneWidget);
        expect(find.text('Call Recordings'), findsOneWidget);
        expect(find.text('Reports & Analytics'), findsOneWidget);
      },
    );
  });
}
