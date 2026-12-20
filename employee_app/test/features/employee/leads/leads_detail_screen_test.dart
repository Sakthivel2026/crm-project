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
import 'package:employee_app/features/employee/calls/data/repositories/calls_repository_impl.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_log_entity.dart';
import 'package:employee_app/features/employee/calls/domain/repositories/calls_repository.dart';
import 'package:employee_app/features/employee/follow_ups/data/repositories/follow_ups_repository_impl.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_entity.dart';
import 'package:employee_app/features/employee/follow_ups/domain/repositories/follow_ups_repository.dart';
import 'package:employee_app/features/employee/dashboard/data/repositories/employee_dashboard_repository_impl.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_data.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_stats.dart';
import 'package:employee_app/features/employee/dashboard/domain/repositories/employee_dashboard_repository.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart'
    as leads_enums;
import 'package:employee_app/features/employee/leads/domain/entities/lead_history_entry.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/lead_detail_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_lead_detail_screen.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_leads_screen.dart';
import 'package:employee_app/features/employee/leads/presentation/widgets/lead_list_card.dart';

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
        myLeadsCount: 1,
        callsMadeCount: 0,
        pendingFollowUpsCount: 0,
        completedTasksCount: 0,
      ),
      recentLeads: [],
    );
  }
}

class _FakeDetailLeadsRepository implements LeadsRepository {
  Future<PaginatedLeadsResult> Function(GetLeadsParams params)? onGetLeads;
  Future<LeadEntity> Function(String id)? onGetLeadById;
  Future<PaginatedLeadHistoryResult> Function(GetLeadHistoryParams params)?
  onGetLeadHistory;
  Future<LeadEntity> Function(UpdateLeadParams params)? onUpdateLead;

  final List<UpdateLeadParams> capturedUpdates = [];
  final List<Map<String, dynamic>> capturedUpdateBodies = [];

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) {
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
  Future<LeadEntity> getLeadById(String id) {
    if (onGetLeadById != null) {
      return onGetLeadById!(id);
    }
    throw UnimplementedError();
  }

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) {
    if (onGetLeadHistory != null) {
      return onGetLeadHistory!(params);
    }
    return Future.value(
      PaginatedLeadHistoryResult(
        lead: LeadHistoryLeadSnapshot(
          id: params.leadId,
          fullName: 'Lead',
          phone: '+919876543210',
          status: leads_enums.LeadStatus.pending,
          priority: leads_enums.LeadPriority.medium,
        ),
        history: const [],
        pagination: const PaginationMeta(
          page: 1,
          limit: 15,
          total: 0,
          totalPages: 0,
          hasNextPage: false,
          hasPreviousPage: false,
        ),
      ),
    );
  }

  @override
  Future<LeadEntity> updateLead(UpdateLeadParams params) {
    capturedUpdates.add(params);
    capturedUpdateBodies.add(params.toRequestBody());
    if (onUpdateLead != null) {
      return onUpdateLead!(params);
    }
    throw UnimplementedError();
  }
}

LeadEntity _buildLead({
  String id = 'lead-101',
  String fullName = 'Rajesh Kumar',
  String? companyName = 'Apex Logistics',
  String phone = '+919876543210',
  String? email = 'rajesh@apex.test',
  String? source = 'Website',
  String? notes = 'Requested pricing sheet',
  leads_enums.LeadStatus status = leads_enums.LeadStatus.pending,
  leads_enums.LeadPriority priority = leads_enums.LeadPriority.high,
  LeadUserSummary? assignedTo = const LeadUserSummary(
    id: 'emp-1',
    fullName: 'Anita Verma',
    email: 'anita@crm.local',
    role: UserRole.employee,
  ),
  LeadCustomerSummary? customer = const LeadCustomerSummary(
    id: 'cust-1',
    fullName: 'Rajesh Kumar',
    companyName: 'Apex Logistics',
    phone: '+919876543210',
    city: 'Bengaluru',
  ),
  DateTime? assignedAt,
  DateTime? lastContactedAt,
  int historyCount = 2,
}) {
  final now = DateTime(2026, 12, 19, 10, 0);
  return LeadEntity(
    id: id,
    fullName: fullName,
    companyName: companyName,
    phone: phone,
    email: email,
    source: source,
    notes: notes,
    status: status,
    priority: priority,
    assignedToId: assignedTo?.id,
    assignedAt: assignedAt,
    lastContactedAt: lastContactedAt,
    createdAt: now,
    updatedAt: now,
    assignedTo: assignedTo,
    customer: customer,
    summary: LeadSummaryCounts(
      callLogsCount: 3,
      followUpsCount: 2,
      tasksCount: 1,
      historyCount: historyCount,
    ),
  );
}

LeadHistoryEntry _historyEntry({
  required String id,
  String leadId = 'lead-101',
  required String action,
  leads_enums.LeadStatus? previousStatus,
  leads_enums.LeadStatus? newStatus,
  String? note,
  String? changedByName = 'Anita Verma',
}) {
  return LeadHistoryEntry(
    id: id,
    leadId: leadId,
    action: action,
    previousStatus: previousStatus,
    newStatus: newStatus,
    note: note,
    changedBy: changedByName != null
        ? LeadUserSummary(
            id: 'emp-1',
            fullName: changedByName,
            email: 'anita@crm.local',
            role: UserRole.employee,
          )
        : null,
    createdAt: DateTime(2026, 12, 19, 11, 30),
  );
}

class _FakeEmptyCallsRepository implements CallsRepository {
  @override
  Future<PaginatedCallsResult> getCalls(GetCallsParams params) async {
    return const PaginatedCallsResult(
      calls: [],
      pagination: PaginationMeta(
        page: 1,
        limit: 1,
        total: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      ),
    );
  }

  @override
  Future<CallLogEntity> createCall(CreateCallParams params) {
    throw UnimplementedError();
  }
}

class _FakeEmptyFollowUpsRepository implements FollowUpsRepository {
  @override
  Future<PaginatedFollowUpsResult> getFollowUps(
    GetFollowUpsParams params,
  ) async {
    return const PaginatedFollowUpsResult(
      followUps: [],
      pagination: PaginationMeta(
        page: 1,
        limit: 25,
        total: 0,
        totalPages: 0,
        hasNextPage: false,
        hasPreviousPage: false,
      ),
    );
  }

  @override
  Future<FollowUpEntity> createFollowUp(CreateFollowUpParams params) {
    throw UnimplementedError();
  }

  @override
  Future<FollowUpEntity> updateFollowUp(UpdateFollowUpParams params) {
    throw UnimplementedError();
  }

  @override
  Future<FollowUpEntity> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteFollowUp(String followUpId) {
    throw UnimplementedError();
  }
}

Future<void> _pumpDetailScreen(
  WidgetTester tester, {
  required String leadId,
  required _FakeDetailLeadsRepository repository,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(repository),
        callsRepositoryProvider.overrideWithValue(_FakeEmptyCallsRepository()),
        followUpsRepositoryProvider.overrideWithValue(
          _FakeEmptyFollowUpsRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.forRole(UserRole.employee),
        home: EmployeeLeadDetailScreen(leadId: leadId),
      ),
    ),
  );
}

void main() {
  group('LeadDetailNotifier & EmployeeLeadDetailScreen', () {
    testWidgets(
      'shows loading state then displays full lead detail fields and summary counts',
      (tester) async {
        final detailCompleter = Completer<LeadEntity>();
        final repo = _FakeDetailLeadsRepository()
          ..onGetLeadById = (_) => detailCompleter.future;

        await _pumpDetailScreen(tester, leadId: 'lead-101', repository: repo);
        await tester.pump();

        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(find.text('Loading lead details...'), findsOneWidget);

        detailCompleter.complete(
          _buildLead(
            assignedAt: DateTime(2026, 12, 18, 9, 0),
            lastContactedAt: DateTime(2026, 12, 19, 14, 15),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lead Details'), findsOneWidget);
        expect(find.text('Rajesh Kumar'), findsOneWidget);
        expect(find.text('Apex Logistics'), findsOneWidget);
        expect(find.text('Source: Website'), findsOneWidget);
        expect(find.text('+919876543210'), findsOneWidget);
        expect(find.text('rajesh@apex.test'), findsOneWidget);
        expect(find.text('Bengaluru'), findsOneWidget);
        expect(find.text('Anita Verma'), findsOneWidget);
        expect(find.text('Requested pricing sheet'), findsOneWidget);
        expect(find.text('3'), findsOneWidget); // Calls
        expect(find.text('2'), findsAtLeastNWidgets(2)); // Follow-ups & History
        expect(find.text('1'), findsOneWidget); // Tasks
        expect(find.text('No history yet'), findsOneWidget);
      },
    );

    testWidgets('handles nullable lead fields cleanly without crashing', (
      tester,
    ) async {
      final repo = _FakeDetailLeadsRepository()
        ..onGetLeadById = (_) async => _buildLead(
          companyName: null,
          email: null,
          source: null,
          notes: null,
          assignedTo: null,
          customer: null,
          assignedAt: null,
          lastContactedAt: null,
        );

      await _pumpDetailScreen(tester, leadId: 'lead-101', repository: repo);
      await tester.pumpAndSettle();

      expect(find.text('Rajesh Kumar'), findsOneWidget);
      expect(find.text('Not provided'), findsOneWidget);
      expect(find.text('Unassigned'), findsOneWidget);
      expect(find.text('Not assigned'), findsOneWidget);
      expect(find.text('Not contacted yet'), findsOneWidget);
      expect(find.text('No notes added yet.'), findsOneWidget);
    });

    testWidgets('shows detail API error and recovers on Retry tap', (
      tester,
    ) async {
      var shouldFail = true;
      final repo = _FakeDetailLeadsRepository()
        ..onGetLeadById = (_) async {
          if (shouldFail) {
            throw const NotFoundException('Lead not found');
          }
          return _buildLead();
        };

      await _pumpDetailScreen(tester, leadId: 'lead-101', repository: repo);
      await tester.pumpAndSettle();

      expect(find.text('Unable to load lead details'), findsOneWidget);
      expect(find.text('Lead not found'), findsOneWidget);

      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Rajesh Kumar'), findsOneWidget);
    });

    testWidgets(
      'renders history timeline, supports independent history error/retry and pagination',
      (tester) async {
        var failHistory = true;
        final repo = _FakeDetailLeadsRepository();
        repo.onGetLeadById = (_) async => _buildLead();
        repo.onGetLeadHistory = (params) async {
          if (failHistory) {
            throw const ServerException('History service down');
          }
          if (params.page == 2) {
            return PaginatedLeadHistoryResult(
              lead: const LeadHistoryLeadSnapshot(
                id: 'lead-101',
                fullName: 'Rajesh Kumar',
                phone: '+919876543210',
                status: leads_enums.LeadStatus.pending,
                priority: leads_enums.LeadPriority.high,
              ),
              history: [
                _historyEntry(
                  id: 'h-2',
                  action: 'CREATED',
                  newStatus: leads_enums.LeadStatus.pending,
                  note: null,
                  changedByName: 'CRM Admin',
                ),
              ],
              pagination: const PaginationMeta(
                page: 2,
                limit: 15,
                total: 2,
                totalPages: 2,
                hasNextPage: false,
                hasPreviousPage: true,
              ),
            );
          }

          return PaginatedLeadHistoryResult(
            lead: const LeadHistoryLeadSnapshot(
              id: 'lead-101',
              fullName: 'Rajesh Kumar',
              phone: '+919876543210',
              status: leads_enums.LeadStatus.pending,
              priority: leads_enums.LeadPriority.high,
            ),
            history: [
              _historyEntry(
                id: 'h-1',
                action: 'STATUS_CHANGED',
                previousStatus: leads_enums.LeadStatus.pending,
                newStatus: leads_enums.LeadStatus.called,
                note: 'Initial discovery call',
              ),
            ],
            pagination: const PaginationMeta(
              page: 1,
              limit: 15,
              total: 2,
              totalPages: 2,
              hasNextPage: true,
              hasPreviousPage: false,
            ),
          );
        };

        await _pumpDetailScreen(tester, leadId: 'lead-101', repository: repo);
        await tester.pumpAndSettle();

        // Lead detail succeeds even when history fails independently
        expect(find.text('Rajesh Kumar'), findsOneWidget);
        expect(find.text('Unable to load history'), findsOneWidget);
        expect(find.text('History service down'), findsOneWidget);

        failHistory = false;
        await tester.ensureVisible(find.text('Retry'));
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.text('Status Changed'), findsOneWidget);
        expect(find.text('Initial discovery call'), findsOneWidget);
        expect(find.text('Load More History'), findsOneWidget);

        await tester.ensureVisible(find.text('Load More History'));
        await tester.tap(find.text('Load More History'));
        await tester.pumpAndSettle();

        expect(find.text('Created'), findsOneWidget);
        expect(find.text('Load More History'), findsNothing);
      },
    );

    testWidgets(
      'validates empty updates, updates status/priority/notes, clears notes with null, and refreshes history',
      (tester) async {
        var currentLead = _buildLead(notes: 'Old note');
        var historyEntries = [
          _historyEntry(
            id: 'h-initial',
            action: 'CREATED',
            newStatus: leads_enums.LeadStatus.pending,
          ),
        ];

        final repo = _FakeDetailLeadsRepository();
        repo.onGetLeadById = (_) async => currentLead;
        repo.onGetLeadHistory = (_) async => PaginatedLeadHistoryResult(
          lead: LeadHistoryLeadSnapshot(
            id: currentLead.id,
            fullName: currentLead.fullName,
            phone: currentLead.phone,
            status: currentLead.status,
            priority: currentLead.priority,
          ),
          history: historyEntries,
          pagination: PaginationMeta(
            page: 1,
            limit: 15,
            total: historyEntries.length,
            totalPages: 1,
            hasNextPage: false,
            hasPreviousPage: false,
          ),
        );
        repo.onUpdateLead = (params) async {
          currentLead = _buildLead(
            status: params.status ?? currentLead.status,
            priority: params.priority ?? currentLead.priority,
            notes: params.clearNotes
                ? null
                : (params.notes ?? currentLead.notes),
            historyCount: historyEntries.length + 1,
          );
          historyEntries = [
            _historyEntry(
              id: 'h-${historyEntries.length + 1}',
              action: 'STATUS_CHANGED',
              previousStatus: leads_enums.LeadStatus.pending,
              newStatus: currentLead.status,
              note: currentLead.notes,
            ),
            ...historyEntries,
          ];
          return currentLead;
        };

        await _pumpDetailScreen(tester, leadId: 'lead-101', repository: repo);
        await tester.pumpAndSettle();

        // Open Edit mode -> save without changes -> blocked
        await tester.ensureVisible(find.text('Edit'));
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Make a change to status, priority, or notes before saving.',
          ),
          findsOneWidget,
        );
        expect(repo.capturedUpdateBodies, isEmpty);

        // Update status -> Called, priority -> Urgent, notes -> 'Follow up Friday'
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Called'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'Called'));
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Urgent'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'Urgent'));
        await tester.enterText(find.byType(TextFormField), 'Follow up Friday');
        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(repo.capturedUpdateBodies.last, {
          'status': 'CALLED',
          'priority': 'URGENT',
          'notes': 'Follow up Friday',
        });
        expect(find.text('Lead updated successfully.'), findsOneWidget);
        expect(find.text('Status Changed'), findsOneWidget);
        expect(find.text('Follow up Friday'), findsAtLeastNWidgets(1));

        // Edit again -> clear notes explicitly -> sends {'notes': null}
        await tester.ensureVisible(find.text('Edit'));
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        expect(repo.capturedUpdateBodies.last, {'notes': null});
        expect(find.text('No notes added yet.'), findsOneWidget);
      },
    );

    test('prevents stale responses when loading different lead IDs', () async {
      final slowCompleter = Completer<LeadEntity>();
      final repo = _FakeDetailLeadsRepository()
        ..onGetLeadById = (id) {
          if (id == 'lead-1') {
            return slowCompleter.future;
          }
          return Future.value(
            _buildLead(id: 'lead-2', fullName: 'Second Lead'),
          );
        };

      final container = ProviderContainer(
        overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      // Start loading lead-1 and immediately load lead-2 in its own scoped provider
      final sub1 = container.listen(leadDetailProvider('lead-1'), (_, _) {});
      final sub2 = container.listen(leadDetailProvider('lead-2'), (_, _) {});

      final f1 = container
          .read(leadDetailProvider('lead-1').notifier)
          .loadDetail();
      await container.read(leadDetailProvider('lead-2').notifier).loadDetail();

      expect(
        container.read(leadDetailProvider('lead-2')).lead?.fullName,
        'Second Lead',
      );

      // Dispose lead-1 before its slow call finishes -> stale completion is ignored
      sub1.close();
      slowCompleter.complete(_buildLead(id: 'lead-1', fullName: 'First Lead'));
      await f1;

      expect(
        container.read(leadDetailProvider('lead-2')).lead?.fullName,
        'Second Lead',
      );
      sub2.close();
    });

    testWidgets(
      'navigates from LeadListCard to detail screen, updates lead, and returns to updated Leads list card',
      (tester) async {
        final employeeUser = AuthUser(
          id: 'emp-1',
          email: 'anita@crm.local',
          fullName: 'Anita Verma',
          role: UserRole.employee,
          isActive: true,
          createdAt: DateTime(2026, 12, 19),
        );

        var leadState = _buildLead(
          id: 'lead-nav-1',
          fullName: 'Nav Lead',
          status: leads_enums.LeadStatus.pending,
          priority: leads_enums.LeadPriority.medium,
          notes: 'Initial note',
        );

        final repo = _FakeDetailLeadsRepository();
        repo.onGetLeads = (_) async => PaginatedLeadsResult(
          leads: [leadState],
          pagination: const PaginationMeta(
            page: 1,
            limit: 20,
            total: 1,
            totalPages: 1,
            hasNextPage: false,
            hasPreviousPage: false,
          ),
        );
        repo.onGetLeadById = (_) async => leadState;
        repo.onUpdateLead = (params) async {
          leadState = _buildLead(
            id: 'lead-nav-1',
            fullName: 'Nav Lead',
            status: params.status ?? leadState.status,
            priority: params.priority ?? leadState.priority,
            notes: params.notes ?? leadState.notes,
          );
          return leadState;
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
              callsRepositoryProvider.overrideWithValue(
                _FakeEmptyCallsRepository(),
              ),
              followUpsRepositoryProvider.overrideWithValue(
                _FakeEmptyFollowUpsRepository(),
              ),
            ],
            child: const CrmApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Open Leads tab
        await tester.tap(find.text('My Leads').first);
        await tester.pumpAndSettle();
        expect(find.byType(EmployeeLeadsScreen), findsOneWidget);
        expect(find.text('Nav Lead'), findsOneWidget);

        // Tap LeadListCard -> pushes EmployeeLeadDetailScreen
        await tester.tap(find.text('Nav Lead'));
        await tester.pumpAndSettle();
        expect(find.byType(EmployeeLeadDetailScreen), findsOneWidget);
        expect(find.text('Lead Details'), findsOneWidget);

        // Update status from Pending -> Completed
        await tester.ensureVisible(find.text('Edit'));
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.widgetWithText(ChoiceChip, 'Completed'),
        );
        await tester.tap(find.widgetWithText(ChoiceChip, 'Completed'));
        await tester.ensureVisible(find.text('Save Changes'));
        await tester.tap(find.text('Save Changes'));
        await tester.pumpAndSettle();

        // Navigate back to My Leads list -> card reflects Completed status
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();

        expect(find.byType(EmployeeLeadsScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(LeadListCard),
            matching: find.text('Completed'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
