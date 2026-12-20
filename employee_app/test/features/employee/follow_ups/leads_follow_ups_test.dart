import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/services/phone_dialer_service.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/employee/calls/data/repositories/calls_repository_impl.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_log_entity.dart';
import 'package:employee_app/features/employee/calls/domain/entities/call_outcome.dart';
import 'package:employee_app/features/employee/calls/domain/repositories/calls_repository.dart';
import 'package:employee_app/features/employee/follow_ups/data/models/follow_up_model.dart';
import 'package:employee_app/features/employee/follow_ups/data/repositories/follow_ups_repository_impl.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_entity.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_schedule_validator.dart';
import 'package:employee_app/features/employee/follow_ups/domain/entities/follow_up_status.dart';
import 'package:employee_app/features/employee/follow_ups/domain/repositories/follow_ups_repository.dart';
import 'package:employee_app/features/employee/follow_ups/presentation/widgets/lead_follow_ups_card.dart';
import 'package:employee_app/features/employee/follow_ups/presentation/widgets/schedule_follow_up_sheet.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_history_entry.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/lead_detail_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_list_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_lead_detail_screen.dart';

class _FakePhoneDialerService implements PhoneDialerService {
  final List<String?> dialedNumbers = [];

  @override
  Future<PhoneDialResult> launchDialer(String? rawPhoneNumber) async {
    dialedNumbers.add(rawPhoneNumber);
    return PhoneDialResult(
      status: PhoneDialStatus.launched,
      normalizedNumber: rawPhoneNumber,
    );
  }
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
  Future<CallLogEntity> createCall(CreateCallParams params) {
    throw UnimplementedError();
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

class _FakeFollowUpsRepository implements FollowUpsRepository {
  final List<CreateFollowUpParams> createRequests = [];
  final List<UpdateFollowUpParams> updateRequests = [];
  final List<UpdateFollowUpStatusParams> statusRequests = [];

  Future<PaginatedFollowUpsResult> Function(GetFollowUpsParams params)?
  onGetFollowUps;
  Future<FollowUpEntity> Function(CreateFollowUpParams params)?
  onCreateFollowUp;
  Future<FollowUpEntity> Function(UpdateFollowUpParams params)?
  onUpdateFollowUp;
  Future<FollowUpEntity> Function(UpdateFollowUpStatusParams params)?
  onUpdateStatus;

  @override
  Future<PaginatedFollowUpsResult> getFollowUps(
    GetFollowUpsParams params,
  ) async {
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
  Future<FollowUpEntity> createFollowUp(CreateFollowUpParams params) async {
    createRequests.add(params);
    if (onCreateFollowUp != null) {
      return onCreateFollowUp!(params);
    }
    return _followUp(
      id: 'fu-created',
      scheduledAt: params.scheduledAt,
      notes: params.notes,
    );
  }

  @override
  Future<FollowUpEntity> updateFollowUp(UpdateFollowUpParams params) async {
    updateRequests.add(params);
    if (onUpdateFollowUp != null) {
      return onUpdateFollowUp!(params);
    }
    return _followUp(
      id: params.followUpId,
      scheduledAt:
          params.scheduledAt ??
          DateTime.now().toUtc().add(const Duration(days: 2)),
      status: params.status ?? FollowUpStatus.pending,
      notes: params.clearNotes ? null : params.notes,
    );
  }

  @override
  Future<FollowUpEntity> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  ) async {
    statusRequests.add(params);
    if (onUpdateStatus != null) {
      return onUpdateStatus!(params);
    }
    return _followUp(
      id: params.followUpId,
      scheduledAt:
          params.scheduledAt ??
          DateTime.now().toUtc().add(const Duration(days: 1)),
      status: params.status,
      completedAt: params.status == FollowUpStatus.completed
          ? DateTime.now().toUtc()
          : null,
      notes: params.notes,
    );
  }

  @override
  Future<void> deleteFollowUp(String followUpId) async {}
}

LeadEntity _lead({
  String id = 'lead-101',
  LeadStatus status = LeadStatus.pending,
  int followUpsCount = 0,
  int historyCount = 0,
}) {
  return LeadEntity(
    id: id,
    fullName: 'Rajesh Kumar',
    phone: '+91 98765 43210',
    email: 'rajesh@apex.com',
    companyName: 'Apex Logistics',
    source: 'Website',
    status: status,
    priority: LeadPriority.high,
    notes: 'Interested in enterprise plan',
    customerId: 'cust-1',
    assignedToId: 'emp-1',
    assignedTo: const LeadUserSummary(
      id: 'emp-1',
      fullName: 'Anita Verma',
      email: 'anita@crm.local',
      role: UserRole.employee,
    ),
    summary: LeadSummaryCounts(
      callLogsCount: 1,
      followUpsCount: followUpsCount,
      tasksCount: 0,
      historyCount: historyCount,
    ),
    createdAt: DateTime.utc(2026, 12, 18, 9),
    updatedAt: DateTime.utc(2026, 12, 19, 10),
  );
}

FollowUpEntity _followUp({
  String id = 'fu-1',
  String leadId = 'lead-101',
  required DateTime scheduledAt,
  FollowUpStatus status = FollowUpStatus.pending,
  String? notes = 'Discuss enterprise pricing',
  DateTime? completedAt,
  bool includeCustomer = true,
}) {
  final timestamp = DateTime.utc(2026, 12, 19, 10);
  return FollowUpEntity(
    id: id,
    leadId: leadId,
    customerId: includeCustomer ? 'cust-1' : null,
    employeeId: 'emp-1',
    scheduledAt: scheduledAt,
    status: status,
    notes: notes,
    completedAt: completedAt,
    createdAt: timestamp,
    updatedAt: timestamp,
    employee: const FollowUpEmployeeSummary(
      id: 'emp-1',
      fullName: 'Anita Verma',
      email: 'anita@crm.local',
      role: UserRole.employee,
    ),
    lead: FollowUpLeadSummary(
      id: leadId,
      fullName: 'Rajesh Kumar',
      phone: '+91 98765 43210',
      status: LeadStatus.followUp,
      priority: LeadPriority.high,
      assignedToId: 'emp-1',
    ),
    customer: includeCustomer
        ? const FollowUpCustomerSummary(
            id: 'cust-1',
            fullName: 'Rajesh Kumar',
            companyName: 'Apex Logistics',
            phone: '+91 98765 43210',
          )
        : null,
  );
}

Future<ProviderContainer> _pumpDetailScreen(
  WidgetTester tester, {
  required _FakeLeadsRepository leadsRepository,
  required _FakeFollowUpsRepository followUpsRepository,
  _FakePhoneDialerService? dialerService,
  String leadId = 'lead-101',
}) async {
  late ProviderContainer container;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepositoryProvider.overrideWithValue(leadsRepository),
        callsRepositoryProvider.overrideWithValue(_FakeCallsRepository()),
        followUpsRepositoryProvider.overrideWithValue(followUpsRepository),
        phoneDialerServiceProvider.overrideWithValue(
          dialerService ?? _FakePhoneDialerService(),
        ),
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
  group('FollowUpScheduleValidator, Entities & Models Unit Tests', () {
    test('validates future dates, same-day future times, past date/time, and timezone UTC conversion', () {
      final referenceLocal = DateTime(2026, 12, 20, 14, 30);

      // Missing date and time
      final missingBoth = FollowUpScheduleValidator.validate(
        date: null,
        time: null,
        now: referenceLocal,
      );
      expect(missingBoth.isValid, isFalse);
      expect(missingBoth.dateError, 'Please select a follow-up date.');
      expect(missingBoth.timeError, 'Please select a follow-up time.');

      // Past date
      final pastDate = FollowUpScheduleValidator.validate(
        date: DateTime(2026, 12, 19),
        time: const TimeOfDay(hour: 16, minute: 0),
        now: referenceLocal,
      );
      expect(pastDate.isValid, isFalse);
      expect(pastDate.dateError, 'Follow-up date cannot be in the past.');

      // Same day past time
      final sameDayPastTime = FollowUpScheduleValidator.validate(
        date: DateTime(2026, 12, 20),
        time: const TimeOfDay(hour: 14, minute: 15),
        now: referenceLocal,
      );
      expect(sameDayPastTime.isValid, isFalse);
      expect(
        sameDayPastTime.timeError,
        'Follow-up time must be in the future.',
      );

      // Same day exact same minute (not strictly future)
      final sameMinute = FollowUpScheduleValidator.validate(
        date: DateTime(2026, 12, 20),
        time: const TimeOfDay(hour: 14, minute: 30),
        now: referenceLocal,
      );
      expect(sameMinute.isValid, isFalse);

      // Same day future time + empty notes normalized to null
      final sameDayFuture = FollowUpScheduleValidator.validate(
        date: DateTime(2026, 12, 20),
        time: const TimeOfDay(hour: 17, minute: 45),
        notes: '   ',
        now: referenceLocal,
      );
      expect(sameDayFuture.isValid, isTrue);
      expect(sameDayFuture.normalizedNotes, isNull);
      expect(sameDayFuture.scheduledAtUtc?.isUtc, isTrue);
      expect(
        sameDayFuture.scheduledAtUtc,
        DateTime(2026, 12, 20, 17, 45).toUtc(),
      );

      // Future date + trimmed optional notes
      final futureDate = FollowUpScheduleValidator.validate(
        date: DateTime(2026, 12, 25),
        time: const TimeOfDay(hour: 10, minute: 30),
        notes: '  Follow up on quote  ',
        now: referenceLocal,
      );
      expect(futureDate.isValid, isTrue);
      expect(futureDate.normalizedNotes, 'Follow up on quote');
    });

    test(
      'CreateFollowUpParams validates future scheduledAt and omits blank notes',
      () {
        final now = DateTime.utc(2026, 12, 20, 10, 0);
        final pastParams = CreateFollowUpParams(
          leadId: 'lead-101',
          scheduledAt: DateTime.utc(2026, 12, 20, 9, 0),
        );
        expect(
          () => pastParams.toRequestBody(now: now),
          throwsA(isA<ValidationException>()),
        );

        final validParams = CreateFollowUpParams(
          leadId: 'lead-101',
          customerId: 'cust-1',
          scheduledAt: DateTime.utc(2026, 12, 20, 12, 0),
          notes: '   ',
        );
        final body = validParams.toRequestBody(now: now);
        expect(body['leadId'], 'lead-101');
        expect(body['customerId'], 'cust-1');
        expect(body['scheduledAt'], '2026-12-20T12:00:00.000Z');
        expect(body.containsKey('notes'), isFalse);
      },
    );

    test('FollowUpModel.fromJson parses backend payload and overdue/upcoming indicators', () {
      final now = DateTime.utc(2026, 12, 20, 12, 0);
      final model = FollowUpModel.fromJson({
        'id': 'fu-10',
        'leadId': 'lead-101',
        'customerId': null,
        'employeeId': 'emp-1',
        'callLogId': 'call-1',
        'scheduledAt': '2026-12-20T10:00:00.000Z',
        'status': 'PENDING',
        'notes': null,
        'completedAt': null,
        'createdAt': '2026-12-19T10:00:00.000Z',
        'updatedAt': '2026-12-19T10:00:00.000Z',
        'employee': {
          'id': 'emp-1',
          'fullName': 'Anita Verma',
          'email': 'anita@crm.local',
          'role': 'EMPLOYEE',
        },
        'lead': {
          'id': 'lead-101',
          'fullName': 'Rajesh Kumar',
          'phone': '+919876543210',
          'status': 'FOLLOW_UP',
          'priority': 'HIGH',
          'assignedToId': 'emp-1',
        },
        'customer': null,
        'callLog': {
          'id': 'call-1',
          'outcome': 'CALLBACK_REQUESTED',
          'calledAt': '2026-12-19T09:50:00.000Z',
        },
      });

      final entity = model.toEntity();
      expect(entity.isOverdueAt(now), isTrue);
      expect(entity.isUpcomingAt(now), isFalse);
      expect(entity.customer, isNull);
      expect(entity.callLog?.outcome, CallOutcome.callbackRequested);
    });
  });

  group('ScheduleFollowUpSheet Validation & Submission', () {
    testWidgets(
      'rejects past date/time via pickers, accepts same-day future schedule with optional notes, and prevents duplicate submission',
      (tester) async {
        final fixedNow = DateTime(2026, 12, 20, 14, 0);
        DateTime pickedDate = DateTime(2026, 12, 19);
        TimeOfDay pickedTime = const TimeOfDay(hour: 13, minute: 0);

        final completer = Completer<FollowUpEntity?>();
        final submissions = <(DateTime, String?)>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forRole(UserRole.employee),
            home: Scaffold(
              body: ScheduleFollowUpSheet(
                leadName: 'Rajesh Kumar',
                clock: () => fixedNow,
                datePicker: (_, _, _, _) async => pickedDate,
                timePicker: (_, _) async => pickedTime,
                onSubmit: ({required scheduledAtUtc, notesInput}) {
                  submissions.add((scheduledAtUtc, notesInput));
                  return completer.future;
                },
              ),
            ),
          ),
        );

        // Submit without date/time -> validation error
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Please select a follow-up date.'), findsOneWidget);
        expect(submissions, isEmpty);

        // Pick past date + time -> rejected
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-date-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-time-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Follow-up date cannot be in the past.'),
          findsOneWidget,
        );
        expect(submissions, isEmpty);

        // Pick today + past time -> rejected
        pickedDate = DateTime(2026, 12, 20);
        pickedTime = const TimeOfDay(hour: 13, minute: 30);
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-date-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-time-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Follow-up time must be in the future.'),
          findsOneWidget,
        );
        expect(submissions, isEmpty);

        // Pick today + future time (16:15) and blank notes, then tap twice quickly
        pickedTime = const TimeOfDay(hour: 16, minute: 15);
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-time-button')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('schedule-follow-up-notes-field')),
          '   ',
        );

        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
          warnIfMissed: false,
        );
        await tester.pump();

        expect(submissions.length, 1);
        expect(submissions.first.$1, DateTime(2026, 12, 20, 16, 15).toUtc());
        expect(submissions.first.$2, isNull);

        completer.complete(
          _followUp(
            id: 'fu-new',
            scheduledAt: submissions.first.$1,
            notes: null,
          ),
        );
        await tester.pumpAndSettle();
      },
    );
  });

  group('EmployeeLeadDetailScreen Follow-ups, Reminders & Integration', () {
    testWidgets(
      'displays loading, error with retry, empty state, and upcoming/overdue/completed follow-up indicators',
      (tester) async {
        final fixedNow = DateTime.now().toUtc();
        final overdueFollowUp = _followUp(
          id: 'fu-overdue',
          scheduledAt: fixedNow.subtract(const Duration(hours: 3)),
          status: FollowUpStatus.pending,
          notes: 'Overdue call back',
          includeCustomer: false,
        );
        final upcomingFollowUp = _followUp(
          id: 'fu-upcoming',
          scheduledAt: fixedNow.add(const Duration(hours: 4)),
          status: FollowUpStatus.pending,
          notes: 'Follow up with pricing deck',
        );
        final completedFollowUp = _followUp(
          id: 'fu-completed',
          scheduledAt: fixedNow.subtract(const Duration(days: 1)),
          status: FollowUpStatus.completed,
          notes: null,
          completedAt: fixedNow.subtract(const Duration(hours: 20)),
        );

        // Verify widget directly for upcoming/overdue/completed badges and missing customer/notes
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forRole(UserRole.employee),
            home: Scaffold(
              body: SingleChildScrollView(
                child: LeadFollowUpsCard(
                  followUpsStatus: LeadFollowUpsStatus.loaded,
                  followUps: [
                    overdueFollowUp,
                    upcomingFollowUp,
                    completedFollowUp,
                  ],
                  clock: () => fixedNow,
                  onSchedulePressed: () {},
                  onReschedulePressed: (_) {},
                  onMarkCompletedPressed: (_) {},
                  onCancelFollowUpPressed: (_) {},
                  onRetry: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('lead-follow-up-overdue-banner')),
          findsOneWidget,
        );
        expect(find.text('Overdue Follow-up Reminder'), findsOneWidget);
        expect(find.text('Overdue'), findsOneWidget);
        expect(find.text('Upcoming'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Overdue call back'), findsOneWidget);
        expect(find.text('Follow up with pricing deck'), findsOneWidget);
        expect(find.text('Rajesh Kumar (Apex Logistics)'), findsNWidgets(2));
        expect(find.text('Rajesh Kumar'), findsOneWidget);

        // Now test loading -> error -> retry -> empty on full EmployeeLeadDetailScreen
        final followUpsCompleter = Completer<PaginatedFollowUpsResult>();
        final leadsRepo = _FakeLeadsRepository();
        final followUpsRepo = _FakeFollowUpsRepository()
          ..onGetFollowUps = (_) {
            return followUpsCompleter.future;
          };

        await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          followUpsRepository: followUpsRepo,
        );
        await tester.pump();

        expect(
          find.byKey(const Key('lead-follow-ups-loading')),
          findsOneWidget,
        );

        followUpsCompleter.completeError(
          const NetworkException('Failed to fetch follow-ups.'),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('lead-follow-ups-error')), findsOneWidget);
        expect(find.text('Failed to fetch follow-ups.'), findsOneWidget);

        followUpsRepo.onGetFollowUps = (_) async {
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
        };
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('lead-follow-ups-empty')), findsOneWidget);
        expect(
          find.text('No follow-ups scheduled for this lead yet.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'schedules follow-up end-to-end, shows API failure when rejected, refreshes lead details/history/list, completes follow-up, and preserves calling UI',
      (tester) async {
        var currentLead = _lead(
          status: LeadStatus.pending,
          followUpsCount: 0,
          historyCount: 0,
        );
        var currentFollowUps = <FollowUpEntity>[];
        var currentHistory = <LeadHistoryEntry>[];
        var shouldFailSchedule = true;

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

        final followUpsRepo = _FakeFollowUpsRepository()
          ..onGetFollowUps = (_) async {
            return PaginatedFollowUpsResult(
              followUps: currentFollowUps,
              pagination: PaginationMeta(
                page: 1,
                limit: 25,
                total: currentFollowUps.length,
                totalPages: currentFollowUps.isEmpty ? 0 : 1,
                hasNextPage: false,
                hasPreviousPage: false,
              ),
            );
          }
          ..onCreateFollowUp = (params) async {
            if (shouldFailSchedule) {
              throw const ValidationException(
                'Follow-up scheduledAt must be in the future',
              );
            }
            final created = _followUp(
              id: 'fu-created-1',
              scheduledAt: params.scheduledAt,
              status: FollowUpStatus.pending,
              notes: params.notes,
            );
            currentFollowUps = [created];
            currentLead = _lead(
              status: LeadStatus.followUp,
              followUpsCount: 1,
              historyCount: 1,
            );
            currentHistory = [
              LeadHistoryEntry(
                id: 'hist-fu-1',
                leadId: 'lead-101',
                action: 'FOLLOW_UP_SCHEDULED',
                previousStatus: LeadStatus.pending,
                newStatus: LeadStatus.followUp,
                note: params.notes,
                changedBy: const LeadUserSummary(
                  id: 'emp-1',
                  fullName: 'Anita Verma',
                  email: 'anita@crm.local',
                  role: UserRole.employee,
                ),
                createdAt: DateTime.utc(2026, 12, 20, 11, 0),
              ),
            ];
            return created;
          }
          ..onUpdateStatus = (params) async {
            final updated = _followUp(
              id: params.followUpId,
              scheduledAt: currentFollowUps.first.scheduledAt,
              status: params.status,
              notes: currentFollowUps.first.notes,
              completedAt: DateTime.now().toUtc(),
            );
            currentFollowUps = [updated];
            return updated;
          };

        final dialer = _FakePhoneDialerService();
        final container = await _pumpDetailScreen(
          tester,
          leadsRepository: leadsRepo,
          followUpsRepository: followUpsRepo,
          dialerService: dialer,
        );
        await container.read(leadsListProvider.notifier).loadInitial();
        await tester.pumpAndSettle();

        // Open schedule follow-up bottom sheet
        await tester.ensureVisible(
          find.byKey(const Key('lead-schedule-follow-up-button')),
        );
        await tester.tap(
          find.byKey(const Key('lead-schedule-follow-up-button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ScheduleFollowUpSheet), findsOneWidget);

        // Select preset Tomorrow 10:00 AM and enter optional note
        await tester.tap(find.byKey(const Key('follow-up-preset-tomorrow')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('schedule-follow-up-notes-field')),
          '  Confirm contract terms  ',
        );

        // First attempt: API error keeps sheet open with error banner
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ScheduleFollowUpSheet), findsOneWidget);
        expect(
          find.byKey(const Key('schedule-follow-up-error-banner')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('schedule-follow-up-error-banner')),
            matching: find.text('Follow-up scheduledAt must be in the future'),
          ),
          findsOneWidget,
        );
        expect(find.text('Follow-up scheduled successfully.'), findsNothing);

        // Retry with API success
        shouldFailSchedule = false;
        await tester.tap(
          find.byKey(const Key('schedule-follow-up-submit-button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ScheduleFollowUpSheet), findsNothing);
        expect(find.text('Follow-up scheduled successfully.'), findsOneWidget);
        expect(
          find.byKey(const Key('lead-follow-up-upcoming-banner')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(LeadFollowUpsCard),
            matching: find.text('Confirm contract terms'),
          ),
          findsOneWidget,
        );
        expect(find.text('Confirm contract terms'), findsNWidgets(2));
        expect(find.text('Follow Up Scheduled'), findsOneWidget);

        // Verify Lead Detail & Leads List synchronized
        final refreshedLead = container
            .read(leadDetailProvider('lead-101'))
            .lead;
        expect(refreshedLead?.status, LeadStatus.followUp);
        expect(refreshedLead?.summary.followUpsCount, 1);
        expect(
          container.read(leadsListProvider).leads.first.status,
          LeadStatus.followUp,
        );

        // Mark scheduled follow-up as Completed
        await tester.ensureVisible(
          find.byKey(const Key('follow-up-complete-fu-created-1')),
        );
        await tester.tap(
          find.byKey(const Key('follow-up-complete-fu-created-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Follow-up marked as completed.'), findsOneWidget);
        expect(find.text('Completed'), findsWidgets);

        // Existing Lead calling workflow remains unaffected
        await tester.ensureVisible(find.byKey(const Key('lead-call-button')));
        await tester.tap(find.byKey(const Key('lead-call-button')));
        await tester.pumpAndSettle();
        expect(dialer.dialedNumbers, ['+91 98765 43210']);
      },
    );
  });
}
