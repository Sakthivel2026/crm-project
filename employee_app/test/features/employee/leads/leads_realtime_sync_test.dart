import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/app/app.dart';
import 'package:employee_app/core/config/env_config.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/realtime/socket_events.dart';
import 'package:employee_app/core/realtime/socket_service.dart';
import 'package:employee_app/core/services/phone_dialer_service.dart';
import 'package:employee_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:employee_app/features/auth/domain/entities/auth_session_result.dart';
import 'package:employee_app/features/auth/domain/entities/auth_tokens.dart';
import 'package:employee_app/features/auth/domain/entities/auth_user.dart';
import 'package:employee_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:employee_app/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:employee_app/features/employee/calls/data/repositories/calls_repository_impl.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_log_entity.dart';
import 'package:employee_app/features/employee/calls/domain/repositories/calls_repository.dart';
import 'package:employee_app/features/employee/dashboard/data/repositories/employee_dashboard_repository_impl.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_data.dart';
import 'package:employee_app/features/employee/dashboard/domain/entities/employee_dashboard_stats.dart';
import 'package:employee_app/features/employee/dashboard/domain/repositories/employee_dashboard_repository.dart';
import 'package:employee_app/features/employee/follow_ups/data/repositories/follow_ups_repository_impl.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_entity.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_status.dart';
import 'package:employee_app/features/employee/follow_ups/domain/repositories/follow_ups_repository.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_history_entry.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/lead_detail_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_list_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_realtime_sync_provider.dart';

class _TestSocketService extends SocketService {
  _TestSocketService() : super(env: EnvConfig.load());

  int connectCalls = 0;
  int disconnectCalls = 0;
  int ensureConnectedCalls = 0;
  bool simulatedConnected = false;

  @override
  bool get isConnected => simulatedConnected;

  @override
  void connect({String? accessToken}) {
    connectCalls++;
    simulatedConnected = true;
    debugEmitConnectionStatus(SocketConnectionStatus.connected);
  }

  @override
  void ensureConnected() {
    ensureConnectedCalls++;
    if (!simulatedConnected) {
      simulatedConnected = true;
      debugEmitConnectionStatus(SocketConnectionStatus.reconnected);
    }
  }

  @override
  void disconnect() {
    disconnectCalls++;
    simulatedConnected = false;
    debugEmitConnectionStatus(SocketConnectionStatus.disconnected);
  }
}

class _FakeAuthRepository implements AuthRepository {
  AuthUser? currentUser;
  AuthTokens? storedTokens = const AuthTokens(
    accessToken: 'access-1',
    refreshToken: 'refresh-1',
  );

  @override
  Future<AuthTokens?> getStoredTokens() async => storedTokens;

  @override
  Future<AuthUser> getProfile() async {
    return currentUser!;
  }

  @override
  Future<UserRole?> getStoredRole() async => currentUser?.role;

  @override
  Future<void> clearStoredSession() async {
    storedTokens = null;
  }

  @override
  Future<void> logout() async {
    storedTokens = null;
  }

  @override
  Future<int> logoutAll() async {
    storedTokens = null;
    return 1;
  }

  @override
  Future<AuthSessionResult> login({
    required String email,
    required String password,
    String? deviceName,
  }) async {
    storedTokens = const AuthTokens(
      accessToken: 'access-2',
      refreshToken: 'refresh-2',
    );
    return AuthSessionResult(user: currentUser!, tokens: storedTokens!);
  }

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

class _FakeLeadsRepository implements LeadsRepository {
  int getLeadsCalls = 0;
  int getLeadDetailCalls = 0;
  int getLeadHistoryCalls = 0;

  Future<PaginatedLeadsResult> Function(GetLeadsParams params)? onGetLeads;
  Future<LeadEntity> Function(String id)? onGetLeadById;
  Future<PaginatedLeadHistoryResult> Function(GetLeadHistoryParams params)?
  onGetLeadHistory;

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) async {
    getLeadsCalls++;
    if (onGetLeads != null) {
      return onGetLeads!(params);
    }
    return PaginatedLeadsResult(
      leads: [_lead()],
      pagination: const PaginationMeta(
        page: 1,
        limit: 20,
        total: 1,
        totalPages: 1,
        hasNextPage: false,
        hasPreviousPage: false,
      ),
    );
  }

  @override
  Future<LeadEntity> getLeadById(String id) async {
    getLeadDetailCalls++;
    if (onGetLeadById != null) {
      return onGetLeadById!(id);
    }
    return _lead(id: id);
  }

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) async {
    getLeadHistoryCalls++;
    if (onGetLeadHistory != null) {
      return onGetLeadHistory!(params);
    }
    return PaginatedLeadHistoryResult(
      lead: LeadHistoryLeadSnapshot(
        id: params.leadId,
        fullName: 'Rajesh Kumar',
        phone: '+919876543210',
        status: LeadStatus.pending,
        priority: LeadPriority.high,
        assignedToId: 'emp-1',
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
    );
  }

  @override
  Future<LeadEntity> updateLead(UpdateLeadParams params) =>
      throw UnimplementedError();
}

class _FakeCallsRepository implements CallsRepository {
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
  Future<CallLogEntity> createCall(CreateCallParams params) =>
      throw UnimplementedError();
}

class _FakeFollowUpsRepository implements FollowUpsRepository {
  int getFollowUpsCalls = 0;
  Future<PaginatedFollowUpsResult> Function(GetFollowUpsParams params)?
  onGetFollowUps;

  @override
  Future<PaginatedFollowUpsResult> getFollowUps(
    GetFollowUpsParams params,
  ) async {
    getFollowUpsCalls++;
    if (onGetFollowUps != null) {
      return onGetFollowUps!(params);
    }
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
  Future<FollowUpEntity> createFollowUp(CreateFollowUpParams params) =>
      throw UnimplementedError();

  @override
  Future<FollowUpEntity> updateFollowUp(UpdateFollowUpParams params) =>
      throw UnimplementedError();

  @override
  Future<FollowUpEntity> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  ) => throw UnimplementedError();

  @override
  Future<void> deleteFollowUp(String followUpId) async {}
}

class _FakeDialerService implements PhoneDialerService {
  @override
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber) async {
    return const PhoneDialResult(status: PhoneDialStatus.launched);
  }
}

class _FakeDashboardRepository implements EmployeeDashboardRepository {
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

LeadEntity _lead({
  String id = 'lead-1',
  String fullName = 'Rajesh Kumar',
  String? companyName = 'Apex Logistics',
  String phone = '+919876543210',
  LeadStatus status = LeadStatus.pending,
  LeadPriority priority = LeadPriority.high,
  DateTime? updatedAt,
}) {
  final ts = updatedAt ?? DateTime.utc(2026, 12, 20, 10, 0);
  return LeadEntity(
    id: id,
    fullName: fullName,
    companyName: companyName,
    phone: phone,
    email: 'rajesh@apex.test',
    status: status,
    priority: priority,
    assignedToId: 'emp-1',
    createdAt: DateTime.utc(2026, 12, 18, 9, 0),
    updatedAt: ts,
    summary: const LeadSummaryCounts(
      callLogsCount: 0,
      followUpsCount: 0,
      tasksCount: 0,
      historyCount: 1,
    ),
  );
}

Map<String, dynamic> _leadJson({
  required String id,
  required String fullName,
  String? companyName = 'Apex Logistics',
  String phone = '+919876543210',
  String status = 'PENDING',
  String priority = 'HIGH',
  required String updatedAtIso,
}) {
  return {
    'id': id,
    'customerId': 'cust-1',
    'fullName': fullName,
    'companyName': companyName,
    'email': 'lead@apex.test',
    'phone': phone,
    'source': 'Website',
    'notes': 'Socket sync payload',
    'status': status,
    'priority': priority,
    'assignedToId': 'emp-1',
    'assignedById': 'admin-1',
    'createdById': 'admin-1',
    'assignedAt': updatedAtIso,
    'lastContactedAt': null,
    'createdAt': '2026-12-18T09:00:00.000Z',
    'updatedAt': updatedAtIso,
    'customer': null,
    'assignedTo': {
      'id': 'emp-1',
      'fullName': 'Anita Verma',
      'email': 'anita@crm.local',
      'role': 'EMPLOYEE',
    },
    'assignedBy': null,
    'createdBy': null,
    'summary': {
      'callLogsCount': 0,
      'followUpsCount': 0,
      'tasksCount': 0,
      'historyCount': 1,
    },
  };
}

Map<String, dynamic> _followUpJson({
  required String id,
  required String leadId,
  required String scheduledAtIso,
  required String updatedAtIso,
  String status = 'PENDING',
  String leadStatus = 'FOLLOW_UP',
  String? notes = 'Scheduled via admin/socket',
}) {
  return {
    'id': id,
    'leadId': leadId,
    'customerId': 'cust-1',
    'employeeId': 'emp-1',
    'callLogId': null,
    'scheduledAt': scheduledAtIso,
    'status': status,
    'notes': notes,
    'completedAt': null,
    'createdAt': '2026-12-20T09:00:00.000Z',
    'updatedAt': updatedAtIso,
    'employee': {
      'id': 'emp-1',
      'fullName': 'Anita Verma',
      'email': 'anita@crm.local',
      'role': 'EMPLOYEE',
    },
    'lead': {
      'id': leadId,
      'fullName': 'Rajesh Kumar',
      'phone': '+919876543210',
      'status': leadStatus,
      'priority': 'HIGH',
      'assignedToId': 'emp-1',
    },
    'customer': null,
    'callLog': null,
  };
}

AuthUser _employeeUser({String id = 'emp-1', String name = 'Anita Verma'}) {
  return AuthUser(
    id: id,
    email: '$id@crm.local',
    fullName: name,
    role: UserRole.employee,
    isActive: true,
    createdAt: DateTime.utc(2026, 12, 18),
  );
}

void main() {
  group('Phase 4.0.8 – Real-Time Leads & Follow-Ups Socket.IO Sync', () {
    test('handles lead:assigned and leads:assigned without extra API calls, prevents duplicates, and preserves active filters', () async {
      final socket = _TestSocketService();
      final authRepo = _FakeAuthRepository()..currentUser = _employeeUser();
      final leadsRepo = _FakeLeadsRepository();

      final container = ProviderContainer(
        overrides: [
          socketServiceProvider.overrideWithValue(socket),
          authRepositoryProvider.overrideWithValue(authRepo),
          leadsRepositoryProvider.overrideWithValue(leadsRepo),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initialize();
      final listNotifier = container.read(leadsListProvider.notifier);
      await listNotifier.loadInitial();
      expect(leadsRepo.getLeadsCalls, 1);

      // New lead:assigned with full payload -> prepended without API call
      socket.debugEmitEvent(SocketEvents.leadAssigned, {
        'lead': _leadJson(
          id: 'lead-2',
          fullName: 'Meera Nair',
          priority: 'URGENT',
          updatedAtIso: '2026-12-20T12:00:00.000Z',
        ),
        'isReassignment': false,
      });
      await Future<void>.delayed(Duration.zero);

      var state = container.read(leadsListProvider);
      expect(leadsRepo.getLeadsCalls, 1);
      expect(state.leads.map((e) => e.id).toList(), ['lead-2', 'lead-1']);
      expect(state.totalCount, 2);

      // Duplicate lead:assigned -> ignored/deduplicated (still length 2, total 2)
      socket.debugEmitEvent(SocketEvents.leadAssigned, {
        'lead': _leadJson(
          id: 'lead-2',
          fullName: 'Meera Nair',
          priority: 'URGENT',
          updatedAtIso: '2026-12-20T12:00:00.000Z',
        ),
      });
      await Future<void>.delayed(Duration.zero);
      state = container.read(leadsListProvider);
      expect(state.leads.map((e) => e.id).toList(), ['lead-2', 'lead-1']);
      expect(state.totalCount, 2);

      // Filter by URGENT priority, then emit leads:assigned bulk payload with 1 matching + 1 non-matching
      await listNotifier.setPriorityFilter(LeadPriority.urgent);
      expect(leadsRepo.getLeadsCalls, 2);

      socket.debugEmitEvent(SocketEvents.leadsAssigned, {
        'assignedCount': 2,
        'leads': [
          _leadJson(
            id: 'lead-3',
            fullName: 'Urgent Lead',
            priority: 'URGENT',
            updatedAtIso: '2026-12-20T12:05:00.000Z',
          ),
          _leadJson(
            id: 'lead-4',
            fullName: 'Low Priority Lead',
            priority: 'LOW',
            updatedAtIso: '2026-12-20T12:05:00.000Z',
          ),
        ],
      });
      await Future<void>.delayed(Duration.zero);

      state = container.read(leadsListProvider);
      expect(leadsRepo.getLeadsCalls, 2);
      expect(state.leads.any((l) => l.id == 'lead-3'), isTrue);
      expect(state.leads.any((l) => l.id == 'lead-4'), isFalse);
    });

    test('prevents stale socket payloads from overwriting newer local lead and follow-up data', () async {
      final socket = _TestSocketService();
      final authRepo = _FakeAuthRepository()..currentUser = _employeeUser();
      final leadsRepo = _FakeLeadsRepository()
        ..onGetLeadById = (_) async => _lead(
          id: 'lead-1',
          fullName: 'Fresh Local Lead',
          status: LeadStatus.completed,
          updatedAt: DateTime.utc(2026, 12, 20, 15, 0),
        );
      final callsRepo = _FakeCallsRepository();
      final followUpsRepo = _FakeFollowUpsRepository()
        ..onGetFollowUps = (_) async => PaginatedFollowUpsResult(
          followUps: [
            FollowUpEntity(
              id: 'fu-1',
              leadId: 'lead-1',
              employeeId: 'emp-1',
              scheduledAt: DateTime.utc(2026, 12, 22, 10, 0),
              status: FollowUpStatus.completed,
              notes: 'Newer local note',
              createdAt: DateTime.utc(2026, 12, 20, 9, 0),
              updatedAt: DateTime.utc(2026, 12, 20, 15, 0),
              employee: const FollowUpEmployeeSummary(
                id: 'emp-1',
                fullName: 'Anita Verma',
                email: 'anita@crm.local',
                role: UserRole.employee,
              ),
              lead: const FollowUpLeadSummary(
                id: 'lead-1',
                fullName: 'Fresh Local Lead',
                phone: '+919876543210',
                status: LeadStatus.completed,
                priority: LeadPriority.high,
                assignedToId: 'emp-1',
              ),
            ),
          ],
          pagination: const PaginationMeta(
            page: 1,
            limit: 25,
            total: 1,
            totalPages: 1,
            hasNextPage: false,
            hasPreviousPage: false,
          ),
        );

      final container = ProviderContainer(
        overrides: [
          socketServiceProvider.overrideWithValue(socket),
          authRepositoryProvider.overrideWithValue(authRepo),
          leadsRepositoryProvider.overrideWithValue(leadsRepo),
          callsRepositoryProvider.overrideWithValue(callsRepo),
          followUpsRepositoryProvider.overrideWithValue(followUpsRepo),
          phoneDialerServiceProvider.overrideWithValue(_FakeDialerService()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initialize();
      final detailSub = container.listen(
        leadDetailProvider('lead-1'),
        (_, _) {},
      );
      addTearDown(detailSub.close);
      final detailNotifier = container.read(
        leadDetailProvider('lead-1').notifier,
      );
      await detailNotifier.loadInitial();
      expect(leadsRepo.getLeadDetailCalls, 1);

      // Older lead:assigned payload (12:00 < 15:00) -> ignored
      socket.debugEmitEvent(SocketEvents.leadAssigned, {
        'lead': _leadJson(
          id: 'lead-1',
          fullName: 'Stale Old Lead',
          status: 'PENDING',
          updatedAtIso: '2026-12-20T12:00:00.000Z',
        ),
      });
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(leadDetailProvider('lead-1')).lead?.fullName,
        'Fresh Local Lead',
      );
      expect(
        container.read(leadDetailProvider('lead-1')).lead?.status,
        LeadStatus.completed,
      );

      // Older follow_up:updated payload (13:00 < 15:00) -> ignored
      socket.debugEmitEvent(SocketEvents.followUpUpdated, {
        'action': 'UPDATED',
        'followUp': _followUpJson(
          id: 'fu-1',
          leadId: 'lead-1',
          scheduledAtIso: '2026-12-21T10:00:00.000Z',
          updatedAtIso: '2026-12-20T13:00:00.000Z',
          status: 'PENDING',
          notes: 'Stale socket note',
        ),
      });
      await Future<void>.delayed(Duration.zero);

      final fuState = container.read(leadDetailProvider('lead-1')).followUps;
      expect(fuState.first.status, FollowUpStatus.completed);
      expect(fuState.first.notes, 'Newer local note');
    });

    test('synchronizes lead detail and follow-ups on follow_up:updated (CREATED/DELETED) and falls back cleanly on incomplete payloads', () async {
      final socket = _TestSocketService();
      final authRepo = _FakeAuthRepository()..currentUser = _employeeUser();
      final leadsRepo = _FakeLeadsRepository();
      final callsRepo = _FakeCallsRepository();
      final followUpsRepo = _FakeFollowUpsRepository();

      final container = ProviderContainer(
        overrides: [
          socketServiceProvider.overrideWithValue(socket),
          authRepositoryProvider.overrideWithValue(authRepo),
          leadsRepositoryProvider.overrideWithValue(leadsRepo),
          callsRepositoryProvider.overrideWithValue(callsRepo),
          followUpsRepositoryProvider.overrideWithValue(followUpsRepo),
          phoneDialerServiceProvider.overrideWithValue(_FakeDialerService()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authSessionProvider.notifier).initialize();
      final detailSub = container.listen(
        leadDetailProvider('lead-1'),
        (_, _) {},
      );
      addTearDown(detailSub.close);
      final detailNotifier = container.read(
        leadDetailProvider('lead-1').notifier,
      );
      await detailNotifier.loadInitial();
      expect(leadsRepo.getLeadDetailCalls, 1);
      expect(followUpsRepo.getFollowUpsCalls, 1);

      // Complete follow_up:updated CREATED -> updates followUps & lead status without GET /follow-ups
      socket.debugEmitEvent(SocketEvents.followUpUpdated, {
        'action': 'CREATED',
        'followUp': _followUpJson(
          id: 'fu-rt-1',
          leadId: 'lead-1',
          scheduledAtIso: '2026-12-22T11:00:00.000Z',
          updatedAtIso: '2026-12-20T12:00:00.000Z',
          leadStatus: 'FOLLOW_UP',
          notes: 'Realtime scheduled follow-up',
        ),
      });
      await Future<void>.delayed(Duration.zero);

      var detailState = container.read(leadDetailProvider('lead-1'));
      expect(followUpsRepo.getFollowUpsCalls, 1);
      expect(detailState.followUps, hasLength(1));
      expect(detailState.followUps.first.id, 'fu-rt-1');
      expect(detailState.lead?.status, LeadStatus.followUp);

      // follow_up:updated DELETED -> removes in-memory without GET /follow-ups
      socket.debugEmitEvent(SocketEvents.followUpUpdated, {
        'action': 'DELETED',
        'followUpId': 'fu-rt-1',
        'leadId': 'lead-1',
      });
      await Future<void>.delayed(Duration.zero);

      detailState = container.read(leadDetailProvider('lead-1'));
      expect(followUpsRepo.getFollowUpsCalls, 1);
      expect(detailState.followUps, isEmpty);
      expect(detailState.followUpsStatus, LeadFollowUpsStatus.empty);

      // Incomplete lead:assigned -> targeted refresh on open lead detail
      socket.debugEmitEvent(SocketEvents.leadAssigned, {'leadId': 'lead-1'});
      await Future<void>.delayed(Duration.zero);
      expect(leadsRepo.getLeadDetailCalls, greaterThan(1));

      // Incomplete follow_up:updated -> targeted refresh of follow-ups
      socket.debugEmitEvent(SocketEvents.followUpUpdated, {
        'action': 'UPDATED',
        'leadId': 'lead-1',
      });
      await Future<void>.delayed(Duration.zero);
      expect(followUpsRepo.getFollowUpsCalls, 2);

      // Closing subscription disposes autoDispose detail provider; subsequent events do not hit API
      final callsBeforeDispose = leadsRepo.getLeadDetailCalls;
      detailSub.close();
      await Future<void>.delayed(Duration.zero);
      socket.debugEmitEvent(SocketEvents.leadAssigned, {'leadId': 'lead-1'});
      await Future<void>.delayed(Duration.zero);
      expect(leadsRepo.getLeadDetailCalls, callsBeforeDispose);
    });

    test('prevents duplicate listeners, cleans up on logout/dispose, and triggers coalesced refresh only on reconnection', () async {
      final socket = _TestSocketService();
      final authRepo = _FakeAuthRepository()..currentUser = _employeeUser();
      final leadsRepo = _FakeLeadsRepository();

      final container = ProviderContainer(
        overrides: [
          socketServiceProvider.overrideWithValue(socket),
          authRepositoryProvider.overrideWithValue(authRepo),
          leadsRepositoryProvider.overrideWithValue(leadsRepo),
        ],
      );
      addTearDown(container.dispose);

      // Authenticate -> listeners attached ONCE per event
      await container.read(authSessionProvider.notifier).initialize();
      final syncService = container.read(leadsRealtimeSyncProvider);
      expect(syncService.isSubscribed, isTrue);

      syncService.setAuthenticated(true);
      expect(socket.listenerCountForEvent(SocketEvents.leadAssigned), 1);
      expect(socket.listenerCountForEvent(SocketEvents.leadsAssigned), 1);
      expect(socket.listenerCountForEvent(SocketEvents.followUpUpdated), 1);

      final listNotifier = container.read(leadsListProvider.notifier);
      await listNotifier.loadInitial();
      expect(leadsRepo.getLeadsCalls, 1);

      // Initial connected status must NOT trigger extra API refresh
      socket.debugEmitConnectionStatus(SocketConnectionStatus.connected);
      await Future<void>.delayed(Duration.zero);
      expect(leadsRepo.getLeadsCalls, 1);

      // Disconnect + Reconnect -> triggers ONE refresh (rapid 2nd reconnect suppressed by cooldown)
      socket.debugEmitConnectionStatus(SocketConnectionStatus.disconnected);
      socket.debugEmitConnectionStatus(SocketConnectionStatus.reconnected);
      await Future<void>.delayed(Duration.zero);
      expect(leadsRepo.getLeadsCalls, 2);

      socket.debugEmitConnectionStatus(SocketConnectionStatus.reconnected);
      await Future<void>.delayed(Duration.zero);
      expect(leadsRepo.getLeadsCalls, 2);

      // Logout -> disconnects socket, detaches listeners, and resets list state
      await container.read(authSessionProvider.notifier).logout();
      expect(syncService.isSubscribed, isFalse);
      expect(socket.listenerCountForEvent(SocketEvents.leadAssigned), 0);
      expect(container.read(leadsListProvider).leads, isEmpty);
      expect(container.read(leadsListProvider).status, LeadsListStatus.initial);

      // Re-login as another user -> listeners re-attach cleanly (still count 1)
      authRepo.currentUser = _employeeUser(id: 'emp-2', name: 'Vikram Singh');
      await container
          .read(authSessionProvider.notifier)
          .login(email: 'emp-2@crm.local', password: 'Password!1');
      expect(syncService.isSubscribed, isTrue);
      expect(socket.listenerCountForEvent(SocketEvents.leadAssigned), 1);
    });

    testWidgets(
      'handles Android app resume reconnection cleanly when authenticated',
      (tester) async {
        final socket = _TestSocketService();
        final authRepo = _FakeAuthRepository()..currentUser = _employeeUser();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              socketServiceProvider.overrideWithValue(socket),
              authRepositoryProvider.overrideWithValue(authRepo),
              employeeDashboardRepositoryProvider.overrideWithValue(
                _FakeDashboardRepository(),
              ),
              leadsRepositoryProvider.overrideWithValue(_FakeLeadsRepository()),
            ],
            child: const CrmApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(socket.connectCalls, 1);

        // Simulate socket drop while backgrounded, then app resume
        socket.simulatedConnected = false;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        expect(socket.ensureConnectedCalls, 1);
        expect(socket.simulatedConnected, isTrue);
      },
    );
  });
}
