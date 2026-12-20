import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/widgets/status_badge.dart';
import '../../../leads/data/models/lead_model.dart';
import '../../../leads/domain/entities/lead_enums.dart' as lead;
import '../../domain/entities/employee_dashboard_data.dart';
import '../../domain/entities/employee_dashboard_stats.dart';
import '../../domain/entities/recent_lead_summary.dart' as dashboard;

final employeeDashboardRemoteDataSourceProvider =
    Provider<EmployeeDashboardRemoteDataSource>((ref) {
      return EmployeeDashboardRemoteDataSource(
        dio: ref.watch(dioClientProvider),
      );
    });

class EmployeeDashboardRemoteDataSource {
  EmployeeDashboardRemoteDataSource({required this._dio});

  final Dio _dio;

  Future<EmployeeDashboardData> fetchDashboard() async {
    try {
      final responses = await Future.wait([
        _dio.get<dynamic>(ApiEndpoints.dashboard),
        _dio.get<dynamic>(
          ApiEndpoints.leads,
          queryParameters: const {'page': 1, 'limit': 5},
        ),
      ]);
      final statistics = _readDataMap(responses[0].data)['statistics'];
      if (statistics is! Map<String, dynamic>) {
        throw const FormatException('Missing dashboard statistics.');
      }

      final leads = _readDataMap(responses[1].data)['leads'];
      if (leads is! List<dynamic>) {
        throw const FormatException('Missing recent leads.');
      }

      final leadModels = leads.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid recent lead item.');
        }
        return LeadModel.fromJson(item);
      });

      return EmployeeDashboardData(
        stats: EmployeeDashboardStats(
          myLeadsCount: _readInt(statistics, 'myLeadsCount'),
          callsMadeCount: _readInt(statistics, 'callsMadeCount'),
          pendingFollowUpsCount: _readInt(statistics, 'pendingFollowUpsCount'),
          completedTasksCount: _readInt(statistics, 'completedTasksCount'),
        ),
        unreadNotificationsCount: _readInt(
          statistics,
          'unreadNotificationsCount',
        ),
        recentLeads: leadModels.map(_toRecentLead).toList(growable: false),
      );
    } on AppException {
      rethrow;
    } on DioException catch (error) {
      throw DioExceptionMapper.fromDioException(error);
    } on FormatException catch (error) {
      throw ServerException(error.message);
    }
  }

  Map<String, dynamic> _readDataMap(dynamic response) {
    if (response is! Map<String, dynamic> || response['success'] != true) {
      throw const FormatException('Unexpected server response.');
    }
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing response data.');
    }
    return data;
  }

  int _readInt(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! int || value < 0) {
      throw FormatException('Invalid dashboard statistic "$key".');
    }
    return value;
  }

  dashboard.RecentLeadSummary _toRecentLead(LeadModel item) {
    return dashboard.RecentLeadSummary(
      id: item.id,
      customerName: item.fullName,
      companyName: item.companyName,
      phoneNumber: item.phone,
      status: _statusFor(item.status),
      priority: _priorityFor(item.priority),
      assignedAt: item.assignedAt ?? item.createdAt,
    );
  }

  CrmStatusType _statusFor(lead.LeadStatus status) {
    switch (status) {
      case lead.LeadStatus.pending:
        return CrmStatusType.pending;
      case lead.LeadStatus.called:
        return CrmStatusType.called;
      case lead.LeadStatus.followUp:
        return CrmStatusType.followUp;
      case lead.LeadStatus.completed:
        return CrmStatusType.completed;
      case lead.LeadStatus.overdue:
        return CrmStatusType.overdue;
      case lead.LeadStatus.notInterested:
        return CrmStatusType.notInterested;
    }
  }

  dashboard.LeadPriority _priorityFor(lead.LeadPriority priority) {
    switch (priority) {
      case lead.LeadPriority.low:
        return dashboard.LeadPriority.low;
      case lead.LeadPriority.medium:
        return dashboard.LeadPriority.medium;
      case lead.LeadPriority.high:
        return dashboard.LeadPriority.high;
      case lead.LeadPriority.urgent:
        return dashboard.LeadPriority.urgent;
    }
  }
}
