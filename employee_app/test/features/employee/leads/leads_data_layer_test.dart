import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/constants/api_endpoints.dart';
import 'package:employee_app/core/domain/entities/user_role.dart';
import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/network/dio_client.dart';
import 'package:employee_app/features/employee/leads/data/datasources/leads_remote_datasource.dart';
import 'package:employee_app/features/employee/leads/data/models/lead_history_model.dart';
import 'package:employee_app/features/employee/leads/data/models/lead_model.dart';
import 'package:employee_app/features/employee/leads/data/models/pagination_meta_model.dart';
import 'package:employee_app/features/employee/leads/data/repositories/leads_repository_impl.dart';
import 'package:employee_app/features/employee/leads/domain/entities/lead_enums.dart';
import 'package:employee_app/features/employee/leads/domain/repositories/leads_repository.dart';
import 'package:employee_app/features/employee/leads/presentation/providers/leads_providers.dart';

class _CapturedRequest {
  _CapturedRequest({
    required this.method,
    required this.path,
    required this.queryParameters,
    required this.data,
  });

  final String method;
  final String path;
  final Map<String, dynamic> queryParameters;
  final dynamic data;
}

typedef _ResponseHandler = ResponseBody Function(RequestOptions options);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final _ResponseHandler _handler;
  final List<_CapturedRequest> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _CapturedRequest(
        method: options.method,
        path: options.path,
        queryParameters: Map<String, dynamic>.from(options.queryParameters),
        data: options.data,
      ),
    );
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  const sampleLeadFullJson = <String, dynamic>{
    'id': 'lead-101',
    'customerId': 'cust-201',
    'fullName': 'Rajesh Kumar',
    'companyName': 'Apex Logistics',
    'email': 'rajesh@apex.test',
    'phone': '+919876543210',
    'source': 'Website',
    'notes': 'Requested pricing sheet',
    'status': 'FOLLOW_UP',
    'priority': 'HIGH',
    'assignedToId': 'emp-1',
    'assignedById': 'admin-1',
    'createdById': 'admin-1',
    'assignedAt': '2026-12-19T08:30:00.000Z',
    'lastContactedAt': '2026-12-19T10:15:00.000Z',
    'createdAt': '2026-12-19T08:00:00.000Z',
    'updatedAt': '2026-12-19T10:15:00.000Z',
    'customer': {
      'id': 'cust-201',
      'fullName': 'Rajesh Kumar',
      'companyName': 'Apex Logistics',
      'phone': '+919876543210',
      'email': 'rajesh@apex.test',
      'city': 'Bengaluru',
    },
    'assignedTo': {
      'id': 'emp-1',
      'fullName': 'Anita Rao',
      'email': 'anita@crm.test',
      'role': 'EMPLOYEE',
    },
    'assignedBy': {
      'id': 'admin-1',
      'fullName': 'CRM Admin',
      'email': 'admin@crm.test',
      'role': 'ADMIN',
    },
    'createdBy': {
      'id': 'admin-1',
      'fullName': 'CRM Admin',
      'email': 'admin@crm.test',
      'role': 'ADMIN',
    },
    'summary': {
      'callLogsCount': 2,
      'followUpsCount': 1,
      'tasksCount': 1,
      'historyCount': 4,
    },
  };

  const sampleLeadMinimalNullableJson = <String, dynamic>{
    'id': 'lead-102',
    'customerId': null,
    'fullName': 'Priya Sharma',
    'companyName': null,
    'email': null,
    'phone': '+918765432109',
    'source': null,
    'notes': null,
    'status': 'NOT_INTERESTED',
    'priority': 'URGENT',
    'assignedToId': null,
    'assignedById': null,
    'createdById': null,
    'assignedAt': null,
    'lastContactedAt': null,
    'createdAt': '2026-12-19T08:00:00.000Z',
    'updatedAt': '2026-12-19T08:00:00.000Z',
    'customer': null,
    'assignedTo': null,
    'assignedBy': null,
    'createdBy': null,
    'summary': {
      'callLogsCount': 0,
      'followUpsCount': 0,
      'tasksCount': 0,
      'historyCount': 1,
    },
  };

  const samplePaginationJson = <String, dynamic>{
    'page': 1,
    'limit': 20,
    'total': 2,
    'totalPages': 1,
    'hasNextPage': false,
    'hasPreviousPage': false,
  };

  const sampleHistoryResponseData = <String, dynamic>{
    'lead': {
      'id': 'lead-101',
      'fullName': 'Rajesh Kumar',
      'phone': '+919876543210',
      'status': 'FOLLOW_UP',
      'priority': 'HIGH',
      'assignedToId': 'emp-1',
    },
    'history': [
      {
        'id': 'hist-1',
        'leadId': 'lead-101',
        'changedById': 'emp-1',
        'action': 'STATUS_CHANGED',
        'previousStatus': 'PENDING',
        'newStatus': 'FOLLOW_UP',
        'previousAssigneeId': null,
        'newAssigneeId': null,
        'note': 'Customer asked to call tomorrow',
        'changedBy': {
          'id': 'emp-1',
          'fullName': 'Anita Rao',
          'email': 'anita@crm.test',
          'role': 'EMPLOYEE',
        },
        'createdAt': '2026-12-19T10:15:00.000Z',
      },
      {
        'id': 'hist-2',
        'leadId': 'lead-101',
        'changedById': null,
        'action': 'CREATED',
        'previousStatus': null,
        'newStatus': 'PENDING',
        'previousAssigneeId': null,
        'newAssigneeId': null,
        'note': null,
        'changedBy': null,
        'createdAt': '2026-12-19T08:00:00.000Z',
      },
    ],
    'pagination': samplePaginationJson,
  };

  group('Leads JSON Models', () {
    test(
      'parses complete LeadModel with nested customer, users, and summary',
      () {
        final entity = LeadModel.fromJson(sampleLeadFullJson).toEntity();

        expect(entity.id, 'lead-101');
        expect(entity.customerId, 'cust-201');
        expect(entity.fullName, 'Rajesh Kumar');
        expect(entity.companyName, 'Apex Logistics');
        expect(entity.status, LeadStatus.followUp);
        expect(entity.priority, LeadPriority.high);
        expect(entity.assignedAt, DateTime.parse('2026-12-19T08:30:00.000Z'));
        expect(entity.customer?.city, 'Bengaluru');
        expect(entity.assignedTo?.role, UserRole.employee);
        expect(entity.assignedBy?.role, UserRole.admin);
        expect(entity.summary.callLogsCount, 2);
        expect(entity.summary.historyCount, 4);
      },
    );

    test('parses nullable customer, user summaries, and optional timestamps safely', () {
      final entity = LeadModel.fromJson(sampleLeadMinimalNullableJson)
          .toEntity();

      expect(entity.id, 'lead-102');
      expect(entity.customerId, isNull);
      expect(entity.customer, isNull);
      expect(entity.assignedTo, isNull);
      expect(entity.assignedBy, isNull);
      expect(entity.createdBy, isNull);
      expect(entity.notes, isNull);
      expect(entity.assignedAt, isNull);
      expect(entity.lastContactedAt, isNull);
      expect(entity.status, LeadStatus.notInterested);
      expect(entity.priority, LeadPriority.urgent);
    });

    test('parses all LeadStatus and LeadPriority enum values and rejects unknown values', () {
      for (final status in LeadStatus.values) {
        expect(LeadStatus.fromApiValue(status.apiValue), status);
      }
      for (final priority in LeadPriority.values) {
        expect(LeadPriority.fromApiValue(priority.apiValue), priority);
      }

      expect(
        () => LeadStatus.fromApiValue('UNKNOWN_STATUS'),
        throwsFormatException,
      );
      expect(
        () => LeadPriority.fromApiValue('CRITICAL'),
        throwsFormatException,
      );
    });

    test('parses PaginationMetaModel and rejects malformed pagination', () {
      final meta = PaginationMetaModel.fromJson(samplePaginationJson)
          .toEntity();

      expect(meta.page, 1);
      expect(meta.limit, 20);
      expect(meta.total, 2);
      expect(meta.totalPages, 1);
      expect(meta.hasNextPage, isFalse);
      expect(meta.hasPreviousPage, isFalse);

      expect(
        () => PaginationMetaModel.fromJson({'page': '1'}),
        throwsFormatException,
      );
    });

    test('parses LeadHistoryLeadSnapshotModel and LeadHistoryEntryModel', () {
      final snapshot = LeadHistoryLeadSnapshotModel.fromJson(
        sampleHistoryResponseData['lead'] as Map<String, dynamic>,
      ).toEntity();
      final historyList =
          (sampleHistoryResponseData['history'] as List<dynamic>)
              .map(
                (e) =>
                    LeadHistoryEntryModel.fromJson(e as Map<String, dynamic>)
                        .toEntity(),
              )
              .toList();

      expect(snapshot.id, 'lead-101');
      expect(snapshot.status, LeadStatus.followUp);
      expect(historyList, hasLength(2));
      expect(historyList[0].action, 'STATUS_CHANGED');
      expect(historyList[0].previousStatus, LeadStatus.pending);
      expect(historyList[0].newStatus, LeadStatus.followUp);
      expect(historyList[0].changedBy?.fullName, 'Anita Rao');
      expect(historyList[1].changedBy, isNull);
      expect(historyList[1].previousStatus, isNull);
      expect(historyList[1].note, isNull);
    });
  });

  group('LeadsRemoteDataSourceImpl, Repository & Providers', () {
    test('GET /leads omits empty optional filters and sends provided filters cleanly', () async {
      final adapter = _FakeHttpClientAdapter(
        (options) => _jsonResponse(200, {
          'success': true,
          'data': {
            'leads': [sampleLeadFullJson],
            'pagination': samplePaginationJson,
          },
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
        ..httpClientAdapter = adapter;
      final repository = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(dio: dio),
      );

      // Default / blank optional filters
      final firstResult = await repository.getLeads(
        const GetLeadsParams(search: '   ', customerId: ''),
      );
      expect(firstResult.leads, hasLength(1));
      expect(firstResult.pagination.total, 2);
      expect(adapter.requests[0].method, 'GET');
      expect(adapter.requests[0].path, ApiEndpoints.leads);
      expect(adapter.requests[0].queryParameters, {'page': 1, 'limit': 20});

      // Explicit search + status + priority + customerId filters
      await repository.getLeads(
        const GetLeadsParams(
          page: 2,
          limit: 10,
          search: '  Apex  ',
          status: LeadStatus.called,
          priority: LeadPriority.urgent,
          customerId: 'cust-201',
        ),
      );
      expect(adapter.requests[1].queryParameters, {
        'page': 2,
        'limit': 10,
        'search': 'Apex',
        'status': 'CALLED',
        'priority': 'URGENT',
        'customerId': 'cust-201',
      });
    });

    test(
      'GET /leads/:id and GET /leads/:id/history parse typed entities cleanly',
      () async {
        final adapter = _FakeHttpClientAdapter((options) {
          if (options.path == ApiEndpoints.leadById('lead-101')) {
            return _jsonResponse(200, {
              'success': true,
              'data': {'lead': sampleLeadFullJson},
            });
          }
          if (options.path == ApiEndpoints.leadHistory('lead-101')) {
            return _jsonResponse(200, {
              'success': true,
              'data': sampleHistoryResponseData,
            });
          }
          return _jsonResponse(404, {
            'success': false,
            'error': {'code': 'NOT_FOUND', 'message': 'Not found'},
          });
        });

        final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
          ..httpClientAdapter = adapter;
        final repository = LeadsRepositoryImpl(
          remoteDataSource: LeadsRemoteDataSourceImpl(dio: dio),
        );

        final detail = await repository.getLeadById('lead-101');
        expect(detail.id, 'lead-101');
        expect(detail.phone, '+919876543210');

        final historyResult = await repository.getLeadHistory(
          const GetLeadHistoryParams(leadId: 'lead-101', page: 1, limit: 15),
        );
        expect(historyResult.lead.id, 'lead-101');
        expect(historyResult.history, hasLength(2));
        expect(adapter.requests[1].queryParameters, {'page': 1, 'limit': 15});
      },
    );

    test('PATCH /leads/:id sends only allowed fields, handles notes clearing with null, and rejects empty updates', () async {
      final adapter = _FakeHttpClientAdapter(
        (options) => _jsonResponse(200, {
          'success': true,
          'data': {'lead': sampleLeadFullJson},
        }),
      );
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
        ..httpClientAdapter = adapter;
      final repository = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(dio: dio),
      );

      // Update status, priority, and non-empty trimmed notes
      await repository.updateLead(
        const UpdateLeadParams(
          leadId: 'lead-101',
          status: LeadStatus.called,
          priority: LeadPriority.high,
          notes: '  Spoke with decision maker  ',
        ),
      );
      expect(adapter.requests[0].method, 'PATCH');
      expect(adapter.requests[0].path, ApiEndpoints.leadById('lead-101'));
      expect(adapter.requests[0].data, {
        'status': 'CALLED',
        'priority': 'HIGH',
        'notes': 'Spoke with decision maker',
      });

      // Blank string notes alongside status update does NOT send empty string ""
      await repository.updateLead(
        const UpdateLeadParams(
          leadId: 'lead-101',
          status: LeadStatus.completed,
          notes: '   ',
        ),
      );
      expect(adapter.requests[1].data, {'status': 'COMPLETED'});
      expect(
        (adapter.requests[1].data as Map<String, dynamic>).containsKey('notes'),
        isFalse,
      );

      // Explicit clearNotes sends null
      await repository.updateLead(
        const UpdateLeadParams(leadId: 'lead-101', clearNotes: true),
      );
      expect(adapter.requests[2].data, {'notes': null});

      // Empty update throws ValidationException before network call
      await expectLater(
        () => repository.updateLead(const UpdateLeadParams(leadId: 'lead-101')),
        throwsA(isA<ValidationException>()),
      );
      expect(adapter.requests, hasLength(3));
    });

    test('maps API HTTP error responses and network failures into typed AppException', () async {
      Dio createErrorDio(ResponseBody Function(RequestOptions) handler) {
        return Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
          ..httpClientAdapter = _FakeHttpClientAdapter(handler);
      }

      final forbiddenRepo = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(
          dio: createErrorDio(
            (_) => _jsonResponse(403, {
              'success': false,
              'error': {
                'code': 'FORBIDDEN',
                'message': 'You do not have permission to access this lead',
              },
            }),
          ),
        ),
      );
      await expectLater(
        () => forbiddenRepo.getLeadById('lead-999'),
        throwsA(isA<ForbiddenException>()),
      );

      final notFoundRepo = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(
          dio: createErrorDio(
            (_) => _jsonResponse(404, {
              'success': false,
              'error': {'code': 'LEAD_NOT_FOUND', 'message': 'Lead not found'},
            }),
          ),
        ),
      );
      await expectLater(
        () => notFoundRepo.getLeadById('lead-missing'),
        throwsA(isA<NotFoundException>()),
      );

      final validationRepo = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(
          dio: createErrorDio(
            (_) => _jsonResponse(400, {
              'success': false,
              'error': {
                'code': 'VALIDATION_ERROR',
                'message': 'Invalid request payload',
                'details': [
                  {'field': 'id', 'message': 'Invalid UUID identifier'},
                ],
              },
            }),
          ),
        ),
      );
      await expectLater(
        () => validationRepo.getLeadById('bad-id'),
        throwsA(
          isA<ValidationException>().having(
            (e) => e.fieldErrors['id'],
            'fieldErrors[id]',
            'Invalid UUID identifier',
          ),
        ),
      );
    });

    test('throws ServerException on malformed envelopes or missing required fields', () async {
      final badEnvelopeDio =
          Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
            ..httpClientAdapter = _FakeHttpClientAdapter(
              (_) => _jsonResponse(200, {'success': false}),
            );
      final badEnvelopeRepo = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(dio: badEnvelopeDio),
      );
      await expectLater(
        () => badEnvelopeRepo.getLeads(const GetLeadsParams()),
        throwsA(isA<ServerException>()),
      );

      final missingRequiredFieldDio =
          Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'))
            ..httpClientAdapter = _FakeHttpClientAdapter(
              (_) => _jsonResponse(200, {
                'success': true,
                'data': {
                  'lead': {
                    'id': 'lead-bad',
                    // Missing required fullName and phone
                    'status': 'PENDING',
                    'priority': 'LOW',
                  },
                },
              }),
            );
      final missingFieldRepo = LeadsRepositoryImpl(
        remoteDataSource: LeadsRemoteDataSourceImpl(
          dio: missingRequiredFieldDio,
        ),
      );
      await expectLater(
        () => missingFieldRepo.getLeadById('lead-bad'),
        throwsA(isA<ServerException>()),
      );
    });

    test('Riverpod providers wire LeadsRemoteDataSource, LeadsRepository, and all 4 use cases', () {
      final fakeDio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:4000/api/v1'));
      final container = ProviderContainer(
        overrides: [dioClientProvider.overrideWithValue(fakeDio)],
      );
      addTearDown(container.dispose);

      expect(container.read(leadsRemoteDataSourceProvider), isNotNull);
      expect(container.read(leadsRepositoryProvider), isNotNull);
      expect(container.read(getLeadsUseCaseProvider), isNotNull);
      expect(container.read(getLeadDetailUseCaseProvider), isNotNull);
      expect(container.read(getLeadHistoryUseCaseProvider), isNotNull);
      expect(container.read(updateLeadUseCaseProvider), isNotNull);
    });
  });
}
