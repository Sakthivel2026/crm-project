import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/entities/user_role.dart';
import '../../features/admin/dashboard/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin/shared/presentation/screens/admin_more_screen.dart';
import '../../features/admin/shared/presentation/screens/admin_module_screen.dart';
import '../../features/admin/shell/presentation/admin_shell_scaffold.dart';
import '../../features/auth/presentation/providers/auth_session_provider.dart';
import '../../features/auth/presentation/screens/change_password_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/welcome_screen.dart';
import '../../features/employee/dashboard/presentation/screens/employee_dashboard_screen.dart';
import '../../features/employee/calls/presentation/screens/employee_calls_screen.dart';
import '../../features/employee/leads/presentation/screens/employee_lead_detail_screen.dart';
import '../../features/employee/leads/presentation/screens/employee_leads_screen.dart';
import '../../features/employee/profile/presentation/screens/employee_profile_screen.dart';
import '../../features/employee/shared/presentation/screens/employee_records_screen.dart';
import '../../features/employee/shell/presentation/employee_shell_scaffold.dart';
import 'route_names.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

const Set<String> _publicAuthRoutes = {
  RoutePaths.welcome,
  RoutePaths.login,
  RoutePaths.forgotPassword,
  RoutePaths.resetPassword,
};

String homeRouteForRole(UserRole role) {
  switch (role) {
    case UserRole.admin:
      return RoutePaths.adminDashboard;
    case UserRole.employee:
      return RoutePaths.employeeDashboard;
  }
}

String? resolveAuthRedirect({
  required AuthSessionState session,
  required String matchedLocation,
}) {
  if (session.status == AuthStatus.initializing) {
    return matchedLocation == RoutePaths.splash ? null : RoutePaths.splash;
  }

  if (!session.isAuthenticated || session.role == null) {
    if (_publicAuthRoutes.contains(matchedLocation)) {
      return null;
    }
    return session.errorMessage != null ? RoutePaths.login : RoutePaths.welcome;
  }

  final role = session.role!;
  final homeRoute = homeRouteForRole(role);

  // Authenticated users cannot revisit splash, welcome, or public login/reset screens.
  if (matchedLocation == RoutePaths.splash ||
      _publicAuthRoutes.contains(matchedLocation)) {
    return homeRoute;
  }

  // Enforce role isolation between Employee and Admin route trees.
  if (role == UserRole.employee &&
      (matchedLocation == '/admin' || matchedLocation.startsWith('/admin/'))) {
    return RoutePaths.employeeDashboard;
  }
  if (role == UserRole.admin &&
      (matchedLocation == '/employee' ||
          matchedLocation.startsWith('/employee/'))) {
    return RoutePaths.adminDashboard;
  }

  return null;
}

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    ref.listen<AuthSessionState>(
      authSessionProvider,
      (_, _) => notifyListeners(),
    );
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final session = ref.read(authSessionProvider);
      return resolveAuthRedirect(
        session: session,
        matchedLocation: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePaths.welcome,
        name: RouteNames.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        name: RouteNames.resetPassword,
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.changePassword,
        name: RouteNames.changePassword,
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return EmployeeShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.employeeDashboard,
                name: RouteNames.employeeDashboard,
                builder: (context, state) => const EmployeeDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.employeeLeads,
                name: RouteNames.employeeLeads,
                builder: (context, state) => const EmployeeLeadsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    name: RouteNames.employeeLeadDetail,
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final leadId = state.pathParameters['id']!;
                      return EmployeeLeadDetailScreen(leadId: leadId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.employeeCalls,
                name: RouteNames.employeeCalls,
                builder: (context, state) => const EmployeeCallsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.employeeCallHistory,
                name: RouteNames.employeeCallHistory,
                builder: (context, state) =>
                    const EmployeeCallsScreen(showHistoryTitle: true),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.employeeProfile,
                name: RouteNames.employeeProfile,
                builder: (context, state) => const EmployeeProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.employeeCustomers,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EmployeeRecordsScreen(
          module: EmployeeRecordModule.customers,
          title: 'Customers',
        ),
      ),
      GoRoute(
        path: RoutePaths.employeeFollowUps,
        name: RouteNames.employeeFollowUps,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EmployeeRecordsScreen(
          module: EmployeeRecordModule.followUps,
          title: 'Follow-ups',
        ),
      ),
      GoRoute(
        path: RoutePaths.employeeTasks,
        name: RouteNames.employeeTasks,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EmployeeRecordsScreen(
          module: EmployeeRecordModule.tasks,
          title: 'My Tasks',
        ),
      ),
      GoRoute(
        path: RoutePaths.employeeNotifications,
        name: RouteNames.employeeNotifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EmployeeRecordsScreen(
          module: EmployeeRecordModule.notifications,
          title: 'Notifications',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdminShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.adminDashboard,
                name: RouteNames.adminDashboard,
                builder: (context, state) => const AdminDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.adminLeads,
                builder: (context, state) => const AdminModuleScreen(
                  module: AdminModule.leads,
                  title: 'Manage Leads',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.adminEmployees,
                builder: (context, state) => const AdminModuleScreen(
                  module: AdminModule.employees,
                  title: 'Employee Management',
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.adminMore,
                builder: (context, state) => const AdminMoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.adminLeadAssignment,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.leads,
          title: 'Lead Assignment',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminCalls,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.calls,
          title: 'Call Activity',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminCallRecordings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.recordings,
          title: 'Call Recordings',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminReports,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.reports,
          title: 'Reports & Analytics',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminReviews,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.reviews,
          title: 'Reviews & Feedback',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminFollowUpMonitoring,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AdminModuleScreen(
          module: AdminModule.followUps,
          title: 'Follow-up Monitoring',
        ),
      ),
      GoRoute(
        path: RoutePaths.adminNotifications,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const EmployeeRecordsScreen(
          module: EmployeeRecordModule.notifications,
          title: 'Notifications',
        ),
      ),
    ],
  );
});
