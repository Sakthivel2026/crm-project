import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/core/widgets/widgets.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/employee/dashboard/data/repositories/employee_dashboard_repository_impl.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_data.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_stats.dart';
import 'package:employee_app/features/employee/dashboard/domain/repositories/employee_dashboard_repository.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart'
    as leads_enums;
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_list_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_leads_screen.dart';

class _TestSocketService extends SocketService {
  _TestSocketService() : super(env: EnvConfig.load());

  @override
  void connect({String? accessToken}) {}

  @override
  void disconnect() {}
}

class _TestAuthRepository implements AuthRepository {
  _TestAuthRepository(this._user);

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

class _TestDashboardRepository implements EmployeeDashboardRepository {
  @override
  Future<EmployeeDashboardData> getDashboardOverview() async {
    return const EmployeeDashboardData(
      stats: EmployeeDashboardStats(
        myLeadsCount: 2,
        callsMadeCount: 1,
        pendingFollowUpsCount: 1,
        completedTasksCount: 0,
      ),
      recentLeads: [],
    );
  }
}

class _FakeLeadsRepository implements LeadsRepository {
  Future<PaginatedLeadsResult> Function(GetLeadsParams params)? onGetLeads;
  final List<GetLeadsParams> capturedParams = [];

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) {
    capturedParams.add(params);
    if (onGetLeads != null) {
      return onGetLeads!(params);
    }
    return Future.value(
      const PaginatedLeadsResult(
        leads: [],
        pagination: PaginationMeta(
          page: 1,
          limit: 20,
          total: 0,
          totalPages: 0,
          hasNextPage: false,
          hasPreviousPage: false,
        ),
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

LeadEntity _sampleLead({
  required String id,
  required String fullName,
  String? companyName = 'Apex Corp',
  String phone = '+919876543210',
  String? email = 'lead@apex.test',
  leads_enums.LeadStatus status = leads_enums.LeadStatus.pending,
  leads_enums.LeadPriority priority = leads_enums.LeadPriority.high,
  DateTime? lastContactedAt,
}) {
  final now = DateTime(2026, 12, 19, 10, 0);
  return LeadEntity(
    id: id,
    fullName: fullName,
    companyName: companyName,
    phone: phone,
    email: email,
    status: status,
    priority: priority,
    assignedAt: now,
    lastContactedAt: lastContactedAt,
    createdAt: now,
    updatedAt: now,
    assignedTo: const LeadUserSummary(
      id: 'emp-1',
      fullName: 'Anita Verma',
      email: 'anita@crm.local',
      role: UserRole.employee,
    ),
    summary: const LeadSummaryCounts(
      callLogsCount: 1,
      followUpsCount: 0,
      tasksCount: 0,
      historyCount: 2,
    ),
  );
}

Future<void> _pumpLeadsScreen(
  WidgetTester tester, {
  required _FakeLeadsRepository repository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [leadsRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.forRole(UserRole.employee),
        home: const EmployeeLeadsScreen(),
      ),
    ),
  );
}

void main() {
  group('LeadsListNotifier & EmployeeLeadsScreen', () {
    testWidgets(
      'shows initial loading indicator then renders loaded leads and count',
      (tester) async {
        final completer = Completer<PaginatedLeadsResult>();
        final repo = _FakeLeadsRepository()
          ..onGetLeads = (_) => completer.future;

        await _pumpLeadsScreen(tester, repository: repo);
        await tester.pump();

        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(find.text('Loading leads...'), findsOneWidget);

        completer.complete(
          PaginatedLeadsResult(
            leads: [
              _sampleLead(
                id: 'lead-1',
                fullName: 'Rajesh Kumar',
                companyName: 'Apex Logistics',
                phone: '+919876543210',
                email: 'rajesh@apex.test',
                status: leads_enums.LeadStatus.pending,
                priority: leads_enums.LeadPriority.urgent,
                lastContactedAt: DateTime(2026, 12, 18),
              ),
              _sampleLead(
                id: 'lead-2',
                fullName: 'Neha Kapoor',
                companyName: null,
                phone: '+918765432109',
                email: null,
                status: leads_enums.LeadStatus.notInterested,
                priority: leads_enums.LeadPriority.low,
              ),
            ],
            pagination: const PaginationMeta(
              page: 1,
              limit: 20,
              total: 2,
              totalPages: 1,
              hasNextPage: false,
              hasPreviousPage: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('My Leads'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(find.text('Rajesh Kumar'), findsOneWidget);
        expect(find.text('Apex Logistics'), findsOneWidget);
        expect(find.text('+919876543210'), findsOneWidget);
        expect(find.text('rajesh@apex.test'), findsOneWidget);
        expect(find.text('Urgent Priority'), findsOneWidget);
        expect(find.text('Last contact Dec 18, 2026'), findsOneWidget);
        expect(find.text('Neha Kapoor'), findsOneWidget);
        expect(find.text('Not Interested'), findsAtLeastNWidgets(2));
      },
    );

    testWidgets(
      'shows unfiltered empty state and filtered empty state with Clear Filters',
      (tester) async {
        final repo = _FakeLeadsRepository()
          ..onGetLeads = (_) async => const PaginatedLeadsResult(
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

        await _pumpLeadsScreen(tester, repository: repo);
        await tester.pumpAndSettle();

        expect(find.text('No leads assigned yet'), findsOneWidget);
        expect(find.text('Refresh'), findsOneWidget);

        // Select status filter -> should show filtered empty state with Clear Filters
        await tester.tap(find.widgetWithText(ChoiceChip, 'Called'));
        await tester.pumpAndSettle();

        expect(find.text('No matching leads'), findsOneWidget);
        expect(find.text('Clear Filters'), findsOneWidget);

        await tester.tap(find.text('Clear Filters'));
        await tester.pumpAndSettle();

        expect(find.text('No leads assigned yet'), findsOneWidget);
        expect(repo.capturedParams.last.status, isNull);
      },
    );

    testWidgets('renders error state and recovers on Retry tap', (
      tester,
    ) async {
      var fail = true;
      final repo = _FakeLeadsRepository()
        ..onGetLeads = (_) async {
          if (fail) {
            throw const ServerException('Leads service unavailable');
          }
          return PaginatedLeadsResult(
            leads: [_sampleLead(id: 'lead-1', fullName: 'Recovered Lead')],
            pagination: const PaginationMeta(
              page: 1,
              limit: 20,
              total: 1,
              totalPages: 1,
              hasNextPage: false,
              hasPreviousPage: false,
            ),
          );
        };

      await _pumpLeadsScreen(tester, repository: repo);
      await tester.pumpAndSettle();

      expect(find.text('Unable to load leads'), findsOneWidget);
      expect(find.text('Leads service unavailable'), findsOneWidget);

      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Recovered Lead'), findsOneWidget);
    });

    testWidgets(
      'debounces search input, clears search, and filters by status and priority',
      (tester) async {
        final repo = _FakeLeadsRepository()
          ..onGetLeads = (params) async {
            return PaginatedLeadsResult(
              leads: [
                _sampleLead(
                  id: 'lead-1',
                  fullName: params.search?.isNotEmpty == true
                      ? 'Matched ${params.search}'
                      : 'Lead Default',
                  status: params.status ?? leads_enums.LeadStatus.pending,
                  priority: params.priority ?? leads_enums.LeadPriority.medium,
                ),
              ],
              pagination: PaginationMeta(
                page: params.page,
                limit: params.limit,
                total: 1,
                totalPages: 1,
                hasNextPage: false,
                hasPreviousPage: false,
              ),
            );
          };

        await _pumpLeadsScreen(tester, repository: repo);
        await tester.pumpAndSettle();
        expect(repo.capturedParams, hasLength(1));

        // Enter search text -> debounced, should not fire immediately
        await tester.enterText(find.byType(TextFormField), 'Apex');
        await tester.pump(const Duration(milliseconds: 100));
        expect(repo.capturedParams, hasLength(1));

        // After debounce duration, request fires once with search='Apex'
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(repo.capturedParams, hasLength(2));
        expect(repo.capturedParams.last.search, 'Apex');
        expect(find.text('Matched Apex'), findsOneWidget);

        // Clear search button resets query immediately
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(repo.capturedParams.last.search, '');

        // Tap Status filter chip -> resets to page 1 with status
        await tester.tap(find.widgetWithText(ChoiceChip, 'Follow-up'));
        await tester.pumpAndSettle();
        expect(
          repo.capturedParams.last.status,
          leads_enums.LeadStatus.followUp,
        );
        expect(repo.capturedParams.last.page, 1);

        // Tap Priority filter chip -> sends priority alongside status
        await tester.tap(find.widgetWithText(ChoiceChip, 'Urgent'));
        await tester.pumpAndSettle();
        expect(
          repo.capturedParams.last.status,
          leads_enums.LeadStatus.followUp,
        );
        expect(
          repo.capturedParams.last.priority,
          leads_enums.LeadPriority.urgent,
        );
        expect(repo.capturedParams.last.page, 1);
      },
    );

    test('paginates cleanly, deduplicates leads, prevents duplicate concurrent loadMore, and supports pull-to-refresh', () async {
      final page2Completer = Completer<PaginatedLeadsResult>();
      var refreshCalls = 0;

      final repo = _FakeLeadsRepository()
        ..onGetLeads = (params) async {
          if (params.page == 2) {
            return page2Completer.future;
          }
          refreshCalls++;
          return PaginatedLeadsResult(
            leads: [
              _sampleLead(
                id: 'lead-1',
                fullName: refreshCalls > 1 ? 'Refreshed Lead 1' : 'Lead 1',
              ),
              _sampleLead(id: 'lead-2', fullName: 'Lead 2'),
            ],
            pagination: const PaginationMeta(
              page: 1,
              limit: 20,
              total: 3,
              totalPages: 2,
              hasNextPage: true,
              hasPreviousPage: false,
            ),
          );
        };

      final container = ProviderContainer(
        overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(leadsListProvider.notifier);

      // Duplicate loadInitial calls only fire once while initial/loaded
      await Future.wait([notifier.loadInitial(), notifier.loadInitial()]);
      expect(repo.capturedParams, hasLength(1));
      expect(container.read(leadsListProvider).leads, hasLength(2));

      // Concurrent loadMore calls trigger ONLY ONE page-2 request
      final f1 = notifier.loadMore();
      final f2 = notifier.loadMore();
      expect(container.read(leadsListProvider).isLoadingMore, isTrue);
      expect(repo.capturedParams.where((p) => p.page == 2).length, 1);

      // Page 2 returns a duplicate 'lead-2' plus new 'lead-3' -> deduplicated
      page2Completer.complete(
        PaginatedLeadsResult(
          leads: [
            _sampleLead(id: 'lead-2', fullName: 'Lead 2 Duplicate'),
            _sampleLead(id: 'lead-3', fullName: 'Lead 3'),
          ],
          pagination: const PaginationMeta(
            page: 2,
            limit: 20,
            total: 3,
            totalPages: 2,
            hasNextPage: false,
            hasPreviousPage: true,
          ),
        ),
      );
      await Future.wait([f1, f2]);

      final afterLoadMore = container.read(leadsListProvider);
      expect(afterLoadMore.isLoadingMore, isFalse);
      expect(afterLoadMore.leads.map((l) => l.id).toList(), [
        'lead-1',
        'lead-2',
        'lead-3',
      ]);
      expect(afterLoadMore.hasNextPage, isFalse);

      // Further loadMore when hasNextPage is false does nothing
      await notifier.loadMore();
      expect(repo.capturedParams.where((p) => p.page == 2).length, 1);

      // Pull-to-refresh resets to page 1 and preserves updated data
      await notifier.refresh();
      final refreshed = container.read(leadsListProvider);
      expect(refreshed.currentPage, 1);
      expect(refreshed.leads.first.fullName, 'Refreshed Lead 1');
    });

    testWidgets(
      'pull-to-refresh and Dashboard quick action navigate to EmployeeLeadsScreen',
      (tester) async {
        final employeeUser = AuthUser(
          id: 'emp-1',
          email: 'anita@crm.local',
          fullName: 'Anita Verma',
          role: UserRole.employee,
          isActive: true,
          createdAt: DateTime(2026, 12, 19),
        );

        var fetchCount = 0;
        final repo = _FakeLeadsRepository()
          ..onGetLeads = (_) async {
            fetchCount++;
            return PaginatedLeadsResult(
              leads: [
                _sampleLead(
                  id: 'lead-1',
                  fullName: fetchCount > 1
                      ? 'Updated After Pull'
                      : 'Dashboard Nav Lead',
                ),
              ],
              pagination: const PaginationMeta(
                page: 1,
                limit: 20,
                total: 1,
                totalPages: 1,
                hasNextPage: false,
                hasPreviousPage: false,
              ),
            );
          };

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(
                _TestAuthRepository(employeeUser),
              ),
              socketServiceProvider.overrideWithValue(_TestSocketService()),
              employeeDashboardRepositoryProvider.overrideWithValue(
                _TestDashboardRepository(),
              ),
              leadsRepositoryProvider.overrideWithValue(repo),
            ],
            child: const CrmApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Navigate via Dashboard Quick Action "My Leads"
        await tester.tap(find.text('My Leads').first);
        await tester.pumpAndSettle();

        expect(find.byType(EmployeeLeadsScreen), findsOneWidget);
        expect(find.text('Dashboard Nav Lead'), findsOneWidget);

        // Pull-to-refresh on the list
        await tester.fling(
          find.text('Dashboard Nav Lead'),
          const Offset(0, 300),
          1000,
        );
        await tester.pumpAndSettle();

        expect(find.text('Updated After Pull'), findsOneWidget);
      },
    );
  });
}
