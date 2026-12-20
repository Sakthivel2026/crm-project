import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/network/cancellation_token.dart';
import 'package:employee_app/core/theme/app_theme.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_entity.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_lead_history_result.dart';
import 'package:employee_app/features/employee/leads/domain/entities/paginated_leads_result.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_list_provider.dart';
import 'package:employee_app/features/employee/leads/presentation/screens/employee_leads_screen.dart';

class _CapturingLeadsRepository implements LeadsRepository {
  final List<GetLeadsParams> capturedParams = [];
  Future<PaginatedLeadsResult> Function(GetLeadsParams params)? onGetLeads;

  @override
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params) async {
    capturedParams.add(params);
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
  Future<LeadEntity> getLeadById(String id) => throw UnimplementedError();

  @override
  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  ) => throw UnimplementedError();

  @override
  Future<LeadEntity> updateLead(UpdateLeadParams params) =>
      throw UnimplementedError();
}

LeadEntity _lead({
  String id = 'lead-1',
  String fullName = 'Rajesh Kumar',
  String? companyName = 'Apex Logistics',
  String phone = '+919876543210',
  LeadStatus status = LeadStatus.pending,
  LeadPriority priority = LeadPriority.high,
}) {
  final now = DateTime.utc(2026, 12, 20, 10);
  return LeadEntity(
    id: id,
    fullName: fullName,
    companyName: companyName,
    phone: phone,
    email: 'rajesh@apex.test',
    status: status,
    priority: priority,
    assignedAt: now,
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
      historyCount: 1,
    ),
  );
}

Future<void> _pumpLeadsScreen(
  WidgetTester tester, {
  required _CapturingLeadsRepository repository,
  Size? screenSize,
}) async {
  if (screenSize != null) {
    tester.view.physicalSize = screenSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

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
  group('Leads Search, Filters, Sorting & Pagination (Phase 4.0.7)', () {
    test('GetLeadsParams omits unsupported sort parameters and supports CancellationToken', () {
      final token = CancellationToken();
      final params = GetLeadsParams(
        page: 2,
        limit: 20,
        search: '  Apex  ',
        status: LeadStatus.followUp,
        priority: LeadPriority.urgent,
        cancelToken: token,
      );

      final query = params.toQueryParameters();
      expect(query['page'], 2);
      expect(query['limit'], 20);
      expect(query['search'], 'Apex');
      expect(query['status'], 'FOLLOW_UP');
      expect(query['priority'], 'URGENT');
      expect(query.containsKey('sort'), isFalse);
      expect(query.containsKey('sortBy'), isFalse);
      expect(query.containsKey('sortOrder'), isFalse);
      expect(query.containsKey('hasFollowUp'), isFalse);

      var cancelledReason = '';
      token.addListener((reason) {
        cancelledReason = reason ?? '';
      });
      token.cancel('Superseded');
      expect(token.isCancelled, isTrue);
      expect(cancelledReason, 'Superseded');
    });

    test('prevents stale responses via cancellation token and avoids duplicate whitespace requests', () async {
      final slowFirstSearch = Completer<PaginatedLeadsResult>();
      final secondSearch = Completer<PaginatedLeadsResult>();
      CancellationToken? firstSearchToken;

      final repo = _CapturingLeadsRepository()
        ..onGetLeads = (params) async {
          if (params.search == 'Old') {
            firstSearchToken = params.cancelToken;
            return slowFirstSearch.future;
          }
          if (params.search == 'New') {
            return secondSearch.future;
          }
          return PaginatedLeadsResult(
            leads: [_lead(id: 'init-1', fullName: 'Initial Lead')],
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

      final container = ProviderContainer(
        overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(leadsListProvider.notifier);
      await notifier.loadInitial();
      expect(repo.capturedParams, hasLength(1));

      // Trigger first search immediately
      notifier.setSearchQuery('Old');
      unawaited(notifier.submitSearchNow());
      expect(repo.capturedParams.last.search, 'Old');
      expect(firstSearchToken?.isCancelled, isFalse);

      // Supersede with second search -> cancels first request token immediately
      notifier.setSearchQuery('New');
      unawaited(notifier.submitSearchNow());
      expect(firstSearchToken?.isCancelled, isTrue);
      expect(repo.capturedParams.last.search, 'New');

      // Complete second search first
      secondSearch.complete(
        PaginatedLeadsResult(
          leads: [_lead(id: 'new-1', fullName: 'New Search Result')],
          pagination: const PaginationMeta(
            page: 1,
            limit: 20,
            total: 1,
            totalPages: 1,
            hasNextPage: false,
            hasPreviousPage: false,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(leadsListProvider).leads.first.fullName,
        'New Search Result',
      );

      // Late completion of superseded first search is ignored (or cancelled)
      slowFirstSearch.complete(
        PaginatedLeadsResult(
          leads: [_lead(id: 'old-1', fullName: 'Stale Old Result')],
          pagination: const PaginationMeta(
            page: 1,
            limit: 20,
            total: 1,
            totalPages: 1,
            hasNextPage: false,
            hasPreviousPage: false,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        container.read(leadsListProvider).leads.first.fullName,
        'New Search Result',
      );

      // Adding trailing whitespace does NOT fire an unnecessary API call
      final callsBeforeWhitespace = repo.capturedParams.length;
      notifier.setSearchQuery('New   ');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(repo.capturedParams.length, callsBeforeWhitespace);
    });

    test('search, filters, and sort preserve active criteria across pagination and reset to page 1 on change', () async {
      final repo = _CapturingLeadsRepository()
        ..onGetLeads = (params) async {
          if (params.page == 1 && params.search == 'Apex') {
            return PaginatedLeadsResult(
              leads: [_lead(id: 'p1', fullName: 'Apex One')],
              pagination: const PaginationMeta(
                page: 1,
                limit: 20,
                total: 2,
                totalPages: 2,
                hasNextPage: true,
                hasPreviousPage: false,
              ),
            );
          }
          if (params.page == 2 && params.search == 'Apex') {
            return PaginatedLeadsResult(
              leads: [_lead(id: 'p2', fullName: 'Apex Two')],
              pagination: const PaginationMeta(
                page: 2,
                limit: 20,
                total: 2,
                totalPages: 2,
                hasNextPage: false,
                hasPreviousPage: true,
              ),
            );
          }
          return PaginatedLeadsResult(
            leads: [_lead(id: 'other-1', fullName: 'Other Lead')],
            pagination: PaginationMeta(
              page: params.page,
              limit: 20,
              total: 1,
              totalPages: 1,
              hasNextPage: false,
              hasPreviousPage: false,
            ),
          );
        };

      final container = ProviderContainer(
        overrides: [leadsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(leadsListProvider.notifier);
      await notifier.loadInitial();

      notifier.setSearchQuery('Apex');
      await notifier.submitSearchNow();
      await notifier.setStatusFilter(LeadStatus.called);
      await notifier.setPriorityFilter(LeadPriority.urgent);

      expect(container.read(leadsListProvider).currentPage, 1);

      // Load page 2 -> active search, status, and priority persist
      await notifier.loadMore();
      final page2Call = repo.capturedParams.last;
      expect(page2Call.page, 2);
      expect(page2Call.search, 'Apex');
      expect(page2Call.status, LeadStatus.called);
      expect(page2Call.priority, LeadPriority.urgent);
      expect(
        container.read(leadsListProvider).leads.map((e) => e.id).toList(),
        ['p1', 'p2'],
      );

      // Changing priority filter resets back to page 1
      await notifier.setPriorityFilter(LeadPriority.high);
      expect(repo.capturedParams.last.page, 1);
      expect(repo.capturedParams.last.priority, LeadPriority.high);
      expect(repo.capturedParams.last.search, 'Apex');
      expect(repo.capturedParams.last.status, LeadStatus.called);
    });

    testWidgets(
      'supports name/phone/company search, loading progress bar, search error retry, active filter chips, clear all, sort indicator, and small screen responsiveness',
      (tester) async {
        final allLeads = [
          _lead(
            id: 'l-1',
            fullName: 'Rajesh Kumar',
            companyName: 'Apex Logistics',
            phone: '+919876543210',
            status: LeadStatus.pending,
            priority: LeadPriority.high,
          ),
          _lead(
            id: 'l-2',
            fullName: 'Priya Sharma',
            companyName: 'BlueStar Retail',
            phone: '+918800112233',
            status: LeadStatus.called,
            priority: LeadPriority.urgent,
          ),
        ];

        var shouldFailSearch = false;
        Completer<PaginatedLeadsResult>? pendingSearchCompleter;

        final repo = _CapturingLeadsRepository()
          ..onGetLeads = (params) async {
            if (shouldFailSearch) {
              throw const NetworkException('Search timeout error.');
            }
            if (pendingSearchCompleter != null) {
              final completer = pendingSearchCompleter!;
              pendingSearchCompleter = null;
              return completer.future;
            }

            final q = (params.search ?? '').trim().toLowerCase();
            final filtered = allLeads.where((lead) {
              final matchesSearch =
                  q.isEmpty ||
                  lead.fullName.toLowerCase().contains(q) ||
                  (lead.companyName?.toLowerCase().contains(q) ?? false) ||
                  lead.phone.toLowerCase().contains(q);
              final matchesStatus =
                  params.status == null || lead.status == params.status;
              final matchesPriority =
                  params.priority == null || lead.priority == params.priority;
              return matchesSearch && matchesStatus && matchesPriority;
            }).toList();

            return PaginatedLeadsResult(
              leads: filtered,
              pagination: PaginationMeta(
                page: params.page,
                limit: params.limit,
                total: filtered.length,
                totalPages: filtered.isEmpty ? 0 : 1,
                hasNextPage: false,
                hasPreviousPage: false,
              ),
            );
          };

        await _pumpLeadsScreen(
          tester,
          repository: repo,
          screenSize: const Size(360, 640),
        );
        await tester.pumpAndSettle();

        // Sort indicator shows server-supported default
        expect(find.byKey(const Key('leads-sort-indicator')), findsOneWidget);
        expect(find.text('Sort: Newest first'), findsOneWidget);

        // Open sort menu -> displays Newest first
        await tester.tap(find.byKey(const Key('leads-sort-menu-button')));
        await tester.pumpAndSettle();
        expect(find.text('Newest first'), findsOneWidget);
        await tester.tap(find.text('Newest first').last);
        await tester.pumpAndSettle();

        // Search by phone while showing non-blocking progress bar
        final searchCompleter = Completer<PaginatedLeadsResult>();
        pendingSearchCompleter = searchCompleter;
        await tester.enterText(find.byType(TextFormField), '880011');
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          find.byKey(const Key('leads-updating-indicator')),
          findsOneWidget,
        );

        searchCompleter.complete(
          PaginatedLeadsResult(
            leads: [allLeads[1]],
            pagination: const PaginationMeta(
              page: 1,
              limit: 20,
              total: 1,
              totalPages: 1,
              hasNextPage: false,
              hasPreviousPage: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Priya Sharma'), findsOneWidget);
        expect(find.text('Rajesh Kumar'), findsNothing);
        expect(find.byKey(const Key('active-filter-search')), findsOneWidget);

        // Search by company name
        await tester.enterText(find.byType(TextFormField), 'Apex Logistics');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.text('Rajesh Kumar'), findsOneWidget);
        expect(find.text('Priya Sharma'), findsNothing);

        // Combine with Status & Priority filters -> active filter tags + Clear all appear
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Pending'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'High'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'High'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('leads-active-filters-bar')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('active-filter-search')), findsOneWidget);
        expect(find.byKey(const Key('active-filter-status')), findsOneWidget);
        expect(find.byKey(const Key('active-filter-priority')), findsOneWidget);
        expect(
          find.byKey(const Key('leads-clear-all-filters-button')),
          findsOneWidget,
        );

        // Dismiss individual priority chip via active filter pill
        final priorityDeleteIcon = find.descendant(
          of: find.byKey(const Key('active-filter-priority')),
          matching: find.byIcon(Icons.cancel_outlined),
        );
        await tester.tap(priorityDeleteIcon);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('active-filter-priority')), findsNothing);
        expect(find.byKey(const Key('active-filter-status')), findsOneWidget);

        // Trigger search API error -> Retry restores results
        shouldFailSearch = true;
        await tester.enterText(find.byType(TextFormField), 'BlueStar');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        expect(find.text('Unable to load leads'), findsOneWidget);
        expect(find.text('Search timeout error.'), findsOneWidget);

        shouldFailSearch = false;
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        // Status was Pending while searching BlueStar -> 0 matching leads
        expect(find.text('No matching leads'), findsOneWidget);

        // Tap Clear all filters -> clears search + status + priority
        await tester.tap(
          find.byKey(const Key('leads-clear-all-filters-button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Rajesh Kumar'), findsOneWidget);
        expect(find.text('Priya Sharma'), findsOneWidget);
        expect(find.byKey(const Key('leads-active-filters-bar')), findsNothing);
      },
    );
  });
}
