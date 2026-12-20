import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employee_app/core/error/app_exception.dart';
import 'package:employee_app/core/widgets/status_badge.dart';
import 'package:employee_app/features/employee/dashboard/data/datasources/employee_dashboard_remote_datasource.dart';

class _DashboardApiAdapter implements HttpClientAdapter {
  _DashboardApiAdapter({this.invalidStatistics = false});

  final bool invalidStatistics;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final Map<String, Object?> body;
    if (options.path.endsWith('/dashboard')) {
      body = {
        'success': true,
        'data': {
          'statistics': {
            'myLeadsCount': invalidStatistics ? 'bad' : 17,
            'callsMadeCount': 8,
            'pendingFollowUpsCount': 3,
            'completedTasksCount': 5,
            'unreadNotificationsCount': 2,
          },
        },
      };
    } else {
      body = {
        'success': true,
        'data': {
          'leads': [
            {
              'id': 'lead-1',
              'fullName': 'Anita Rao',
              'phone': '+919900001111',
              'status': 'FOLLOW_UP',
              'priority': 'HIGH',
              'createdAt': '2026-12-19T10:00:00.000Z',
              'updatedAt': '2026-12-19T10:00:00.000Z',
              'summary': {
                'callLogsCount': 1,
                'followUpsCount': 1,
                'tasksCount': 0,
                'historyCount': 2,
              },
            },
          ],
          'pagination': {
            'page': 1,
            'limit': 5,
            'total': 1,
            'totalPages': 1,
            'hasNextPage': false,
            'hasPreviousPage': false,
          },
        },
      };
    }

    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    'maps dashboard metrics and recent leads from live API responses',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://crm.test/api/v1'))
        ..httpClientAdapter = _DashboardApiAdapter();
      final source = EmployeeDashboardRemoteDataSource(dio: dio);

      final result = await source.fetchDashboard();

      expect(result.stats.myLeadsCount, 17);
      expect(result.stats.callsMadeCount, 8);
      expect(result.stats.pendingFollowUpsCount, 3);
      expect(result.unreadNotificationsCount, 2);
      expect(result.recentLeads.single.customerName, 'Anita Rao');
      expect(result.recentLeads.single.status, CrmStatusType.followUp);
    },
  );

  test('reports malformed dashboard statistics as a server error', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://crm.test/api/v1'))
      ..httpClientAdapter = _DashboardApiAdapter(invalidStatistics: true);
    final source = EmployeeDashboardRemoteDataSource(dio: dio);

    await expectLater(source.fetchDashboard(), throwsA(isA<ServerException>()));
  });
}
