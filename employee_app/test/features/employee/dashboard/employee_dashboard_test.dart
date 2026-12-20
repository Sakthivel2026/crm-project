import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/network/dio_client.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/widgets/widgets.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/employee/dashboard/data/repositories/employee_dashboard_repository_impl.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_data.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_stats.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/recent_lead_summary.dart';
import 'package:employee_app/features/employee/dashboard/domain/repositories/employee_dashboard_repository.dart';
import 'package:employee_app/features/employee/calls/data/repositories/calls_repository_impl.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_log_entity.dart';
import 'package:employee_app/features/employee/calls/domain/repositories/calls_repository.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';

class _DashboardTestSocketService extends SocketService {
  _DashboardTestSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

class _EmptyRecordsAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final key = options.path.split('/').last;
    final collection = switch (key) {
      'follow-ups' => 'followUps',
      'tasks' => 'tasks',
      'notifications' => 'notifications',
      'customers' => 'customers',
      _ => throw StateError('Unexpected test request: ${options.path}'),
    };
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': {
          collection: [],
          'pagination': {
            'page': 1,
            'limit': 50,
            'total': 0,
            'totalPages': 0,
            'hasNextPage': false,
            'hasPreviousPage': false,
          },
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _AuthenticatedEmployeeAuthRepo implements AuthRepository {
  _AuthenticatedEmployeeAuthRepo(this._user);

  final AuthUser _user;

  @override
  Future<AuthTokens?> getStoredTokens() async =>
      const AuthTokens(accessToken: 'emp-access', refreshToken: 'emp-refresh');

  @override
  Future<AuthUser> getProfile() async => _user;

  @override
  Future<UserRole?> getStoredRole() async => _user.role;

  @override
  Future<void> clearStoredSession() async {}

  @override
  Future<void> logout() async {}

  @override
  Future<int> logoutAll() async => 1;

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

class _ConfigurableDashboardRepo implements EmployeeDashboardRepository {
  Future<EmployeeDashboardData> Function()? onFetch;

  @override
  Future<EmployeeDashboardData> getDashboardOverview() {
    if (onFetch != null) {
      return onFetch!();
    }
    return Future.value(
      EmployeeDashboardData(
        unreadNotificationsCount: 2,
        stats: const EmployeeDashboardStats(
          myLeadsCount: 14,
          callsMadeCount: 9,
          pendingFollowUpsCount: 4,
          completedTasksCount: 7,
        ),
        recentLeads: [
          RecentLeadSummary(
            id: 'lead-1',
            customerName: 'Vikram Patel',
            companyName: 'Orion Tech',
            phoneNumber: '+91 98111 22334',
            status: CrmStatusType.pending,
            priority: LeadPriority.high,
            assignedAt: DateTime(2026, 12, 19),
          ),
          RecentLeadSummary(
            id: 'lead-2',
            customerName: 'Sneha Nair',
            companyName: 'Nova Health',
            phoneNumber: '+91 98222 33445',
            status: CrmStatusType.followUp,
            priority: LeadPriority.medium,
            assignedAt: DateTime(2026, 12, 18),
          ),
        ],
      ),
    );
  }
}

class _StubLeadsRepository implements LeadsRepository {
  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) async {
    return const PaginatedLeadsResult(
      leads: [],
      pagination: PaginationMeta(
        page: 1,
        limit: 20,
        total: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      ),
    );
  }

  @override
  Future<LeadEntity> getLeadById(String id) => throw UnimplementedError();

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) => throw UnimplementedError();

  @override
  Future<LeadEntity> updateLead(UpdateLeadParams params) =>
      throw UnimplementedError();
}

class _StubCallsRepository implements CallsRepository {
  @override
  Future<CallLogEntity> createCall(CreateCallParams params) =>
      throw UnimplementedError();

  @override
  Future<PaginatedCallsResult> getCalls(GetCallsParams params) async {
    return const PaginatedCallsResult(
      calls: [],
      pagination: PaginationMeta(
        page: 1,
        limit: 50,
        total: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      ),
    );
  }
}

Future<void> _pumpAuthenticatedApp(
  WidgetTester tester, {
  required AuthUser user,
  required EmployeeDashboardRepository dashboardRepo,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          _AuthenticatedEmployeeAuthRepo(user),
        ),
        socketServiceProvider.overrideWithValue(_DashboardTestSocketService()),
        employeeDashboardRepositoryProvider.overrideWithValue(dashboardRepo),
        leadsRepositoryProvider.overrideWithValue(_StubLeadsRepository()),
        callsRepositoryProvider.overrideWithValue(_StubCallsRepository()),
        dioClientProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: 'https://test.invalid/api/v1'))
            ..httpClientAdapter = _EmptyRecordsAdapter(),
        ),
      ],
      child: const CrmApp(),
    ),
  );
}

void main() {
  final employeeUser = AuthUser(
    id: 'emp-42',
    email: 'anita@crm.local',
    fullName: 'Anita Verma',
    phone: '+91 90000 11111',
    role: UserRole.employee,
    isActive: true,
    createdAt: DateTime.parse('2026-12-19T08:00:00.000Z'),
  );

  testWidgets('renders authenticated employee name, stats, and recent leads', (
    tester,
  ) async {
    final repo = _ConfigurableDashboardRepo();
    await _pumpAuthenticatedApp(
      tester,
      user: employeeUser,
      dashboardRepo: repo,
    );
    await tester.pumpAndSettle();

    // Authenticated header details
    expect(find.text('Hello, Anita Verma'), findsOneWidget);
    expect(find.text('AV'), findsOneWidget);
    expect(find.text('Employee • anita@crm.local'), findsOneWidget);

    expect(find.text('Preview Data'), findsNothing);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('My Leads'), findsAtLeastNWidgets(2));
    expect(find.text('Calls Made'), findsOneWidget);
    expect(find.text('Pending Follow-ups'), findsOneWidget);
    expect(find.text('Completed Tasks'), findsOneWidget);

    // Recent leads details
    expect(find.text('Recent Leads'), findsOneWidget);
    expect(find.text('Vikram Patel'), findsOneWidget);
    expect(find.text('Orion Tech'), findsOneWidget);
    expect(find.text('+91 98111 22334'), findsOneWidget);
    expect(find.text('Priority: High'), findsOneWidget);
    expect(find.text('Sneha Nair'), findsOneWidget);
    expect(find.text('View All →'), findsOneWidget);
  });

  testWidgets('renders loading state while dashboard data is fetching', (
    tester,
  ) async {
    final completer = Completer<EmployeeDashboardData>();
    final repo = _ConfigurableDashboardRepo()..onFetch = () => completer.future;

    await _pumpAuthenticatedApp(
      tester,
      user: employeeUser,
      dashboardRepo: repo,
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Loading your dashboard...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    completer.complete(
      const EmployeeDashboardData(
        stats: EmployeeDashboardStats(
          myLeadsCount: 1,
          callsMadeCount: 0,
          pendingFollowUpsCount: 0,
          completedTasksCount: 0,
        ),
        recentLeads: [],
      ),
    );
    await tester.pumpAndSettle();
  });

  testWidgets(
    'renders empty state when dashboard has zero stats and no leads',
    (tester) async {
      final repo = _ConfigurableDashboardRepo()
        ..onFetch = () async => const EmployeeDashboardData(
          stats: EmployeeDashboardStats(
            myLeadsCount: 0,
            callsMadeCount: 0,
            pendingFollowUpsCount: 0,
            completedTasksCount: 0,
          ),
          recentLeads: [],
        );

      await _pumpAuthenticatedApp(
        tester,
        user: employeeUser,
        dashboardRepo: repo,
      );
      await tester.pumpAndSettle();

      expect(find.text('No dashboard activity yet'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
    },
  );

  testWidgets('renders error state and retries successfully', (tester) async {
    var shouldFail = true;
    final repo = _ConfigurableDashboardRepo()
      ..onFetch = () async {
        if (shouldFail) {
          throw const ServerException('Dashboard service unavailable');
        }
        return const EmployeeDashboardData(
          stats: EmployeeDashboardStats(
            myLeadsCount: 6,
            callsMadeCount: 3,
            pendingFollowUpsCount: 2,
            completedTasksCount: 5,
          ),
          recentLeads: [],
        );
      };

    await _pumpAuthenticatedApp(
      tester,
      user: employeeUser,
      dashboardRepo: repo,
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Unavailable'), findsOneWidget);
    expect(find.text('Dashboard service unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('6'), findsOneWidget);
    expect(find.text('No recent leads'), findsOneWidget);
  });

  testWidgets(
    'quick actions and bottom navigation navigate across tabs and placeholders',
    (tester) async {
      final repo = _ConfigurableDashboardRepo();
      await _pumpAuthenticatedApp(
        tester,
        user: employeeUser,
        dashboardRepo: repo,
      );
      await tester.pumpAndSettle();

      // Bottom Navigation: Home, Leads, Calls, History, Profile
      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Leads')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Search leads'), findsOneWidget);
      expect(find.text('No leads assigned yet'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Calls')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Call a customer'), findsOneWidget);
      expect(find.text('No calls yet'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('History')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Call History'), findsOneWidget);

      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Profile')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Anita Verma'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);

      // Back to Home
      await tester.tap(
        find.descendant(of: navBar, matching: find.text('Home')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hello, Anita Verma'), findsOneWidget);

      // Quick Action: Follow-ups loads records from the API.
      await tester.ensureVisible(find.text('Follow-ups'));
      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();
      expect(find.text('Follow-ups'), findsOneWidget);
      expect(find.text('No scheduled follow-ups'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Quick Action: My Tasks loads assigned tasks from the API.
      await tester.ensureVisible(find.text('My Tasks'));
      await tester.tap(find.text('My Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('My Tasks'), findsOneWidget);
      expect(find.text('No assigned tasks'), findsOneWidget);
    },
  );
}
