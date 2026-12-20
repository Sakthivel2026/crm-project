import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/services/phone_dialer_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/employee/calls/data/models/call_log_model.dart';
import 'package:employee_app/features/employee/calls/data/repositories/calls_repository_impl.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_log_entity.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_outcome.dart';
import 'package:employee_app/features/employee/calls/domain/repositories/calls_repository.dart';
import 'package:employee_app/features/employee/follow_ups/data/repositories/follow_ups_repository_impl.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_entity.dart';
import 'package:employee_app/features/employee/follow_ups/domain/repositories/follow_ups_repository.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_history_entry.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_list_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_lead_detail_screen.dart';
import 'package:employee_app/features/employee/leads/presentation/widgets/record_call_sheet.dart';

class _FakePhoneDialerService implements PhoneDialerService {
  final List<String?> dialedNumbers = [];
  PhoneDialResult Function(String? rawPhoneNumber)? onLaunch;

  @override
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber) async {
    dialedNumbers.add(rawPhoneNumber);
    if (onLaunch != null) {
      return onLaunch!(rawPhoneNumber);
    }
    if (rawPhoneNumber == null || rawPhoneNumber.trim().isEmpty) {
      return const PhoneDialResult(
        status: PhoneDialStatus.missingNumber,
        message: 'No phone number is available for this lead.',
      );
    }
    final normalized = UrlLauncherPhoneDialerService.normalizeDialableNumber(
      rawPhoneNumber,
    );
    if (normalized == null) {
      return const PhoneDialResult(
        status: PhoneDialStatus.invalidNumber,
        message: 'Lead phone number format is invalid for dialing.',
      );
    }
    return PhoneDialResult(
      status: PhoneDialStatus.launched,
      normalizedNumber: normalized,
    );
  }
}

class _FakeLeadsRepository implements LeadsRepository {
  Future<LeadEntity> Function(String id)? onGetLeadById;
  Future<PaginatedLeadHistoryResult> Function(GetLeadHistoryParams params)?
  onGetLeadHistory;
  Future<PaginatedLeadsResult> Function(GetLeadsParams params)? onGetLeads;

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) async {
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
    if (onGetLeadById != null) {
      return onGetLeadById!(id);
    }
    return _lead(id: id);
  }

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) async {
    if (onGetLeadHistory != null) {
      return onGetLeadHistory!(params);
    }
    return const PaginatedLeadHistoryResult(
      lead: LeadHistoryLeadSnapshot(
        id: 'lead-101',
        fullName: 'Rajesh Kumar',
        phone: '+91 98765 43210',
        status: LeadStatus.pending,
        priority: LeadPriority.high,
        assignedToId: 'emp-1',
      ),
      history: [],
      pagination: PaginationMeta(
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
  Future<LeadEntity> updateLead(UpdateLeadParams params) {
    throw UnimplementedError();
  }
}

class _FakeCallsRepository implements CallsRepository {
  final List<CreateCallParams> createCallRequests = [];
  Future<PaginatedCallsResult> Function(GetCallsParams params)? onGetCalls;
  Future<CallLogEntity> Function(CreateCallParams params)? onCreateCall;

  @override
  Future<PaginatedCallsResult> getCalls(GetCallsParams params) async {
    if (onGetCalls != null) {
      return onGetCalls!(params);
    }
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
  Future<CallLogEntity> createCall(CreateCallParams params) async {
    createCallRequests.add(params);
    if (onCreateCall != null) {
      return onCreateCall!(params);
    }
    return _callLog(
      outcome: params.outcome,
      durationSeconds: params.durationSeconds,
      notes: params.notes,
      phoneNumber: params.phoneNumber ?? '+919876543210',
    );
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

LeadEntity _lead({
  String id = 'lead-101',
  String fullName = 'Rajesh Kumar',
  String phone = '+91 98765 43210',
  LeadStatus status = LeadStatus.pending,
  LeadPriority priority = LeadPriority.high,
  int callLogsCount = 0,
  int historyCount = 1,
  DateTime? lastContactedAt,
}) {
  return LeadEntity(
    id: id,
    fullName: fullName,
    phone: phone,
    email: 'rajesh@apex.com',
    companyName: 'Apex Logistics',
    source: 'Website',
    status: status,
    priority: priority,
    notes: 'Requested brochure',
    customerId: 'cust-1',
    assignedToId: 'emp-1',
    assignedTo: const LeadUserSummary(
      id: 'emp-1',
      fullName: 'Anita Verma',
      email: 'anita@crm.local',
      role: UserRole.employee,
    ),
    summary: LeadSummaryCounts(
      callLogsCount: callLogsCount,
      followUpsCount: 0,
      tasksCount: 0,
      historyCount: historyCount,
    ),
    lastContactedAt: lastContactedAt,
    createdAt: DateTime.utc(2026, 12, 18, 9),
    updatedAt: DateTime.utc(2026, 12, 19, 10),
  );
}

CallLogEntity _callLog({
  String id = 'call-1',
  String leadId = 'lead-101',
  String phoneNumber = '+919876543210',
  CallOutcome outcome = CallOutcome.connected,
  int durationSeconds = 95,
  String? notes = 'Customer requested proposal over email',
  String employeeName = 'Anita Verma',
}) {
  final timestamp = DateTime.utc(2026, 12, 20, 10, 30);
  return CallLogEntity(
    id: id,
    leadId: leadId,
    customerId: 'cust-1',
    employeeId: 'emp-1',
    phoneNumber: phoneNumber,
    outcome: outcome,
    durationSeconds: durationSeconds,
    notes: notes,
    calledAt: timestamp,
    createdAt: timestamp,
    updatedAt: timestamp,
    employee: CallEmployeeSummary(
      id: 'emp-1',
      fullName: employeeName,
      email: 'anita@crm.local',
      role: UserRole.employee,
    ),
  );
}

Future<ProviderContainer> _pumpDetailScreen(
  WidgetTester tester, {
  required _FakeLeadsRepository leadsRepository,
  required _FakeCallsRepository callsRepository,
  required _FakePhoneDialerService dialerService,
  String leadId = 'lead-101',
}) async {
  late ProviderContainer container;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(leadsRepository),
        callsRepositoryProvider.overrideWithValue(callsRepository),
        followUpsRepositoryProvider.overrideWithValue(
          _FakeEmptyFollowUpsRepository(),
        ),
        phoneDialerServiceProvider.overrideWithValue(dialerService),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          container = ProviderScope.containerOf(context);
          return MaterialApp(
            theme: AppTheme.forRole(UserRole.employee),
            home: EmployeeLeadDetailScreen(leadId: leadId),
          );
        },
      ),
    ),
  );
  return container;
}

void main() {
  group('PhoneDialerService & Call Models Unit Tests', () {
    test(
      'normalizes valid phone numbers and rejects invalid/missing numbers',
      () {
        expect(
          UrlLauncherPhoneDialerService.normalizeDialableNumber(
            ' +91 98765-43210 ',
          ),
          '+919876543210',
        );
        expect(
          UrlLauncherPhoneDialerService.normalizeDialableNumber(
            '(044) 2456 7890',
          ),
          '04424567890',
        );
        expect(
          UrlLauncherPhoneDialerService.normalizeDialableNumber(''),
          isNull,
        );
        expect(
          UrlLauncherPhoneDialerService.normalizeDialableNumber('12345'),
          isNull,
        );
        expect(
          UrlLauncherPhoneDialerService.normalizeDialableNumber('abc-phone'),
          isNull,
        );
      },
    );

    test('UrlLauncherPhoneDialerService validates missing and invalid numbers before platform dialer call', () async {
      const service = UrlLauncherPhoneDialerService();

      final missing = await service.launchDialer('   ');
      expect(missing.status, PhoneDialStatus.missingNumber);
      expect(missing.isSuccess, isFalse);

      final invalid = await service.launchDialer('12-ab');
      expect(invalid.status, PhoneDialStatus.invalidNumber);
      expect(invalid.isSuccess, isFalse);
    });

    test('CallLogModel.fromJson parses backend call payload and CreateCallParams omits empty notes', () {
      final model = CallLogModel.fromJson({
        'id': 'call-99',
        'leadId': 'lead-101',
        'customerId': 'cust-1',
        'employeeId': 'emp-1',
        'phoneNumber': '+919876543210',
        'outcome': 'CALLBACK_REQUESTED',
        'durationSeconds': 145,
        'notes': 'Call again Friday 4 PM',
        'calledAt': '2026-12-20T09:15:00.000Z',
        'createdAt': '2026-12-20T09:15:05.000Z',
        'updatedAt': '2026-12-20T09:15:05.000Z',
        'employee': {
          'id': 'emp-1',
          'fullName': 'Anita Verma',
          'email': 'anita@crm.local',
          'role': 'EMPLOYEE',
        },
      });

      final entity = model.toEntity();
      expect(entity.outcome, CallOutcome.callbackRequested);
      expect(entity.durationSeconds, 145);
      expect(entity.employee.fullName, 'Anita Verma');

      const blankNotesParams = CreateCallParams(
        leadId: 'lead-101',
        outcome: CallOutcome.noAnswer,
        notes: '   ',
      );
      final body = blankNotesParams.toRequestBody();
      expect(body['outcome'], 'NO_ANSWER');
      expect(body.containsKey('notes'), isFalse);
      expect(body['durationSeconds'], 0);
    });
  });

  group('EmployeeLeadDetailScreen Calling & Interaction Workflow', () {
    testWidgets(
      'launches native dialer with lead phone and displays post-dial outcome prompt',
      (tester) async {
        final leadsRepo = _FakeLeadsRepository();
        final callsRepo = _FakeCallsRepository();
        final dialer = _FakePhoneDialerService();

        await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          callsRepository: callsRepo,
          dialerService: dialer,
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('lead-latest-call-empty')), findsOneWidget);
        expect(
          find.text('No calls recorded for this lead yet.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();

        expect(dialer.dialedNumbers, ['+91 98765 43210']);
        expect(find.byKey(const Key('lead-post-dial-prompt')), findsOneWidget);
        expect(
          find.text('Dialer opened. Record your call outcome when finished.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'handles missing phone, invalid phone, and dialer launch failures gracefully',
      (tester) async {
        final leadsRepo = _FakeLeadsRepository()
          ..onGetLeadById = (_) async => _lead(phone: '');
        final callsRepo = _FakeCallsRepository();
        final dialer = _FakePhoneDialerService();

        await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          callsRepository: callsRepo,
          dialerService: dialer,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('lead-dialer-error-banner')),
          findsOneWidget,
        );
        expect(
          find.text('No phone number is available for this lead.'),
          findsWidgets,
        );

        // Switch to invalid phone
        leadsRepo.onGetLeadById = (_) async => _lead(phone: 'not-a-number');
        await tester.tap(find.byIcon(Icons.refresh_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Lead phone number format is invalid for dialing.'),
          findsWidgets,
        );

        // Switch to valid phone with unavailable dialer
        leadsRepo.onGetLeadById = (_) async => _lead(phone: '+91 98765 43210');
        dialer.onLaunch = (_) => const PhoneDialResult(
          status: PhoneDialStatus.unavailable,
          message: 'Phone dialer is not available on this device.',
        );
        await tester.tap(find.byIcon(Icons.refresh_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Phone dialer is not available on this device.'),
          findsWidgets,
        );
      },
    );

    testWidgets(
      'validates call outcome & duration, prevents duplicate submissions, and refreshes detail/history/list on success',
      (tester) async {
        var currentLead = _lead(
          status: LeadStatus.pending,
          callLogsCount: 0,
          historyCount: 0,
        );
        var currentHistory = <LeadHistoryEntry>[];
        final createCompleter = Completer<CallLogEntity>();

        final leadsRepo = _FakeLeadsRepository()
          ..onGetLeads = (_) async {
            return PaginatedLeadsResult(
              leads: [currentLead],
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
          ..onGetLeadById = (_) async {
            return currentLead;
          }
          ..onGetLeadHistory = (_) async {
            return PaginatedLeadHistoryResult(
              lead: LeadHistoryLeadSnapshot(
                id: currentLead.id,
                fullName: currentLead.fullName,
                phone: currentLead.phone,
                status: currentLead.status,
                priority: currentLead.priority,
                assignedToId: currentLead.assignedToId,
              ),
              history: currentHistory,
              pagination: PaginationMeta(
                page: 1,
                limit: 15,
                total: currentHistory.length,
                totalPages: currentHistory.isEmpty ? 0 : 1,
                hasNextPage: false,
                hasPreviousPage: false,
              ),
            );
          };

        final callsRepo = _FakeCallsRepository()
          ..onCreateCall = (params) => createCompleter.future;
        final dialer = _FakePhoneDialerService();

        final container = await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          callsRepository: callsRepo,
          dialerService: dialer,
        );
        await container.read(leadsListProvider.notifier).loadInitial();
        await tester.pumpAndSettle();

        // Launch dialer, then open Record Outcome from prompt
        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('lead-post-dial-record-button')));
        await tester.pumpAndSettle();

        expect(find.byType(RecordCallSheet), findsOneWidget);

        // Submit without selecting outcome -> validation error
        await tester.ensureVisible(
          find.byKey(const Key('record-call-submit-button')),
        );
        await tester.tap(find.byKey(const Key('record-call-submit-button')));
        await tester.pumpAndSettle();
        expect(find.text('Please select a call outcome.'), findsOneWidget);
        expect(callsRepo.createCallRequests, isEmpty);

        // Select Callback Requested and enter invalid duration
        await tester.tap(
          find.byKey(const Key('call-outcome-CALLBACK_REQUESTED')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('record-call-duration-field')),
          '99999',
        );
        await tester.tap(find.byKey(const Key('record-call-submit-button')));
        await tester.pumpAndSettle();
        expect(
          find.text('Duration must be between 0 and 86400 seconds.'),
          findsOneWidget,
        );
        expect(callsRepo.createCallRequests, isEmpty);

        // Enter valid duration & notes, then tap twice quickly while in flight
        await tester.enterText(
          find.byKey(const Key('record-call-duration-field')),
          '120',
        );
        await tester.enterText(
          find.byKey(const Key('record-call-notes-field')),
          '  Requested callback tomorrow afternoon  ',
        );
        await tester.tap(find.byKey(const Key('record-call-submit-button')));
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('record-call-submit-button')),
          warnIfMissed: false,
        );
        await tester.pump();

        expect(callsRepo.createCallRequests.length, 1);
        final sent = callsRepo.createCallRequests.first;
        expect(sent.leadId, 'lead-101');
        expect(sent.outcome, CallOutcome.callbackRequested);
        expect(sent.durationSeconds, 120);
        expect(sent.notes, 'Requested callback tomorrow afternoon');

        // Update backend snapshot & complete call creation
        currentLead = _lead(
          status: LeadStatus.followUp,
          callLogsCount: 1,
          historyCount: 1,
          lastContactedAt: DateTime.utc(2026, 12, 20, 10, 30),
        );
        currentHistory = [
          LeadHistoryEntry(
            id: 'hist-call-1',
            leadId: 'lead-101',
            action: 'CALL_LOGGED',
            previousStatus: LeadStatus.pending,
            newStatus: LeadStatus.followUp,
            note: 'Requested callback tomorrow afternoon',
            changedBy: const LeadUserSummary(
              id: 'emp-1',
              fullName: 'Anita Verma',
              email: 'anita@crm.local',
              role: UserRole.employee,
            ),
            createdAt: DateTime.utc(2026, 12, 20, 10, 30),
          ),
        ];

        createCompleter.complete(
          _callLog(
            outcome: CallOutcome.callbackRequested,
            durationSeconds: 120,
            notes: 'Requested callback tomorrow afternoon',
          ),
        );
        await tester.pumpAndSettle();

        // Sheet closed, snackbar shown, latest call + refreshed lead & history + list card updated
        expect(find.byType(RecordCallSheet), findsNothing);
        expect(
          find.text('Call outcome (Callback Requested) recorded successfully.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('lead-latest-call-details')),
          findsOneWidget,
        );
        expect(find.text('Callback Requested'), findsWidgets);
        expect(find.text('Duration: 2m'), findsOneWidget);
        expect(find.text('By Anita Verma'), findsOneWidget);
        expect(find.text('Call Logged'), findsOneWidget);

        final listItem = container.read(leadsListProvider).leads.first;
        expect(listItem.status, LeadStatus.followUp);
        expect(listItem.summary.callLogsCount, 1);
      },
    );

    testWidgets(
      'shows API error inside RecordCallSheet when POST /calls fails and displays latest call loading/error/retry states',
      (tester) async {
        final callsCompleter = Completer<PaginatedCallsResult>();

        final leadsRepo = _FakeLeadsRepository();
        final callsRepo = _FakeCallsRepository()
          ..onGetCalls = (_) {
            return callsCompleter.future;
          }
          ..onCreateCall = (_) async {
            throw const ValidationException(
              'Outcome validation failed on server.',
            );
          };
        final dialer = _FakePhoneDialerService();

        await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          callsRepository: callsRepo,
          dialerService: dialer,
        );
        await tester.pump();

        // Initial latest call loading indicator
        expect(
          find.byKey(const Key('lead-latest-call-loading')),
          findsOneWidget,
        );

        // Fail initial latest call load, then retry successfully
        callsCompleter.completeError(
          const NetworkException('Could not load latest call.'),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('lead-latest-call-error')), findsOneWidget);
        expect(find.text('Could not load latest call.'), findsOneWidget);

        callsRepo.onGetCalls = (_) async {
          return PaginatedCallsResult(
            calls: [
              _callLog(
                outcome: CallOutcome.connected,
                durationSeconds: 75,
                notes: 'Spoke about pricing',
              ),
            ],
            pagination: const PaginationMeta(
              page: 1,
              limit: 1,
              total: 1,
              totalPages: 1,
              hasNextPage: false,
              hasPreviousPage: false,
            ),
          );
        };
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('lead-latest-call-details')),
          findsOneWidget,
        );
        expect(find.text('Duration: 1m 15s'), findsOneWidget);
        expect(find.text('Spoke about pricing'), findsOneWidget);

        // Open Log Outcome sheet and trigger server failure -> stays open with server error
        await tester.tap(find.byKey(const Key('lead-record-call-button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('call-outcome-BUSY')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('record-call-submit-button')));
        await tester.pumpAndSettle();

        expect(find.byType(RecordCallSheet), findsOneWidget);
        expect(
          find.byKey(const Key('record-call-error-banner')),
          findsOneWidget,
        );
        expect(
          find.text('Outcome validation failed on server.'),
          findsOneWidget,
        );
        expect(find.textContaining('recorded successfully'), findsNothing);
      },
    );
  });
}
