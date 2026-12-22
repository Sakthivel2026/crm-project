import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:employee_app/app/router/route_names.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:employee_app/features/admin/dashboard/presentation/screens/admin_dashboard_screen.dart';
import 'package:employee_app/features/admin/dashboard/presentation/widgets/admin_side_drawer.dart';

class _TestSocketService extends SocketService {
  _TestSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

class _AdminFakeAuthRepository implements AuthRepository {
  _AdminFakeAuthRepository(this.adminUser);

  final AuthUser adminUser;
  int getProfileCalls = 0;
  int logoutCalls = 0;
  int logoutAllCalls = 0;

  @override
  Future<AuthTokens?> getStoredTokens() async => const AuthTokens(
    accessToken: 'admin-access',
    refreshToken: 'admin-refresh',
  );

  @override
  Future<AuthUser> getProfile() async {
    getProfileCalls++;
    return adminUser;
  }

  @override
  Future<UserRole?> getStoredRole() async => adminUser.role;

  @override
  Future<void> clearStoredSession() async {}

  @override
  Future<void> logout() async {
    logoutCalls++;
  }

  @override
  Future<int> logoutAll() async {
    logoutAllCalls++;
    return 2;
  }

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) => throw UnimplementedError();

  @override
  Future<AuthSessionResult> refreshTokens({required String refreshToken}) =>
      throw UnimplementedError();

  @override
  Future<String> forgotPassword({required String email}) async => '';

  @override
  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async => '';

  @override
  Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async => '';
}

Future<void> _pumpAdminDashboard(
  WidgetTester tester, {
  required _AdminFakeAuthRepository authRepository,
  required List<String> navigatedRoutes,
}) async {
  final router = GoRouter(
    initialLocation: RoutePaths.adminDashboard,
    routes: [
      GoRoute(
        path: RoutePaths.adminDashboard,
        builder: (_, _) => const AdminDashboardScreen(),
      ),
      for (final route in [
        RoutePaths.adminLeadAssignment,
        RoutePaths.adminReports,
        RoutePaths.adminCallRecordings,
        RoutePaths.adminReviews,
        RoutePaths.adminFollowUpMonitoring,
        RoutePaths.adminCalls,
        RoutePaths.adminNotifications,
        RoutePaths.changePassword,
      ])
        GoRoute(
          path: route,
          builder: (_, _) {
            navigatedRoutes.add(route);
            return Scaffold(
              appBar: AppBar(title: Text('Route $route')),
              body: Text('Navigated: $route'),
            );
          },
        ),
    ],
  );
  addTearDown(router.dispose);

  final container = ProviderContainer(
    overrides: [
      authRepositoryProvider.overrideWithValue(authRepository),
      socketServiceProvider.overrideWithValue(_TestSocketService()),
    ],
  );
  addTearDown(container.dispose);

  await container.read(authSessionProvider.notifier).initialize();

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.forRole(UserRole.admin),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final adminUser = AuthUser(
    id: 'admin-1',
    email: 'sakthivel.wrk@gmail.com',
    fullName: 'Sakthivel k',
    role: UserRole.admin,
    isActive: true,
    createdAt: DateTime.utc(2026, 12, 18),
  );

  group('AdminDashboardScreen & AdminSideDrawer', () {
    testWidgets(
      'renders Management cards, top actions, and navigates to each module',
      (tester) async {
        final authRepo = _AdminFakeAuthRepository(adminUser);
        final navigated = <String>[];

        await _pumpAdminDashboard(
          tester,
          authRepository: authRepo,
          navigatedRoutes: navigated,
        );

        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.text('Management'), findsOneWidget);
        expect(find.text('Sakthivel k'), findsOneWidget);

        expect(find.text('Lead Assignment'), findsOneWidget);
        expect(find.text('Reports & Analytics'), findsOneWidget);
        expect(find.text('Call Recordings'), findsOneWidget);
        expect(find.text('Reviews & Feedback'), findsOneWidget);
        expect(find.text('Follow-up Monitoring'), findsOneWidget);
        expect(find.text('Call Activity'), findsOneWidget);

        // AppBar refresh & notifications actions
        await tester.tap(
          find.byKey(const Key('admin-dashboard-refresh-button')),
        );
        await tester.pumpAndSettle();
        expect(authRepo.getProfileCalls, 2);

        await tester.tap(
          find.byKey(const Key('admin-dashboard-notifications-button')),
        );
        await tester.pumpAndSettle();
        expect(navigated.last, RoutePaths.adminNotifications);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Management card navigation
        await tester.ensureVisible(
          find.byKey(const Key('admin-mgmt-lead-assignment')),
        );
        await tester.tap(find.byKey(const Key('admin-mgmt-lead-assignment')));
        await tester.pumpAndSettle();
        expect(navigated.last, RoutePaths.adminLeadAssignment);
        await tester.pageBack();
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('admin-mgmt-calls')));
        await tester.tap(find.byKey(const Key('admin-mgmt-calls')));
        await tester.pumpAndSettle();
        expect(navigated.last, RoutePaths.adminCalls);
      },
    );

    testWidgets(
      'opens side drawer with admin profile card and executes Change Password, Logout, and Logout All Devices',
      (tester) async {
        final authRepo = _AdminFakeAuthRepository(adminUser);
        final navigated = <String>[];

        await _pumpAdminDashboard(
          tester,
          authRepository: authRepo,
          navigatedRoutes: navigated,
        );

        // Open side drawer from leading hamburger icon
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminSideDrawer), findsOneWidget);
        expect(find.text('sakthivel.wrk@gmail.com'), findsOneWidget);
        expect(
          find.text('Monitor your CRM and manage the team from one place.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('admin-drawer-dashboard')), findsOneWidget);
        expect(
          find.byKey(const Key('admin-drawer-change-password')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('admin-drawer-logout')), findsOneWidget);
        expect(
          find.byKey(const Key('admin-drawer-logout-all')),
          findsOneWidget,
        );

        // Change Password navigates cleanly
        await tester.tap(find.byKey(const Key('admin-drawer-change-password')));
        await tester.pumpAndSettle();
        expect(navigated.last, RoutePaths.changePassword);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Logout All Devices asks confirmation then calls logoutAll()
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-drawer-logout-all')));
        await tester.pumpAndSettle();
        expect(find.text('Logout All Devices'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Logout All'));
        await tester.pumpAndSettle();
        expect(authRepo.logoutAllCalls, 1);

        // Re-open drawer and test single Logout
        await tester.tap(find.byTooltip('Open navigation menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin-drawer-logout')));
        await tester.pumpAndSettle();
        expect(authRepo.logoutCalls, 1);
      },
    );
  });
}
